const assert = require("node:assert/strict");
const { after, test } = require("node:test");
const crypto = require("node:crypto");
const jwt = require("jsonwebtoken");

require("dotenv").config({ quiet: true });

const runIntegration =
  process.env.RUN_POSTGRES_BARBER_TIME_OFF_INTEGRATION === "1";
const previousJwtSecret = process.env.JWT_SECRET;
const integrationJwtSecret = crypto.randomBytes(32).toString("hex");
process.env.JWT_SECRET = integrationJwtSecret;

const app = require("../src/app");
const pool = require("../src/config/database");
const verifyPostgresTestDatabase = require("./helpers/verifyPostgresTestDatabase");

let server;

const getJakartaDate = (date) => {
  const parts = Object.fromEntries(
    new Intl.DateTimeFormat("en-US", {
      timeZone: "Asia/Jakarta",
      year: "numeric",
      month: "2-digit",
      day: "2-digit",
    })
      .formatToParts(date)
      .map(({ type, value }) => [type, value])
  );
  return `${parts.year}-${parts.month}-${parts.day}`;
};

const createToken = (userId, role) =>
  jwt.sign({ id: userId, role }, integrationJwtSecret);

const insertOne = async (client, sql, params) => {
  const result = await client.query(sql, params);
  return result.rows[0];
};

const assertNoPoolLeaks = () => {
  assert.equal(pool.waitingCount, 0, "pool has queued database requests");
  assert.equal(
    pool.idleCount,
    pool.totalCount,
    "a database client was not returned to the pool"
  );
};

