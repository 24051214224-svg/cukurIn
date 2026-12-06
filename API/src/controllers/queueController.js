const crypto = require("node:crypto");
const pool = require("../config/database");
const { bookingIdSchema } = require("../validators/bookingValidator");
const {
  queueIdSchema,
  qrTokenSchema,
  checkInByTokenSchema,
} = require("../validators/queueValidator");
const { createPendingCashPayment } = require("../services/paymentService");
const { loadActiveServices } = require("../services/bookingPricingService");
const { createWalkInSchema } = require("../validators/walkInValidator");
const {
  notifyBookingCancelled,
  notifyBookingNoShow,
  notifyQueueStatus,
} = require("../services/notificationService");

const BUSINESS_TIME_ZONE = process.env.BUSINESS_TIME_ZONE || "Asia/Jakarta";
const ACTIVE_STATUSES = ["waiting", "called", "serving"];
const WEEKDAY_NUMBERS = {
  Sun: 0,
  Mon: 1,
  Tue: 2,
  Wed: 3,
  Thu: 4,
  Fri: 5,
  Sat: 6,
};

class RequestError extends Error {
  constructor(statusCode, message) {
    super(message);
    this.statusCode = statusCode;
  }
}

const withTransaction = async (operation, label) => {
  const client = await pool.connect();
  try {
    await client.query("BEGIN");
    const result = await operation(client);
    await client.query("COMMIT");
    return result;
  } catch (error) {
    try {
      await client.query("ROLLBACK");
    } catch (rollbackError) {
      console.error(`${label} rollback error:`, rollbackError.message);
    }
    throw error;
  } finally {
    client.release();
  }
};

const respondError = (res, error, operation, fallbackMessage) => {
  if (error instanceof RequestError) {
    return res.status(error.statusCode).json({
      success: false,
      message: error.message,
    });
  }
  if (error.code === "23505") {
    return res.status(409).json({
      success: false,
      message: "Antrean sudah digunakan atau nomor antrean duplikat",
    });
  }
  console.error(`${operation} error:`, error.stack || error.message);
  return res.status(500).json({
    success: false,
    message: fallbackMessage,
  });
};

const localIso = (date) => {
  const value = new Date(date);
  if (!Number.isFinite(value.getTime())) return null;
  return value.toISOString();
};

const getDurationMinutes = (rows) =>
  rows.reduce(
    (total, row) =>
      total +
      Math.max(0, Number(row.duration_minutes || 0)) *
        Math.max(1, Number(row.quantity || 1)),
    0
  );

const calculateSmartEta = (queues, now = Date.now()) => {
  const estimates = new Map();
  const active = queues.filter((item) => ACTIVE_STATUSES.includes(item.status));
  const serving = active
    .filter((item) => item.status === "serving")
    .sort((a, b) => Number(a.queue_number) - Number(b.queue_number));
  const appointments = active
    .filter((item) => item.status !== "serving" && item.source !== "walk_in")
    .sort(
      (a, b) =>
        new Date(a.booking_start_at).getTime() -
          new Date(b.booking_start_at).getTime() ||
        Number(a.queue_number) - Number(b.queue_number)
    );
  const walkIns = active
    .filter((item) => item.status !== "serving" && item.source === "walk_in")
    .sort(
      (a, b) =>
        new Date(a.created_at).getTime() - new Date(b.created_at).getTime() ||
        Number(a.queue_number) - Number(b.queue_number)
    );
  const durationMs = (queue) =>
    Math.max(1, Number(queue.duration_minutes || 0)) * 60_000;
  const setEstimate = (queue, start, end) => {
    estimates.set(queue.id, {
      estimated_start_at:
        start === null ? null : new Date(Math.max(now, start)).toISOString(),
      estimated_end_at: end === null ? null : new Date(end).toISOString(),
      wait_minutes:
        start === null
          ? null
          : Math.max(0, Math.ceil((Math.max(now, start) - now) / 60_000)),
    });
  };

  let cursor = now;
  let cursorIsKnown = true;
  for (const queue of serving) {
    const startedAt = queue.started_at
      ? new Date(queue.started_at).getTime()
      : Number.NaN;
    const end = startedAt + durationMs(queue);
    if (!Number.isFinite(startedAt) || end <= now) {
      setEstimate(queue, Number.isFinite(startedAt) ? startedAt : null, null);
      cursorIsKnown = false;
      continue;
    }
    setEstimate(queue, startedAt, end);
    cursor = Math.max(cursor, end);
  }

  if (!cursorIsKnown) {
    for (const queue of [...appointments, ...walkIns]) {
      setEstimate(queue, null, null);
    }
    return estimates;
  }

  let walkInIndex = 0;
  for (const appointment of appointments) {
    const appointmentStart = new Date(appointment.booking_start_at).getTime();
    if (!Number.isFinite(appointmentStart)) {
      setEstimate(appointment, null, null);
      cursorIsKnown = false;
      break;
    }

    while (
      walkInIndex < walkIns.length &&
      cursor + durationMs(walkIns[walkInIndex]) <=
        Math.max(now, appointmentStart)
    ) {
      const walkIn = walkIns[walkInIndex++];
      const end = cursor + durationMs(walkIn);
      setEstimate(walkIn, cursor, end);
      cursor = end;
    }

    const start = Math.max(cursor, appointmentStart);
    const end = start + durationMs(appointment);
    setEstimate(appointment, start, end);
    cursor = end;
  }

  if (!cursorIsKnown) {
    for (; walkInIndex < walkIns.length; walkInIndex += 1) {
      setEstimate(walkIns[walkInIndex], null, null);
    }
    return estimates;
  }

  for (; walkInIndex < walkIns.length; walkInIndex += 1) {
    const walkIn = walkIns[walkInIndex];
    const start = cursor;
    const end = start + durationMs(walkIn);
    setEstimate(walkIn, start, end);
    cursor = end;
  }

  return estimates;
};

