const pool = require("../config/database");
const {
  barberIdSchema,
  dateOnlySchema,
  createBarberTimeOffSchema,
} = require("../validators/barberTimeOffValidator");

class RequestError extends Error {
  constructor(statusCode, message) {
    super(message);
    this.statusCode = statusCode;
  }
}

const withTransaction = async (operation, label) => {
  const client = await pool.connect();
  let releaseError;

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
      releaseError = rollbackError;
    }

    throw error;
  } finally {
    client.release(releaseError);
  }
};

const lockBarber = async (client, barberId) => {
  const result = await client.query(
    `SELECT b.id
     FROM barbers b
     JOIN users u ON u.id = b.user_id
     WHERE b.id = $1 AND u.role = 'barber'
     FOR UPDATE OF b, u`,
    [barberId]
  );

  if (result.rows.length === 0) {
    throw new RequestError(404, "Barber tidak ditemukan");
  }
};

const respondWithError = (res, error, operation, fallbackMessage) => {
  if (error instanceof RequestError) {
    return res.status(error.statusCode).json({
      success: false,
      message: error.message,
    });
  }

  if (error.code === "23505") {
    return res.status(409).json({
      success: false,
      message: "Tanggal cuti sudah ditetapkan untuk barber ini",
    });
  }

  console.error(`${operation} error:`, error.message);
  return res.status(500).json({
    success: false,
    message: fallbackMessage,
  });
};

const createBarberTimeOff = async (req, res) => {
  const barberValidation = barberIdSchema.safeParse(req.params.barberId);
  const bodyValidation = createBarberTimeOffSchema.safeParse(req.body);

  if (!barberValidation.success || !bodyValidation.success) {
    return res.status(400).json({
      success: false,
      message: "ID barber atau tanggal cuti tidak valid",
      errors: [
        ...(barberValidation.success
          ? []
          : barberValidation.error.issues),
        ...(bodyValidation.success ? [] : bodyValidation.error.issues),
      ],
    });
  }

  const barberId = barberValidation.data;
  const leaveDate = bodyValidation.data.leave_date;

  try {
    const timeOff = await withTransaction(async (client) => {
      await lockBarber(client, barberId);
      const bookingResult = await client.query(
        `SELECT id
         FROM bookings
         WHERE barber_id = $1
           AND status IN ('pending', 'confirmed', 'in_progress')
           AND start_at < (($2::date + 1)::timestamp AT TIME ZONE 'Asia/Jakarta')
           AND end_at > (($2::date)::timestamp AT TIME ZONE 'Asia/Jakarta')
         LIMIT 1`,
        [barberId, leaveDate]
      );

      if (bookingResult.rows.length > 0) {
        throw new RequestError(
          409,
          "Cuti tidak dapat ditetapkan karena barber memiliki reservasi aktif pada tanggal tersebut"
        );
      }

      const result = await client.query(
        `INSERT INTO barber_time_off (barber_id, leave_date)
         VALUES ($1, $2::date)
         ON CONFLICT (barber_id, leave_date) DO NOTHING
         RETURNING id, barber_id, leave_date, created_at`,
        [barberId, leaveDate]
      );

      if (result.rows.length === 0) {
        throw new RequestError(
          409,
          "Tanggal cuti sudah ditetapkan untuk barber ini"
        );
      }

      return result.rows[0];
    }, "Create barber time off");

    return res.status(201).json({
      success: true,
      message: "Cuti barber berhasil ditetapkan",
      data: timeOff,
    });
  } catch (error) {
    return respondWithError(
      res,
      error,
      "Create barber time off",
      "Gagal menetapkan cuti barber"
    );
  }
};

const cancelBarberTimeOff = async (req, res) => {
  const barberValidation = barberIdSchema.safeParse(req.params.barberId);
  const dateValidation = dateOnlySchema.safeParse(req.params.leaveDate);

  if (!barberValidation.success || !dateValidation.success) {
    return res.status(400).json({
      success: false,
      message: "ID barber atau tanggal cuti tidak valid",
      errors: [
        ...(barberValidation.success
          ? []
          : barberValidation.error.issues),
        ...(dateValidation.success ? [] : dateValidation.error.issues),
      ],
    });
  }

  const barberId = barberValidation.data;
  const leaveDate = dateValidation.data;

  try {
    const timeOff = await withTransaction(async (client) => {
      await lockBarber(client, barberId);
      const result = await client.query(
        `DELETE FROM barber_time_off
         WHERE barber_id = $1 AND leave_date = $2::date
         RETURNING barber_id, leave_date`,
        [barberId, leaveDate]
      );

      if (result.rows.length === 0) {
        throw new RequestError(404, "Tanggal cuti barber tidak ditemukan");
      }

      return result.rows[0];
    }, "Cancel barber time off");

    return res.status(200).json({
      success: true,
      message: "Cuti barber berhasil dibatalkan",
      data: timeOff,
    });
  } catch (error) {
    return respondWithError(
      res,
      error,
      "Cancel barber time off",
      "Gagal membatalkan cuti barber"
    );
  }
};

module.exports = { createBarberTimeOff, cancelBarberTimeOff };