test(
  "PostgreSQL booking and barber leave race: only one operation commits",
  {
    skip: !runIntegration
      ? "Set RUN_POSTGRES_BARBER_TIME_OFF_INTEGRATION=1 to run this PostgreSQL integration test"
      : false,
    timeout: 30000,
  },
  async () => {
    if (
      process.env.DB_NAME?.trim() !== "cukurin_p0_test" ||
      process.env.POSTGRES_TEST_DB_NAME?.trim() !== "cukurin_p0_test"
    ) {
      throw new Error(
        "Race integration test requires DB_NAME and POSTGRES_TEST_DB_NAME to be cukurin_p0_test"
      );
    }

    await verifyPostgresTestDatabase(pool);

    const schemaResult = await pool.query(
      "SELECT to_regclass('public.barber_time_off') AS table_name"
    );
    assert.equal(
      schemaResult.rows[0]?.table_name,
      "barber_time_off",
      "apply migration 017 manually before running this test"
    );

    server = app.listen(0, "127.0.0.1");
    await new Promise((resolve) => server.once("listening", resolve));
    const baseUrl = `http://127.0.0.1:${server.address().port}`;

    const suffix = crypto.randomUUID().replaceAll("-", "");
    const ids = { userIds: [] };
    const leaveDate = getJakartaDate(new Date(Date.now() + 3 * 86_400_000));
    const leaveWeekday = new Date(`${leaveDate}T00:00:00.000Z`).getUTCDay();
    const startAt = new Date(`${leaveDate}T12:00:00+07:00`);
    let cleanupNeeded = false;

    try {
      const setup = await pool.connect();
      try {
        await setup.query("BEGIN");

        const customer = await insertOne(
          setup,
          `INSERT INTO users (
             full_name, email, phone_number, password_hash, role, is_active
           )
           VALUES ($1, $2, $3, 'integration-test-only', 'customer', TRUE)
           RETURNING id`,
          [
            `Race Customer ${suffix}`,
            `race-customer-${suffix}@example.invalid`,
            `90${suffix.slice(0, 12)}`,
          ]
        );
        ids.customerId = customer.id;
        ids.userIds.push(customer.id);

        const barberUser = await insertOne(
          setup,
          `INSERT INTO users (
             full_name, email, phone_number, password_hash, role, is_active
           )
           VALUES ($1, $2, $3, 'integration-test-only', 'barber', TRUE)
           RETURNING id`,
          [
            `Race Barber ${suffix}`,
            `race-barber-${suffix}@example.invalid`,
            `91${suffix.slice(0, 12)}`,
          ]
        );
        ids.barberUserId = barberUser.id;
        ids.userIds.push(barberUser.id);

        const admin = await insertOne(
          setup,
          `INSERT INTO users (
             full_name, email, phone_number, password_hash, role, is_active
           )
           VALUES ($1, $2, $3, 'integration-test-only', 'admin', TRUE)
           RETURNING id`,
          [
            `Race Admin ${suffix}`,
            `race-admin-${suffix}@example.invalid`,
            `92${suffix.slice(0, 12)}`,
          ]
        );
        ids.userIds.push(admin.id);

        const barber = await insertOne(
          setup,
          `INSERT INTO barbers (user_id, bio, is_available)
           VALUES ($1, 'temporary booking and leave race test', TRUE)
           RETURNING id`,
          [barberUser.id]
        );
        ids.barberId = barber.id;

        const service = await insertOne(
          setup,
          `INSERT INTO services (
             service_name, description, price, duration_minutes, is_active
           )
           VALUES ($1, 'temporary race test service', 25000, 30, TRUE)
           RETURNING id`,
          [`Race Service ${suffix}`]
        );
        ids.serviceId = service.id;

        await setup.query(
          `INSERT INTO schedules (
             barber_id, day_of_week, start_time, end_time, is_available
           )
           VALUES ($1, $2, '12:00', '22:00', TRUE)`,
          [barber.id, leaveWeekday]
        );

        await setup.query("COMMIT");
        cleanupNeeded = true;
      } catch (error) {
        await setup.query("ROLLBACK").catch(() => {});
        throw error;
      } finally {
        setup.release();
      }

      const bookingRequest = () =>
        fetch(`${baseUrl}/api/bookings`, {
          method: "POST",
          headers: {
            authorization: `Bearer ${createToken(ids.customerId, "customer")}`,
            "content-type": "application/json",
          },
          body: JSON.stringify({
            barber_id: ids.barberId,
            start_at: startAt.toISOString(),
            items: [{ service_id: ids.serviceId, quantity: 1 }],
          }),
        });
      const leaveRequest = () =>
        fetch(`${baseUrl}/api/barbers/${ids.barberId}/time-off`, {
          method: "POST",
          headers: {
            authorization: `Bearer ${createToken(ids.userIds[2], "admin")}`,
            "content-type": "application/json",
          },
          body: JSON.stringify({ leave_date: leaveDate }),
        });

      let readyCount = 0;
      let releaseRequests;
      const requestGate = new Promise((resolve) => {
        releaseRequests = resolve;
      });
      const startTogether = async (sendRequest) => {
        readyCount += 1;
        if (readyCount === 2) {
          releaseRequests();
        }
        await requestGate;
        return sendRequest();
      };

      const [bookingResponse, leaveResponse] = await Promise.all([
        startTogether(bookingRequest),
        startTogether(leaveRequest),
      ]);
      const [bookingBody, leaveBody] = await Promise.all([
        bookingResponse.json(),
        leaveResponse.json(),
      ]);

      assert.ok(
        (bookingResponse.status === 201 && leaveResponse.status === 409) ||
          (bookingResponse.status === 409 && leaveResponse.status === 201),
        `expected exactly one success; booking=${bookingResponse.status} (${bookingBody.message}), leave=${leaveResponse.status} (${leaveBody.message})`
      );

      const persisted = await pool.query(
        `SELECT
           (SELECT COUNT(*)::integer
            FROM bookings
            WHERE customer_id = $1 AND barber_id = $2) AS booking_count,
           (SELECT COUNT(*)::integer
            FROM barber_time_off
            WHERE barber_id = $2 AND leave_date = $3::date) AS leave_count`,
        [ids.customerId, ids.barberId, leaveDate]
      );
      const bookingCount = persisted.rows[0].booking_count;
      const leaveCount = persisted.rows[0].leave_count;
      assert.equal(bookingCount + leaveCount, 1);
      assert.equal(bookingCount, bookingResponse.status === 201 ? 1 : 0);
      assert.equal(leaveCount, leaveResponse.status === 201 ? 1 : 0);

      assertNoPoolLeaks();
    } finally {
      if (cleanupNeeded) {
        const cleanup = await pool.connect();
        try {
          await cleanup.query("BEGIN");

          const bookings = ids.customerId && ids.barberId
            ? await cleanup.query(
                `SELECT id, booking_code
                 FROM bookings
                 WHERE customer_id = $1 AND barber_id = $2`,
                [ids.customerId, ids.barberId]
              )
            : { rows: [] };
          if (bookings.rows.length > 0) {
            const notificationMessages = bookings.rows.map(
              ({ booking_code }) => `Booking ${booking_code} baru masuk.`
            );
            await cleanup.query(
              `DELETE FROM notifications
               WHERE title = 'Booking baru'
                 AND notification_type = 'booking'
                 AND message = ANY($1::text[])`,
              [notificationMessages]
            );
            const bookingIds = bookings.rows.map(({ id }) => id);
            await cleanup.query(
              "DELETE FROM booking_items WHERE booking_id = ANY($1::uuid[])",
              [bookingIds]
            );
            await cleanup.query(
              "DELETE FROM bookings WHERE id = ANY($1::uuid[])",
              [bookingIds]
            );
          }

          if (ids.barberId) {
            await cleanup.query(
              "DELETE FROM barber_time_off WHERE barber_id = $1",
              [ids.barberId]
            );
            await cleanup.query(
              "DELETE FROM schedules WHERE barber_id = $1",
              [ids.barberId]
            );
            await cleanup.query("DELETE FROM barbers WHERE id = $1", [
              ids.barberId,
            ]);
          }
          if (ids.serviceId) {
            await cleanup.query("DELETE FROM services WHERE id = $1", [
              ids.serviceId,
            ]);
          }
          if (ids.userIds.length > 0) {
            await cleanup.query(
              "DELETE FROM users WHERE id = ANY($1::uuid[])",
              [ids.userIds]
            );
          }

          await cleanup.query("COMMIT");
        } catch (error) {
          await cleanup.query("ROLLBACK").catch(() => {});
          throw error;
        } finally {
          cleanup.release();
        }
      }
      assertNoPoolLeaks();
    }
  }
);

after(async () => {
  try {
    if (server) {
      await new Promise((resolve, reject) => {
        server.close((error) => (error ? reject(error) : resolve()));
      });
    }
  } finally {
    try {
      await pool.end();
    } finally {
      if (previousJwtSecret === undefined) {
        delete process.env.JWT_SECRET;
      } else {
        process.env.JWT_SECRET = previousJwtSecret;
      }
    }
  }
});