const loadQueueDetails = async (client, queueId) => {
  const result = await client.query(
    `SELECT q.id, q.booking_id, q.barber_id, q.queue_date, q.queue_number,
            q.status, q.estimated_start_at, q.estimated_end_at,
            q.checked_in_at, q.started_at, q.completed_at, q.cancelled_at,
            q.created_at, q.updated_at,
            b.customer_id, b.source,
            b.guest_customer_name, b.guest_phone_number,
            b.start_at AS booking_start_at,
            b.end_at AS booking_end_at, b.status AS booking_status,
            COALESCE(b.guest_customer_name, customer.full_name) AS customer_name,
            barber_user.full_name AS barber_name
     FROM queues q
     JOIN bookings b ON b.id = q.booking_id
     LEFT JOIN users customer ON customer.id = b.customer_id
     JOIN barbers barber ON barber.id = q.barber_id
     JOIN users barber_user ON barber_user.id = barber.user_id
     WHERE q.id = $1`,
    [queueId]
  );
  if (result.rows.length === 0) return null;

  const items = await client.query(
    `SELECT service_name, quantity, duration_minutes
     FROM booking_items
     WHERE booking_id = $1
     ORDER BY created_at ASC, id ASC`,
    [result.rows[0].booking_id]
  );
  return { ...result.rows[0], items: items.rows,
    duration_minutes: getDurationMinutes(items.rows) };
};

const refreshQueueEta = async (client, barberId, queueDate) => {
  await client.query(
    `UPDATE queues
     SET estimated_start_at = NULL,
         estimated_end_at = NULL,
         updated_at = CURRENT_TIMESTAMP
     WHERE barber_id = $1
       AND queue_date = $2::date
       AND status IN ('completed', 'cancelled')`,
    [barberId, queueDate]
  );
  const result = await client.query(
    `SELECT q.id, q.status, q.queue_number, q.started_at, q.created_at,
            b.start_at AS booking_start_at, b.source,
            COALESCE((
              SELECT SUM(bi.duration_minutes * bi.quantity)
              FROM booking_items bi
              WHERE bi.booking_id = b.id
            ), 0)::integer AS duration_minutes
     FROM queues q
     JOIN bookings b ON b.id = q.booking_id
     WHERE q.barber_id = $1
       AND q.queue_date = $2::date
       AND q.status = ANY($3::varchar[])
     ORDER BY q.queue_number ASC, q.id ASC`,
    [barberId, queueDate, ACTIVE_STATUSES]
  );
  const estimates = calculateSmartEta(result.rows);
  for (const queue of result.rows) {
    const estimate = estimates.get(queue.id);
    if (!estimate) continue;
    await client.query(
      `UPDATE queues
       SET estimated_start_at = $2::timestamptz,
           estimated_end_at = $3::timestamptz,
           updated_at = CURRENT_TIMESTAMP
       WHERE id = $1`,
      [queue.id, estimate.estimated_start_at, estimate.estimated_end_at]
    );
  }
};

const getLocalQueueDate = (bookingStartAt) => {
  const parts = Object.fromEntries(
    new Intl.DateTimeFormat("en-US", {
    timeZone: BUSINESS_TIME_ZONE,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    }).formatToParts(new Date(bookingStartAt))
      .map(({ type, value }) => [type, value])
  );
  return `${parts.year}-${parts.month}-${parts.day}`;
};

