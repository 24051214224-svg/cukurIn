const assert = require("node:assert/strict");
const { after, afterEach, before, beforeEach, test } = require("node:test");
const crypto = require("node:crypto");
const jwt = require("jsonwebtoken");

const testJwtSecret = crypto.randomBytes(32).toString("hex");
const previousJwtSecret = process.env.JWT_SECRET;
process.env.JWT_SECRET = testJwtSecret;

const app = require("../src/app");
const pool = require("../src/config/database");
const swaggerSpec = require("../src/docs/swagger");
const {
  authTestUserResult,
  rememberAuthTestUser,
} = require("./helpers/authTestUsers");

let server;
let baseUrl;
let transactionHandler;
let transactionCalls;
const originalQuery = pool.query;
const originalConnect = pool.connect;

const barberId = "9271c3fb-e0f3-4f82-b830-488594b4eaf3";
const leaveDate = "2026-12-03";
const userId = "00fb6c12-a13b-4a63-a7f3-cfe1b4cde18d";

const createToken = (role) => {
  rememberAuthTestUser(userId, role);
  return jwt.sign({ id: userId, role }, testJwtSecret);
};

const useMockTransaction = (handler) => {
  transactionHandler = handler;
  transactionCalls = [];
  pool.connect = async () => ({
    query: async (sql, params = []) => {
      transactionCalls.push({ sql, params });
      return transactionHandler(sql, params);
    },
    release: () => {},
  });
};

const adminHeaders = () => ({
  Authorization: `Bearer ${createToken("admin")}`,
  "Content-Type": "application/json",
});