const createQueueForConfirmedBooking = async (client, bookingId) => {
  const existing = await client.query(
    "SELECT id FROM queues WHERE booking_id = $1",
    [bookingId]
  );
  if (existing.rows.length > 0) return existing.rows[0];

  const bookingReference = await client.query(
    "SELECT barber_id FROM bookings WHERE id = $1",
    [bookingId]
  );
  if (bookingReference.rows.length === 0) {
    throw new RequestError(404, "Reservasi tidak ditemukan");
  }
  await lockBarberRow(client, bookingReference.rows[0].barber_id);

  const booking = await client.query(
    `SELECT b.id, b.barber_id, b.customer_id, b.start_at, b.status
     FROM bookings b
     WHERE b.id = $1
     FOR UPDATE`,
    [bookingId]
  );
  if (booking.rows.length === 0) {
    throw new RequestError(404, "Reservasi tidak ditemukan");
  }
  if (booking.rows[0].barber_id !== bookingReference.rows[0].barber_id) {
    throw new RequestError(409, "Barber reservasi sudah berubah");
  }
  if (booking.rows[0].status !== "confirmed") return null;

  const queueDate = getLocalQueueDate(booking.rows[0].start_at);
  const numberResult = await client.query(
    `SELECT COALESCE(MAX(queue_number), 0)::integer + 1 AS next_number
     FROM queues
     WHERE barber_id = $1 AND queue_date = $2::date`,
    [booking.rows[0].barber_id, queueDate]
  );

  const result = await client.query(
    `INSERT INTO queues (
       booking_id, barber_id, queue_date, queue_number, status
     )
     VALUES ($1, $2, $3::date, $4, 'waiting')
     RETURNING id`,
    [
      bookingId,
      booking.rows[0].barber_id,
      queueDate,
      numberResult.rows[0].next_number,
    ]
  );
  await refreshQueueEta(client, booking.rows[0].barber_id, queueDate);
  return result.rows[0];
};

const createWalkInQueue = async (req, res) => {
  const validation = createWalkInSchema.safeParse(req.body);
  if (!validation.success) {
    return res.status(400).json({
      success: false,
      message: "Data antrean walk-in tidak valid",
      errors: validation.error.issues,
    });
  }

  try {
    const created = await withTransaction(async (client) => {
      const { itemSnapshots, totalDuration, totalPrice } =
        await loadActiveServices(client, [
          { service_id: validation.data.service_id, quantity: 1 },
        ]);
      if (totalDuration > 24 * 60) {
        throw new RequestError(409, "Durasi layanan melebihi satu hari");
      }
      const service = itemSnapshots[0];
      const now = new Date();
      const queueDate = getLocalQueueDate(now.toISOString());
      const weekday = new Intl.DateTimeFormat("en-US", {
        timeZone: BUSINESS_TIME_ZONE,
        weekday: "short",
      }).format(now);
      const dayOfWeek = WEEKDAY_NUMBERS[weekday];
      const candidateResult = await client.query(
        `SELECT b.id, u.full_name AS barber_name
         FROM barbers b
         JOIN users u ON u.id = b.user_id
         JOIN barber_services bs ON bs.barber_id = b.id
         WHERE bs.service_id = $1
           AND b.is_available = TRUE
           AND u.is_active = TRUE
           AND u.role = 'barber'
           AND NOT EXISTS (
             SELECT 1
             FROM barber_time_off time_off
             WHERE time_off.barber_id = b.id
               AND time_off.leave_date = $2::date
           )
           AND EXISTS (
             SELECT 1
             FROM schedules schedule
             WHERE schedule.barber_id = b.id
               AND schedule.day_of_week = $3::smallint
               AND schedule.is_available = TRUE
           )
           AND ($4::uuid IS NULL OR b.id = $4::uuid)
         ORDER BY b.id ASC
         FOR UPDATE OF b, u, bs`,
        [
          validation.data.service_id,
          queueDate,
          dayOfWeek,
          validation.data.barber_id ?? null,
        ]
      );
      if (candidateResult.rows.length === 0) {
        throw new RequestError(
          409,
          validation.data.barber_id
            ? "Barber tidak aktif, tidak bekerja hari ini, atau tidak dapat mengerjakan layanan tersebut"
            : "Tidak ada barber aktif yang dapat mengerjakan layanan ini hari ini"
        );
      }

      const candidates = [];
      for (const barber of candidateResult.rows) {
        const queueResult = await client.query(
          `SELECT q.id, q.status, q.queue_number, q.started_at, q.created_at,
                  b.start_at AS booking_start_at, b.source,
                  COALESCE((
                    SELECT SUM(bi.duration_minutes * bi.quantity)
                    FROM booking_items bi
                    WHERE bi.booking_id = b.id
                  ), 0)::integer AS duration_minutes
           FROM queues q
           JOIN bookings b ON b.id = q.booking_id
           WHERE q.barber_id = $1
             AND q.queue_date = $2::date
             AND q.status = ANY($3::varchar[])
           ORDER BY q.queue_number ASC, q.id ASC`,
          [barber.id, queueDate, ACTIVE_STATUSES]
        );
        const numberResult = await client.query(
          `SELECT COALESCE(MAX(queue_number), 0)::integer + 1 AS next_number
           FROM queues
           WHERE barber_id = $1 AND queue_date = $2::date`,
          [barber.id, queueDate]
        );
        const candidateId = `walk-in-candidate-${barber.id}`;
        const simulation = [
          ...queueResult.rows,
          {
            id: candidateId,
            status: "waiting",
            source: "walk_in",
            queue_number: numberResult.rows[0].next_number,
            booking_start_at: now.toISOString(),
            created_at: now.toISOString(),
            duration_minutes: totalDuration,
          },
        ];
        const eta = calculateSmartEta(simulation, now.getTime()).get(
          candidateId
        );
        candidates.push({
          ...barber,
          nextNumber: numberResult.rows[0].next_number,
          queueDate,
          eta,
          activeCount: queueResult.rows.length,
        });
      }

      candidates.sort((first, second) => {
        if (first.eta.wait_minutes !== null || second.eta.wait_minutes !== null) {
          if (first.eta.wait_minutes === null) return 1;
          if (second.eta.wait_minutes === null) return -1;
          if (first.eta.wait_minutes !== second.eta.wait_minutes) {
            return first.eta.wait_minutes - second.eta.wait_minutes;
          }
        }
        return (
          first.activeCount - second.activeCount ||
          first.barber_name.localeCompare(second.barber_name) ||
          first.id.localeCompare(second.id)
        );
      });
      const barber = candidates[0];
      const startAt = barber.eta.estimated_start_at
        ? new Date(barber.eta.estimated_start_at)
        : now;
      const endAt = new Date(startAt.getTime() + totalDuration * 60_000);
      const bookingCode = `WI-${crypto.randomBytes(10).toString("hex").toUpperCase()}`;
      const bookingResult = await client.query(
        `INSERT INTO bookings (
           customer_id, barber_id, booking_code, start_at, end_at, status,
           total_price, source, guest_customer_name, guest_phone_number
         )
         VALUES (NULL, $1, $2, $3::timestamptz, $4::timestamptz, 'confirmed',
                 $5, 'walk_in', $6, $7)
         RETURNING id`,
        [
          barber.id,
          bookingCode,
          startAt.toISOString(),
          endAt.toISOString(),
          totalPrice,
          validation.data.customer_name,
          validation.data.phone_number || null,
        ]
      );
      const bookingId = bookingResult.rows[0].id;
      await client.query(
        `INSERT INTO booking_items (
           booking_id, service_id, service_name, quantity, unit_price,
           duration_minutes
         )
         VALUES ($1, $2, $3, 1, $4, $5)`,
        [
          bookingId,
          service.id,
          service.service_name,
          service.price,
          service.duration_minutes,
        ]
      );
      const queueResult = await client.query(
        `INSERT INTO queues (
           booking_id, barber_id, queue_date, queue_number, status, checked_in_at
         )
         VALUES ($1, $2, $3::date, $4, 'waiting', CURRENT_TIMESTAMP)
         RETURNING id, queue_number`,
        [bookingId, barber.id, queueDate, barber.nextNumber]
      );
      await refreshQueueEta(client, barber.id, queueDate);
      const queue = await loadQueueDetails(client, queueResult.rows[0].id);
      return {
        ...queue,
        source: "walk_in",
        service_name: service.service_name,
        total_price: totalPrice,
        duration_minutes: totalDuration,
        wait_minutes: barber.eta.wait_minutes,
        estimate_is_approximate: barber.eta.wait_minutes !== null,
      };
    }, "Create walk-in queue");

    return res.status(201).json({
      success: true,
      message: "Antrean walk-in berhasil ditambahkan",
      data: created,
    });
  } catch (error) {
    return respondError(
      res,
      error,
      "Create walk-in queue",
      "Gagal menambahkan antrean walk-in"
    );
  }
};

const lockQueueForRole = async (client, queueId, user) => {
  const barberRef = await client.query(
    "SELECT barber_id FROM queues WHERE id = $1",
    [queueId]
  );
  if (barberRef.rows.length === 0) {
    throw new RequestError(404, "Antrean tidak ditemukan");
  }

  await lockBarberRow(client, barberRef.rows[0].barber_id);

  const result = await client.query(
    `SELECT q.id, q.booking_id, q.barber_id, q.queue_date, q.queue_number,
            q.status, q.checked_in_at, q.started_at,
            b.customer_id, b.booking_code, b.source,
            b.status AS booking_status,
            barber.user_id AS barber_user_id
     FROM queues q
     JOIN bookings b ON b.id = q.booking_id
     JOIN barbers barber ON barber.id = q.barber_id
     WHERE q.id = $1
     FOR UPDATE OF q, b`,
    [queueId]
  );
  if (result.rows.length === 0) {
    throw new RequestError(404, "Antrean tidak ditemukan");
  }
  const queue = result.rows[0];

  if (user.role === "customer" && queue.customer_id !== user.id) {
    throw new RequestError(404, "Antrean tidak ditemukan");
  }
  if (user.role === "barber" && queue.barber_user_id !== user.id) {
    throw new RequestError(404, "Antrean tidak ditemukan");
  }
  return queue;
};