before(async () => {
  server = app.listen(0, "127.0.0.1");
  await new Promise((resolve) => server.once("listening", resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}`;
});

beforeEach(() => {
  transactionCalls = [];
  pool.query = (...args) => {
    const authUserResult = authTestUserResult(...args);
    return authUserResult ?? Promise.resolve({ rows: [] });
  };
  pool.connect = originalConnect;
});

afterEach(() => {
  pool.query = originalQuery;
  pool.connect = originalConnect;
});

after(async () => {
  await new Promise((resolve, reject) => {
    server.close((error) => (error ? reject(error) : resolve()));
  });
  if (previousJwtSecret === undefined) {
    delete process.env.JWT_SECRET;
  } else {
    process.env.JWT_SECRET = previousJwtSecret;
  }
});

test("admin can set date-specific barber leave transactionally", async () => {
  const timeOff = {
    id: "time-off-id",
    barber_id: barberId,
    leave_date: leaveDate,
    created_at: "2026-12-02T08:00:00.000Z",
  };
  useMockTransaction(async (sql) => {
    if (sql.includes("FROM barbers") && sql.includes("FOR UPDATE")) {
      return { rows: [{ id: barberId }] };
    }
    if (sql.includes("FROM bookings")) {
      return { rows: [] };
    }
    if (sql.includes("INSERT INTO barber_time_off")) {
      return { rows: [timeOff] };
    }
    return { rows: [] };
  });

  const response = await fetch(`${baseUrl}/api/barbers/${barberId}/time-off`, {
    method: "POST",
    headers: adminHeaders(),
    body: JSON.stringify({ leave_date: leaveDate }),
  });
  const body = await response.json();
  const barberLockIndex = transactionCalls.findIndex(
    (call) =>
      call.sql.includes("FROM barbers") &&
      call.sql.includes("FOR UPDATE OF b, u")
  );
  const bookingCheckIndex = transactionCalls.findIndex((call) =>
    call.sql.includes("FROM bookings")
  );
  const insertIndex = transactionCalls.findIndex((call) =>
    call.sql.includes("INSERT INTO barber_time_off")
  );
  const conflictCheck = transactionCalls.find((call) =>
    call.sql.includes("FROM bookings")
  );

  assert.equal(response.status, 201);
  assert.deepEqual(body.data, timeOff);
  assert.equal(transactionCalls[0].sql, "BEGIN");
  assert.ok(barberLockIndex > 0);
  assert.ok(bookingCheckIndex > barberLockIndex);
  assert.ok(insertIndex > bookingCheckIndex);
  assert.deepEqual(conflictCheck.params, [barberId, leaveDate]);
  assert.match(conflictCheck.sql, /Asia\/Jakarta/);
  assert.match(conflictCheck.sql, /'pending', 'confirmed', 'in_progress'/);
  assert.equal(transactionCalls.at(-1).sql, "COMMIT");
});

test("refuses leave when an active booking overlaps the Jakarta business date", async () => {
  useMockTransaction(async (sql) => {
    if (sql.includes("FROM barbers") && sql.includes("FOR UPDATE")) {
      return { rows: [{ id: barberId }] };
    }
    if (sql.includes("FROM bookings")) {
      return { rows: [{ id: "existing-booking" }] };
    }
    return { rows: [] };
  });

  const response = await fetch(`${baseUrl}/api/barbers/${barberId}/time-off`, {
    method: "POST",
    headers: adminHeaders(),
    body: JSON.stringify({ leave_date: leaveDate }),
  });
  const body = await response.json();

  assert.equal(response.status, 409);
  assert.match(body.message, /memiliki reservasi aktif/);
  assert.equal(
    transactionCalls.some((call) =>
      call.sql.includes("INSERT INTO barber_time_off")
    ),
    false
  );
  assert.equal(transactionCalls.at(-1).sql, "ROLLBACK");
});

test("prevents duplicate leave dates and rolls back", async () => {
  useMockTransaction(async (sql) => {
    if (sql.includes("FROM barbers") && sql.includes("FOR UPDATE")) {
      return { rows: [{ id: barberId }] };
    }
    if (sql.includes("INSERT INTO barber_time_off")) {
      return { rows: [] };
    }
    return { rows: [] };
  });

  const response = await fetch(`${baseUrl}/api/barbers/${barberId}/time-off`, {
    method: "POST",
    headers: adminHeaders(),
    body: JSON.stringify({ leave_date: leaveDate }),
  });
  const body = await response.json();

  assert.equal(response.status, 409);
  assert.match(body.message, /sudah ditetapkan/);
  assert.equal(transactionCalls.at(-1).sql, "ROLLBACK");
});

test("rejects invalid dates and non-admin writes before opening a transaction", async () => {
  const invalidDate = await fetch(
    `${baseUrl}/api/barbers/${barberId}/time-off`,
    {
      method: "POST",
      headers: adminHeaders(),
      body: JSON.stringify({ leave_date: "2026-02-30" }),
    }
  );
  assert.equal(invalidDate.status, 400);

  const customerRequest = await fetch(
    `${baseUrl}/api/barbers/${barberId}/time-off`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${createToken("customer")}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ leave_date: leaveDate }),
    }
  );
  assert.equal(customerRequest.status, 403);
  assert.equal(transactionCalls.length, 0);
});

test("admin can cancel leave by date and gets 404 when it does not exist", async () => {
  useMockTransaction(async (sql) => {
    if (sql.includes("FROM barbers") && sql.includes("FOR UPDATE")) {
      return { rows: [{ id: barberId }] };
    }
    if (sql.includes("DELETE FROM barber_time_off")) {
      return { rows: [{ barber_id: barberId, leave_date: leaveDate }] };
    }
    return { rows: [] };
  });

  const response = await fetch(
    `${baseUrl}/api/barbers/${barberId}/time-off/${leaveDate}`,
    {
      method: "DELETE",
      headers: { Authorization: `Bearer ${createToken("admin")}` },
    }
  );
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.deepEqual(body.data, { barber_id: barberId, leave_date: leaveDate });
  assert.deepEqual(transactionCalls.at(-2).params, [barberId, leaveDate]);
  assert.equal(transactionCalls.at(-1).sql, "COMMIT");

  useMockTransaction(async (sql) => {
    if (sql.includes("FROM barbers") && sql.includes("FOR UPDATE")) {
      return { rows: [{ id: barberId }] };
    }
    return { rows: [] };
  });
  const missing = await fetch(
    `${baseUrl}/api/barbers/${barberId}/time-off/${leaveDate}`,
    {
      method: "DELETE",
      headers: { Authorization: `Bearer ${createToken("admin")}` },
    }
  );
  assert.equal(missing.status, 404);
  assert.equal(transactionCalls.at(-1).sql, "ROLLBACK");
});

test("documents date-filtered barber availability and admin leave routes", () => {
  assert.ok(swaggerSpec.paths["/api/barbers"].get.parameters.some(
    (parameter) => parameter.name === "date"
  ));
  assert.ok(swaggerSpec.paths["/api/barbers/{barberId}/time-off"].post);
  assert.ok(
    swaggerSpec.paths["/api/barbers/{barberId}/time-off/{leaveDate}"].delete
  );
});