const lockBarberRow = async (client, barberId) => {
  const barber = await client.query(
    "SELECT id FROM barbers WHERE id = $1 FOR UPDATE",
    [barberId]
  );
  if (barber.rows.length === 0) {
    throw new RequestError(404, "Barber tidak ditemukan");
  }
  return barber;
};

const lockBarberForServing = async (client, barberId, excludeQueueId = null) => {
  const barber = await lockBarberRow(client, barberId);

  const serving = await client.query(
    `SELECT id, queue_number
     FROM queues
     WHERE barber_id = $1
       AND status = 'serving'
       AND ($2::uuid IS NULL OR id <> $2::uuid)
     ORDER BY started_at ASC NULLS LAST, queue_number ASC, id ASC
     LIMIT 1
     FOR UPDATE`,
    [barberId, excludeQueueId]
  );
  if (serving.rows.length > 0) {
    throw new RequestError(
      409,
      "Barber masih melayani pelanggan lain. Selesaikan layanan aktif sebelum memulai antrean berikutnya."
    );
  }

  return barber.rows[0];
};

const getMyQueues = async (req, res) => {
  try {
    const result = await withTransaction(async (client) => {
      const activeQueues = await client.query(
        `SELECT DISTINCT q.barber_id, q.queue_date
         FROM queues q
         JOIN bookings b ON b.id = q.booking_id
         WHERE b.customer_id = $1
           AND q.status = ANY($2::varchar[])
         ORDER BY q.barber_id ASC, q.queue_date ASC`,
        [req.user.id, ACTIVE_STATUSES]
      );
      for (const queue of activeQueues.rows) {
        await lockBarberRow(client, queue.barber_id);
        await refreshQueueEta(client, queue.barber_id, queue.queue_date);
      }

      return client.query(
        `SELECT q.id, q.booking_id, q.barber_id, q.queue_date, q.queue_number,
                q.status, q.estimated_start_at, q.estimated_end_at,
                q.checked_in_at, q.started_at, q.completed_at, q.cancelled_at,
                barber_user.full_name AS barber_name,
                b.status AS booking_status
         FROM queues q
         JOIN bookings b ON b.id = q.booking_id
         JOIN barbers barber ON barber.id = q.barber_id
         JOIN users barber_user ON barber_user.id = barber.user_id
         WHERE b.customer_id = $1
         ORDER BY q.queue_date DESC, q.queue_number ASC`,
        [req.user.id]
      );
    }, "Get my queues");
    return res.status(200).json({
      success: true,
      message: "Daftar antrean berhasil diambil",
      data: result.rows,
    });
  } catch (error) {
    return respondError(res, error, "Get my queues", "Gagal mengambil antrean");
  }
};

const getTodayQueues = async (req, res) => {
  const validation = require("../validators/queueValidator")
    .barberIdSchema.safeParse(req.params.barberId);
  if (!validation.success) {
    return res.status(400).json({ success: false, message: "ID barber tidak valid" });
  }

  try {
    const result = await withTransaction(async (client) => {
      if (req.user.role === "barber") {
        const owned = await client.query(
          "SELECT id FROM barbers WHERE id = $1 AND user_id = $2",
          [validation.data, req.user.id]
        );
        if (owned.rows.length === 0) {
          throw new RequestError(404, "Barber tidak ditemukan");
        }
      }
      await lockBarberRow(client, validation.data);

      const today = getLocalQueueDate(new Date().toISOString());
      await refreshQueueEta(client, validation.data, today);
      const queues = await client.query(
        `SELECT q.id, q.booking_id, q.queue_number, q.status,
                q.estimated_start_at, q.estimated_end_at,
                q.checked_in_at, q.started_at, q.completed_at, q.cancelled_at,
                b.customer_id,
                COALESCE(b.guest_customer_name, customer.full_name) AS customer_name,
                b.source
         FROM queues q
         JOIN bookings b ON b.id = q.booking_id
         LEFT JOIN users customer ON customer.id = b.customer_id
         WHERE q.barber_id = $1
           AND q.queue_date = $2::date
         ORDER BY q.queue_number ASC`,
        [validation.data, today]
      );
      return queues.rows;
    }, "Get today's queues");

    return res.status(200).json({
      success: true,
      message: "Antrean harian berhasil diambil",
      data: result,
    });
  } catch (error) {
    return respondError(res, error, "Get today's queues", "Gagal mengambil antrean harian");
  }
};

const getQueueById = async (req, res) => {
  const validation = queueIdSchema.safeParse(req.params.id);
  if (!validation.success) {
    return res.status(400).json({ success: false, message: "ID antrean tidak valid" });
  }
  try {
    const result = await withTransaction(async (client) => {
      const queue = await lockQueueForRole(client, validation.data, req.user);
      await refreshQueueEta(client, queue.barber_id, queue.queue_date);
      return loadQueueDetails(client, queue.id);
    }, "Get queue detail");
    return res.status(200).json({
      success: true,
      message: "Detail antrean berhasil diambil",
      data: result,
    });
  } catch (error) {
    return respondError(res, error, "Get queue detail", "Gagal mengambil detail antrean");
  }
};

const callQueue = async (req, res) => changeQueueStatus(req, res, "called");
const startQueue = async (req, res) => changeQueueStatus(req, res, "serving");
const completeQueue = async (req, res) => changeQueueStatus(req, res, "completed");

const changeQueueStatus = async (req, res, nextStatus) => {
  const validation = queueIdSchema.safeParse(req.params.id);
  if (!validation.success) {
    return res.status(400).json({ success: false, message: "ID antrean tidak valid" });
  }
  const allowed = {
    called: ["waiting"],
    serving: ["called", "waiting"],
    completed: ["serving"],
  };

  try {
    const queue = await withTransaction(async (client) => {
      const current = await lockQueueForRole(client, validation.data, req.user);
      if (!allowed[nextStatus].includes(current.status)) {
        throw new RequestError(
          409,
          `Status antrean ${current.status} tidak dapat diubah menjadi ${nextStatus}`
        );
      }
      if (nextStatus === "serving") {
        if (current.booking_status !== "confirmed") {
          throw new RequestError(
            409,
            "Reservasi tidak lagi menunggu untuk dilayani"
          );
        }
        if (current.checked_in_at === null) {
          throw new RequestError(
            409,
            "Pelanggan harus check-in sebelum layanan dimulai"
          );
        }
        await lockBarberForServing(client, current.barber_id, current.id);
      }
      if (
        nextStatus === "completed" &&
        current.booking_status !== "in_progress"
      ) {
        throw new RequestError(409, "Reservasi belum sedang dilayani");
      }
      let extraSet = "";
      if (nextStatus === "serving") {
        extraSet = ", started_at = COALESCE(started_at, CURRENT_TIMESTAMP)";
      }
      if (nextStatus === "completed") {
        extraSet = ", completed_at = COALESCE(completed_at, CURRENT_TIMESTAMP)";
      }
      const queueUpdate = await client.query(
        `UPDATE queues
         SET status = $2, updated_at = CURRENT_TIMESTAMP ${extraSet}
         WHERE id = $1
         RETURNING id, queue_number`,
        [current.id, nextStatus]
      );
      if (queueUpdate.rows.length === 0) {
        throw new RequestError(409, "Status antrean sudah berubah");
      }

      const bookingStatus =
        nextStatus === "serving"
          ? "in_progress"
          : nextStatus === "completed"
            ? "awaiting_payment"
            : null;
      if (bookingStatus) {
        const previousBookingStatus =
          bookingStatus === "in_progress" ? "confirmed" : "in_progress";
        const bookingUpdate = await client.query(
          `UPDATE bookings
           SET status = $2, updated_at = CURRENT_TIMESTAMP
           WHERE id = $1 AND status = $3
           RETURNING id`,
          [current.booking_id, bookingStatus, previousBookingStatus]
        );
        if (bookingUpdate.rows.length === 0) {
          throw new RequestError(409, "Status reservasi sudah berubah");
        }
      }
      if (bookingStatus === "awaiting_payment") {
        await createPendingCashPayment(client, current.booking_id);
      }
      if (current.customer_id) {
        await notifyQueueStatus(
          client,
          {
            customerId: current.customer_id,
            bookingCode: current.booking_code,
            queueNumber: current.queue_number,
          },
          nextStatus
        );
      }
      await refreshQueueEta(client, current.barber_id, current.queue_date);
      return loadQueueDetails(client, current.id);
    }, `Change queue to ${nextStatus}`);

    return res.status(200).json({
      success: true,
      message: `Status antrean berhasil diubah menjadi ${nextStatus}`,
      data: queue,
    });
  } catch (error) {
    return respondError(res, error, `Change queue ${nextStatus}`, "Gagal mengubah status antrean");
  }
};

const cancelQueue = async (req, res) => {
  const validation = queueIdSchema.safeParse(req.params.id);
  if (!validation.success) {
    return res.status(400).json({ success: false, message: "ID antrean tidak valid" });
  }
  try {
    const queue = await withTransaction(async (client) => {
      const current = await lockQueueForRole(client, validation.data, req.user);
      if (!ACTIVE_STATUSES.includes(current.status)) {
        throw new RequestError(409, "Antrean ini tidak dapat dibatalkan");
      }
      if (current.status === "serving" && req.user.role !== "admin") {
        throw new RequestError(409, "Layanan yang sedang berlangsung tidak dapat dibatalkan");
      }

      const queueUpdate = await client.query(
        `UPDATE queues
         SET status = 'cancelled',
             cancelled_at = COALESCE(cancelled_at, CURRENT_TIMESTAMP),
             updated_at = CURRENT_TIMESTAMP
         WHERE id = $1
         RETURNING id`,
        [current.id]
      );
      if (queueUpdate.rows.length === 0) {
        throw new RequestError(409, "Status antrean sudah berubah");
      }
      const bookingUpdate = await client.query(
        `UPDATE bookings
         SET status = 'cancelled', updated_at = CURRENT_TIMESTAMP
         WHERE id = $1
           AND status IN ('pending', 'confirmed', 'in_progress')
         RETURNING id`,
        [current.booking_id]
      );
      if (bookingUpdate.rows.length > 0 && current.customer_id) {
        await notifyBookingCancelled(client, {
          customerId: current.customer_id,
          barberUserId: current.barber_user_id,
          bookingCode: current.booking_code,
        });
      }
      await refreshQueueEta(client, current.barber_id, current.queue_date);
      return loadQueueDetails(client, current.id);
    }, "Cancel queue");

    return res.status(200).json({
      success: true,
      message: "Antrean berhasil dibatalkan",
      data: queue,
    });
  } catch (error) {
    return respondError(res, error, "Cancel queue", "Gagal membatalkan antrean");
  }
};

const manualCheckInBooking = async (req, res) => {
  const validation = bookingIdSchema.safeParse(req.params.id);
  if (!validation.success) {
    return res.status(400).json({
      success: false,
      message: "ID reservasi tidak valid",
      errors: validation.error.issues,
    });
  }

  try {
    const queue = await withTransaction(async (client) => {
      const bookingReference = await client.query(
        "SELECT barber_id FROM bookings WHERE id = $1",
        [validation.data]
      );
      if (bookingReference.rows.length === 0) {
        throw new RequestError(404, "Reservasi tidak ditemukan");
      }
      await lockBarberRow(client, bookingReference.rows[0].barber_id);

      const result = await client.query(
        `SELECT q.id, q.barber_id, q.queue_date, q.status, q.checked_in_at,
                q.started_at, b.status AS booking_status, b.start_at,
                b.start_at + INTERVAL '10 minutes' >= statement_timestamp()
                  AS within_check_in_window
         FROM queues q
         JOIN bookings b ON b.id = q.booking_id
         WHERE b.id = $1
         FOR UPDATE OF q, b`,
        [validation.data]
      );
      if (result.rows.length === 0) {
        throw new RequestError(404, "Antrean reservasi tidak ditemukan");
      }
      const current = result.rows[0];
      if (
        current.booking_status !== "confirmed" ||
        !["waiting", "called"].includes(current.status) ||
        current.started_at !== null
      ) {
        throw new RequestError(
          409,
          "Reservasi tidak dapat di-check-in pada status ini"
        );
      }
      if (current.checked_in_at !== null) {
        throw new RequestError(409, "Reservasi sudah melakukan check-in");
      }
      if (!current.within_check_in_window) {
        throw new RequestError(
          409,
          "Batas check-in 10 menit telah lewat; reservasi akan ditandai no-show"
        );
      }

      await client.query(
        `UPDATE queues
         SET checked_in_at = CURRENT_TIMESTAMP,
             updated_at = CURRENT_TIMESTAMP
         WHERE id = $1`,
        [current.id]
      );
      await refreshQueueEta(client, current.barber_id, current.queue_date);
      return loadQueueDetails(client, current.id);
    }, "Manual booking check-in");

    return res.status(200).json({
      success: true,
      message: "Check-in manual berhasil",
      data: queue,
    });
  } catch (error) {
    return respondError(
      res,
      error,
      "Manual booking check-in",
      "Gagal melakukan check-in manual"
    );
  }
};

const checkInQueue = async (req, res) => {
  const validation = queueIdSchema.safeParse(req.params.id);
  if (!validation.success) {
    return res.status(400).json({ success: false, message: "ID antrean tidak valid" });
  }
  const tokenValidation = qrTokenSchema.safeParse(req.body?.qr_token);
  if (!tokenValidation.success) {
    return res.status(400).json({ success: false, message: "QR token tidak valid" });
  }
  return performCheckIn(res, req.user, validation.data, tokenValidation.data);
};

const checkInByToken = async (req, res) => {
  const validation = checkInByTokenSchema.safeParse(req.body);
  if (!validation.success) {
    return res.status(400).json({ success: false, message: "QR token tidak valid" });
  }
  return performCheckIn(res, req.user, null, validation.data.qr_token);
};

const performCheckIn = async (res, user, queueId, token) => {
  try {
    const queue = await withTransaction(async (client) => {
      const barberReference = await client.query(
        `SELECT q.barber_id
         FROM queues q
         WHERE q.qr_token = $1
           AND ($2::uuid IS NULL OR q.id = $2::uuid)`,
        [token, queueId]
      );
      if (barberReference.rows.length === 0) {
        throw new RequestError(404, "Antrean atau QR token tidak ditemukan");
      }
      await lockBarberRow(client, barberReference.rows[0].barber_id);

      const result = await client.query(
        `SELECT q.id, q.barber_id, q.queue_date, q.status, q.checked_in_at,
                q.started_at, b.customer_id, b.status AS booking_status,
                b.start_at + INTERVAL '10 minutes' >= statement_timestamp()
                  AS within_check_in_window
         FROM queues q
         JOIN bookings b ON b.id = q.booking_id
         WHERE q.qr_token = $1
           AND ($2::uuid IS NULL OR q.id = $2::uuid)
         FOR UPDATE OF q`,
        [token, queueId]
      );
      if (result.rows.length === 0) {
        throw new RequestError(404, "Antrean atau QR token tidak ditemukan");
      }
      const current = result.rows[0];
      if (current.barber_id !== barberReference.rows[0].barber_id) {
        throw new RequestError(409, "Barber antrean sudah berubah");
      }
      if (current.customer_id !== user.id) {
        throw new RequestError(404, "Antrean tidak ditemukan");
      }
      if (current.checked_in_at !== null) {
        throw new RequestError(409, "QR token sudah digunakan untuk check-in");
      }
      if (
        current.booking_status !== "confirmed" ||
        !["waiting", "called"].includes(current.status) ||
        current.started_at !== null
      ) {
        throw new RequestError(409, "Antrean sudah tidak aktif");
      }
      if (!current.within_check_in_window) {
        throw new RequestError(
          409,
          "Batas check-in 10 menit telah lewat; reservasi akan ditandai no-show"
        );
      }

      await client.query(
        `UPDATE queues
         SET checked_in_at = COALESCE(checked_in_at, CURRENT_TIMESTAMP),
             updated_at = CURRENT_TIMESTAMP
         WHERE id = $1`,
        [current.id]
      );
      await refreshQueueEta(client, current.barber_id, current.queue_date);
      return loadQueueDetails(client, current.id);
    }, "Queue check-in");
    return res.status(200).json({
      success: true,
      message: "Check-in berhasil",
      data: queue,
    });
  } catch (error) {
    return respondError(res, error, "Queue check-in", "Gagal melakukan check-in");
  }
};

const markQueueNoShowIfOverdue = async (queueId) => {
  return withTransaction(async (client) => {
    const reference = await client.query(
      "SELECT barber_id FROM queues WHERE id = $1",
      [queueId]
    );
    if (reference.rows.length === 0) return false;
    await lockBarberRow(client, reference.rows[0].barber_id);

    const result = await client.query(
      `SELECT q.id, q.barber_id, q.queue_date, q.queue_number, q.status,
              q.checked_in_at, q.started_at, b.id AS booking_id,
              b.customer_id, b.booking_code, b.status AS booking_status,
              b.start_at + INTERVAL '10 minutes' < statement_timestamp()
                AS grace_period_expired
       FROM queues q
       JOIN bookings b ON b.id = q.booking_id
       WHERE q.id = $1
       FOR UPDATE OF q, b`,
      [queueId]
    );
    if (result.rows.length === 0) return false;
    const current = result.rows[0];
    if (
      current.booking_status !== "confirmed" ||
      !["waiting", "called"].includes(current.status) ||
      current.checked_in_at !== null ||
      current.started_at !== null ||
      !current.grace_period_expired
    ) {
      return false;
    }

    const queueUpdate = await client.query(
      `UPDATE queues
       SET status = 'cancelled',
           cancelled_at = COALESCE(cancelled_at, CURRENT_TIMESTAMP),
           updated_at = CURRENT_TIMESTAMP
       WHERE id = $1
         AND status IN ('waiting', 'called')
         AND checked_in_at IS NULL
         AND started_at IS NULL
       RETURNING id`,
      [current.id]
    );
    if (queueUpdate.rows.length === 0) return false;

    const bookingUpdate = await client.query(
      `UPDATE bookings
       SET status = 'no_show', updated_at = CURRENT_TIMESTAMP
       WHERE id = $1
         AND status = 'confirmed'
         AND start_at + INTERVAL '10 minutes' < statement_timestamp()
       RETURNING id`,
      [current.booking_id]
    );
    if (bookingUpdate.rows.length === 0) {
      throw new RequestError(409, "Status reservasi berubah saat no-show diproses");
    }

    await notifyBookingNoShow(client, {
      customerId: current.customer_id,
      bookingCode: current.booking_code,
      queueNumber: current.queue_number,
    });
    await refreshQueueEta(client, current.barber_id, current.queue_date);
    return true;
  }, "Mark overdue queue no-show");
};

module.exports = {
  createWalkInQueue,
  createQueueForConfirmedBooking,
  refreshQueueEta,
  lockBarberForServing,
  calculateSmartEta,
  getMyQueues,
  getTodayQueues,
  getQueueById,
  callQueue,
  startQueue,
  completeQueue,
  cancelQueue,
  checkInQueue,
  checkInByToken,
  manualCheckInBooking,
  markQueueNoShowIfOverdue,
};
