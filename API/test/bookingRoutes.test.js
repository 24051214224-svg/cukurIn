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
let queryHandler;
let queryCalls;
let transactionHandler;
let transactionCalls;
let connectCalls;
let releasedClientErrors;
const originalQuery = pool.query;
const originalConnect = pool.connect;

const customerId = "00fb6c12-a13b-4a63-a7f3-cfe1b4cde18d";
const barberId = "9271c3fb-e0f3-4f82-b830-488594b4eaf3";
const barberUserId = "77bb602e-22db-41a0-a8e3-1d105010e1d3";
const adminUserId = "a7bb602e-22db-41a0-a8e3-1d105010e1d3";
const serviceId = "69877e2c-2a7b-4bd0-8d15-c4b74b4bb8e8";
const bookingId = "4795c0ca-5c0e-4491-975a-b8f6cd6eb99f";
const secondBookingId = "5795c0ca-5c0e-4491-975a-b8f6cd6eb99f";

const createToken = (role, id = customerId) => {
  rememberAuthTestUser(id, role);
  return jwt.sign({ id, role }, testJwtSecret);
};

const futureStartAtAtBusinessTime = (hour, minute = 0) => {
  const date = new Date();
  date.setUTCDate(date.getUTCDate() + 2);
  return new Date(
    Date.UTC(
      date.getUTCFullYear(),
      date.getUTCMonth(),
      date.getUTCDate(),
      hour - 7,
      minute
    )
  ).toISOString();
};

const futureStartAt = () => futureStartAtAtBusinessTime(12);

const createBookingRequest = (body) =>
  fetch(`${baseUrl}/api/bookings`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${createToken("customer")}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(body),
  });

const assertRejectedBookingWithoutInsert = async (body, options) => {
  configureCreateTransaction(options);
  const response = await createBookingRequest(body);
  const responseBody = await response.json();

  assert.equal(response.status, 409);
  assert.equal(responseBody.success, false);
  assert.equal(
    transactionCalls.some((call) => call.sql.includes("INSERT INTO bookings")),
    false
  );
  assert.equal(transactionCalls.at(-1).sql, "ROLLBACK");
};

const createRequestBody = (overrides = {}) => ({
  barber_id: barberId,
  start_at: futureStartAt(),
  items: [{ service_id: serviceId, quantity: 1 }],
  ...overrides,
});

const useMockTransaction = (handler) => {
  transactionHandler = handler;
  transactionCalls = [];
  pool.connect = async () => {
    connectCalls += 1;
    return {
      query: async (sql, params = []) => {
        transactionCalls.push({ sql, params });
        return transactionHandler(sql, params);
      },
      release: (error) => {
        releasedClientErrors.push(error);
      },
    };
  };
};

const configureCreateTransaction = ({
  customerExists = true,
  barber = {
    id: barberId,
    user_id: barberUserId,
    is_available: true,
    user_is_active: true,
  },
  services = [
    {
      id: serviceId,
      service_name: "Haircut",
      price: "25000.00",
      duration_minutes: 30,
    },
  ],
  barberServices,
  schedules = [{ id: "available-schedule" }],
  conflicts = [],
  timeOff = false,
  voucher = null,
  bookingTotalPrice = "25000.00",
  rollbackError,
} = {}) => {
  const insertedItems = [];
  let insertedBookingId;

  useMockTransaction(async (sql, params) => {
    if (sql === "ROLLBACK" && rollbackError) {
      throw rollbackError;
    }
    if (sql === "BEGIN" || sql === "COMMIT" || sql === "ROLLBACK") {
      return { rows: [] };
    }
    if (sql.includes("role = 'customer'")) {
      return { rows: customerExists ? [{ id: customerId }] : [] };
    }
    if (sql.includes("role = 'admin'")) {
      return { rows: [{ id: adminUserId }] };
    }
    if (sql.includes("FOR UPDATE OF b, u")) {
      return { rows: barber ? [barber] : [] };
    }
    if (sql.includes("FROM barber_services")) {
      return {
        rows: (barberServices ?? services).map((service) => ({
          service_id: service.service_id ?? service.id,
        })),
      };
    }
    if (sql.includes("FROM services")) {
      return { rows: services };
    }
    if (sql.includes("FROM barber_time_off")) {
      return { rows: timeOff ? [{ id: "time-off-id" }] : [] };
    }
    if (sql.includes("FROM vouchers")) {
      return { rows: voucher ? [voucher] : [] };
    }
    if (sql.includes("SET used_count = used_count + 1")) {
      return { rows: [{ used_count: 1 }] };
    }
    if (sql.includes("FROM schedules")) {
      return { rows: schedules };
    }
    if (sql.includes("FROM bookings") && sql.includes("status IN")) {
      return {
        rows: typeof conflicts === "function" ? conflicts(params) : conflicts,
      };
    }
    if (sql.includes("INSERT INTO bookings")) {
      insertedBookingId = bookingId;
      return { rows: [{ id: insertedBookingId }] };
    }
    if (sql.includes("INSERT INTO booking_items")) {
      insertedItems.push(params);
      return { rows: [] };
    }
    if (sql.includes("INSERT INTO notifications")) {
      return { rows: [] };
    }
    if (sql.includes("booking_code")) {
      return {
        rows: [
          {
            id: insertedBookingId,
            booking_code: "CK-TEST",
            customer_id: customerId,
            customer_name: "Test Customer",
            barber_id: barberId,
            barber_name: "Test Barber",
            start_at: params[0],
            end_at: params[0],
            status: "pending",
            total_price: bookingTotalPrice,
            voucher_id: voucher?.id ?? null,
            voucher_code: voucher?.code ?? null,
            discount_amount: "0.00",
            notes: null,
            created_at: "2026-11-18T00:00:00.000Z",
            updated_at: "2026-11-18T00:00:00.000Z",
          },
        ],
      };
    }
    if (sql.includes("FROM booking_items")) {
      return {
        rows: insertedItems.map((item, index) => ({
          id: `item-${index + 1}`,
          service_id: item[1],
          service_name: item[2],
          quantity: item[3],
          unit_price: item[4],
          duration_minutes: item[5],
          subtotal: "25000.00",
        })),
      };
    }
    return { rows: [] };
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
  queryCalls = [];
  queryHandler = async () => ({ rows: [] });
  transactionCalls = [];
  connectCalls = 0;
  releasedClientErrors = [];
  pool.query = (...args) => {
    const authUserResult = authTestUserResult(...args);
    if (authUserResult) {
      return authUserResult;
    }
    queryCalls.push(args);
    return queryHandler(...args);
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

test("customer creates a booking using database service price and duration", async () => {
  configureCreateTransaction();
  const requestBody = createRequestBody({
    items: [{ service_id: serviceId, quantity: 2 }],
    notes: "  appointment note  ",
  });

  const response = await fetch(`${baseUrl}/api/bookings`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${createToken("customer")}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(requestBody),
  });
  const body = await response.json();
  const insertBooking = transactionCalls.find((call) =>
    call.sql.includes("INSERT INTO bookings")
  );
  const barberLockIndex = transactionCalls.findIndex(
    (call) =>
      call.sql.includes("FROM barbers") &&
      call.sql.includes("FOR UPDATE OF b, u")
  );
  const timeOffCheckIndex = transactionCalls.findIndex((call) =>
    call.sql.includes("FROM barber_time_off")
  );
  const insertItem = transactionCalls.find((call) =>
    call.sql.includes("INSERT INTO booking_items")
  );
  const serviceLookup = transactionCalls.find((call) =>
    call.sql.includes("FROM services")
  );
  const expectedEnd = new Date(
    new Date(requestBody.start_at).getTime() + 60 * 60 * 1000
  ).toISOString();

  assert.equal(response.status, 201);
  assert.equal(body.success, true);
  assert.equal(body.data.status, "pending");
  assert.equal(transactionCalls[0].sql, "BEGIN");
  assert.ok(barberLockIndex > 0);
  assert.ok(timeOffCheckIndex > barberLockIndex);
  assert.equal(body.data.booking_code.startsWith("CK-"), true);
  assert.equal(insertBooking.params[5], "50000.00");
  assert.equal(insertBooking.params[4], expectedEnd);
  assert.equal(insertBooking.params[6], "appointment note");
  const bookingNotifications = transactionCalls.filter((call) =>
    call.sql.includes("INSERT INTO notifications")
  );
  assert.equal(bookingNotifications.length, 1);
  assert.deepEqual(bookingNotifications[0].params[0], [
    barberUserId,
    adminUserId,
  ]);
  assert.equal(bookingNotifications[0].params[3], "booking");
  assert.deepEqual(insertItem.params.slice(1), [
    serviceId,
    "Haircut",
    2,
    "25000.00",
    30,
  ]);
  assert.match(serviceLookup.sql, /is_active = TRUE/);
  assert.match(
    transactionCalls.find((call) =>
      call.sql.includes("FROM barber_services")
    ).sql,
    /FOR SHARE OF barber_service, s/
  );
  assert.equal(transactionCalls[0].sql, "BEGIN");
  assert.equal(transactionCalls.at(-1).sql, "COMMIT");
});

test("accepts a booking that ends exactly at 22:00 WIB", async () => {
  configureCreateTransaction();
  const requestBody = createRequestBody({
    start_at: futureStartAtAtBusinessTime(21, 30),
  });

  const response = await createBookingRequest(requestBody);
  const body = await response.json();
  const insertBooking = transactionCalls.find((call) =>
    call.sql.includes("INSERT INTO bookings")
  );

  assert.equal(response.status, 201);
  assert.equal(body.success, true);
  assert.equal(
    new Date(insertBooking.params[4]).toISOString(),
    new Date(
      new Date(requestBody.start_at).getTime() + 30 * 60 * 1000
    ).toISOString()
  );
  assert.equal(transactionCalls.at(-1).sql, "COMMIT");
});

test("rejects a booking when the barber is on leave for its Jakarta date", async () => {
  configureCreateTransaction({ timeOff: true });
  const requestBody = createRequestBody();

  const response = await createBookingRequest(requestBody);
  const body = await response.json();
  const leaveCheck = transactionCalls.find((call) =>
    call.sql.includes("FROM barber_time_off")
  );

  assert.equal(response.status, 409);
  assert.match(body.message, /sedang cuti/);
  assert.deepEqual(leaveCheck.params, [
    barberId,
    requestBody.start_at.slice(0, 10),
  ]);
  assert.equal(
    transactionCalls.some((call) => call.sql.includes("INSERT INTO bookings")),
    false
  );
  assert.equal(transactionCalls.at(-1).sql, "ROLLBACK");
});

test("rejects booking services not assigned to the selected barber", async () => {
  const secondServiceId = "79877e2c-2a7b-4bd0-8d15-c4b74b4bb8e8";
  await assertRejectedBookingWithoutInsert(
    createRequestBody({
      items: [
        { service_id: serviceId, quantity: 1 },
        { service_id: secondServiceId, quantity: 1 },
      ],
    }),
    {
      services: [
        {
          id: serviceId,
          service_name: "Haircut",
          price: "25000.00",
          duration_minutes: 30,
        },
        {
          id: secondServiceId,
          service_name: "Beard trim",
          price: "10000.00",
          duration_minutes: 15,
        },
      ],
      barberServices: [{ id: serviceId }],
    }
  );
});

test("equivalent booking instants with different offsets have the same result", async () => {
  const utcStartAt = futureStartAtAtBusinessTime(12);
  const jakartaStartAt = `${utcStartAt.slice(0, 10)}T12:00:00+07:00`;
  assert.equal(
    new Date(jakartaStartAt).toISOString(),
    new Date(utcStartAt).toISOString()
  );

  const results = [];
  const persistedStartTimes = [];
  for (const startAt of [jakartaStartAt, utcStartAt]) {
    configureCreateTransaction();
    const response = await createBookingRequest(
      createRequestBody({ start_at: startAt })
    );
    results.push(response.status);
    const insertBooking = transactionCalls.find((call) =>
      call.sql.includes("INSERT INTO bookings")
    );
    persistedStartTimes.push(insertBooking.params[3]);
  }

  assert.deepEqual(results, [201, 201]);
  assert.deepEqual(persistedStartTimes, [
    new Date(utcStartAt).toISOString(),
    new Date(utcStartAt).toISOString(),
  ]);
});

test("rejects bookings before opening, after closing, and across midnight", async () => {
  await assertRejectedBookingWithoutInsert(
    createRequestBody({
      start_at: futureStartAtAtBusinessTime(11, 59),
    })
  );

  await assertRejectedBookingWithoutInsert(
    createRequestBody({
      start_at: futureStartAtAtBusinessTime(21, 31),
    })
  );

  await assertRejectedBookingWithoutInsert(
    createRequestBody({
      start_at: futureStartAtAtBusinessTime(21, 45),
    }),
    {
      services: [
        {
          id: serviceId,
          service_name: "Long service",
          price: "25000.00",
          duration_minutes: 180,
        },
      ],
    }
  );
});

test("discards the transaction client when rollback fails", async () => {
  const rollbackError = new Error("simulated rollback failure");
  configureCreateTransaction({ rollbackError });
  const response = await createBookingRequest(
    createRequestBody({
      start_at: futureStartAtAtBusinessTime(11, 59),
    })
  );

  assert.equal(response.status, 409);
  assert.equal(transactionCalls.at(-1).sql, "ROLLBACK");
  assert.equal(
    transactionCalls.some((call) => call.sql.includes("INSERT INTO bookings")),
    false
  );
  assert.equal(releasedClientErrors.length, 1);
  assert.strictEqual(releasedClientErrors[0], rollbackError);
});

test("booking applies a normalized voucher and reserves its quota atomically", async () => {
  const voucher = {
    id: "936fd05a-c130-40e7-9e0a-71d8084c77c4",
    code: "SAVE10",
    discount_type: "percentage",
    discount_value: "10.00",
    minimum_transaction: "0.00",
    max_discount: "1000.00",
    usage_limit: 5,
    used_count: 2,
    start_at: new Date(Date.now() - 60_000),
    end_at: new Date(Date.now() + 60 * 60_000),
    is_active: true,
    evaluated_at: new Date(),
  };
  configureCreateTransaction({
    voucher,
    bookingTotalPrice: "24000.00",
  });

  const response = await fetch(`${baseUrl}/api/bookings`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${createToken("customer")}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(createRequestBody({ voucher_code: "  save10 " })),
  });
  const body = await response.json();

  assert.equal(response.status, 201);
  assert.equal(body.data.total_price, "24000.00");
  assert.equal(body.data.voucher_code, "SAVE10");
  const reserve = transactionCalls.find((call) =>
    call.sql.includes("FROM vouchers")
  );
  assert.equal(reserve.params[0], "SAVE10");
  const increment = transactionCalls.find((call) =>
    call.sql.includes("SET used_count = used_count + 1")
  );
  const bookingInsert = transactionCalls.find((call) =>
    call.sql.includes("INSERT INTO bookings")
  );
  assert.ok(increment);
  assert.equal(bookingInsert.params[5], "24000.00");
  assert.equal(
    bookingInsert.params[7],
    "936fd05a-c130-40e7-9e0a-71d8084c77c4"
  );
  assert.equal(transactionCalls.at(-1).sql, "COMMIT");
});

test("failed booking rolls back its voucher quota reservation", async () => {
  const voucher = {
    id: "936fd05a-c130-40e7-9e0a-71d8084c77c4",
    code: "SAVE10",
    discount_type: "fixed",
    discount_value: "5000.00",
    minimum_transaction: "0.00",
    max_discount: null,
    usage_limit: 5,
    used_count: 0,
    start_at: new Date(Date.now() - 60_000),
    end_at: new Date(Date.now() + 60 * 60_000),
    is_active: true,
    evaluated_at: new Date(),
  };
  configureCreateTransaction({ voucher, schedules: [] });

  const response = await fetch(`${baseUrl}/api/bookings`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${createToken("customer")}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(createRequestBody({ voucher_code: "SAVE10" })),
  });

  assert.equal(response.status, 409);
  assert.ok(transactionCalls.some((call) =>
    call.sql.includes("SET used_count = used_count + 1")
  ));
  assert.equal(
    transactionCalls.some((call) => call.sql.includes("INSERT INTO bookings")),
    false
  );
  assert.equal(transactionCalls.at(-1).sql, "ROLLBACK");
});

test("rejects malformed, duplicate, or past booking input before database access", async () => {
  const token = createToken("customer");
  const baseBody = createRequestBody();
  const invalidCases = [
    { ...baseBody, items: [] },
    {
      ...baseBody,
      items: [
        { service_id: serviceId },
        { service_id: serviceId, quantity: 2 },
      ],
    },
    { ...baseBody, start_at: "2026-11-19T10:00:30Z" },
    { ...baseBody, start_at: new Date(Date.now() - 60_000).toISOString() },
  ];

  for (const body of invalidCases) {
    const response = await fetch(`${baseUrl}/api/bookings`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${token}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(body),
    });
    assert.equal(response.status, 400);
  }
  assert.equal(connectCalls, 0);
});

test("requires a customer token to create bookings", async () => {
  const request = {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(createRequestBody()),
  };
  const unauthenticated = await fetch(`${baseUrl}/api/bookings`, request);
  assert.equal(unauthenticated.status, 401);

  const barber = await fetch(`${baseUrl}/api/bookings`, {
    ...request,
    headers: {
      ...request.headers,
      Authorization: `Bearer ${createToken("barber", barberUserId)}`,
    },
  });
  assert.equal(barber.status, 403);
  assert.equal(connectCalls, 0);
});

test("rejects missing barber, inactive customer, unavailable service, and missing schedule", async () => {
  const cases = [
    {
      options: { barber: null },
      expectedStatus: 404,
    },
    {
      options: {
        barber: { id: barberId, is_available: false, user_is_active: true },
      },
      expectedStatus: 409,
    },
    {
      options: { customerExists: false },
      expectedStatus: 403,
    },
    {
      options: { services: [] },
      expectedStatus: 409,
    },
    {
      options: { schedules: [] },
      expectedStatus: 409,
    },
  ];

  for (const { options, expectedStatus } of cases) {
    configureCreateTransaction(options);
    const response = await fetch(`${baseUrl}/api/bookings`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${createToken("customer")}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(createRequestBody()),
    });
    assert.equal(response.status, expectedStatus);
    assert.equal(transactionCalls.at(-1).sql, "ROLLBACK");
  }
});

test("rejects a booking whose interval overlaps an existing booking", async () => {
  configureCreateTransaction({ conflicts: [{ id: "occupied-booking" }] });

  const response = await fetch(`${baseUrl}/api/bookings`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${createToken("customer")}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(createRequestBody()),
  });
  const body = await response.json();

  assert.equal(response.status, 409);
  assert.match(body.message, /sudah terisi/);
  assert.equal(
    transactionCalls.some((call) => call.sql.includes("INSERT INTO bookings")),
    false
  );
  assert.equal(transactionCalls.at(-1).sql, "ROLLBACK");
});

test("a serving barber does not block a different barber's free booking", async () => {
  const servingBarberId = barberId;
  const selectedBarberId = "22c75f7a-f437-4ec0-9c15-84909cf8e2d9";
  configureCreateTransaction({
    barber: {
      id: selectedBarberId,
      user_id: barberUserId,
      is_available: true,
      user_is_active: true,
    },
    conflicts: (params) =>
      params[0] === servingBarberId ? [{ id: "serving-booking" }] : [],
  });
  const requestBody = createRequestBody({ barber_id: selectedBarberId });

  const response = await createBookingRequest(requestBody);
  const overlapCheck = transactionCalls.find(
    (call) =>
      call.sql.includes("FROM bookings") && call.sql.includes("status IN")
  );

  assert.equal(response.status, 201);
  assert.match(overlapCheck.sql, /WHERE barber_id = \$1/);
  assert.equal(overlapCheck.params[0], selectedBarberId);
  assert.equal(
    transactionCalls.some((call) => call.sql.includes("FROM queues")),
    false
  );
  assert.equal(transactionCalls.at(-1).sql, "COMMIT");
});

test("a non-overlapping future slot remains bookable for a serving barber", async () => {
  const servingStartedAt = Date.now() - 10 * 60 * 1000;
  const servingEndsAt = Date.now() + 20 * 60 * 1000;
  configureCreateTransaction({
    conflicts: (params) => {
      const requestedStart = new Date(params[1]).getTime();
      const requestedEnd = new Date(params[2]).getTime();
      return params[0] === barberId &&
        requestedStart < servingEndsAt &&
        requestedEnd > servingStartedAt
        ? [{ id: "currently-serving-booking" }]
        : [];
    },
  });
  const requestBody = createRequestBody({
    start_at: futureStartAtAtBusinessTime(14),
  });

  const response = await createBookingRequest(requestBody);
  const overlapCheck = transactionCalls.find(
    (call) =>
      call.sql.includes("FROM bookings") && call.sql.includes("status IN")
  );
  const expectedEnd = new Date(
    new Date(requestBody.start_at).getTime() + 30 * 60 * 1000
  );

  assert.equal(response.status, 201);
  assert.equal(overlapCheck.params[0], barberId);
  assert.equal(
    new Date(overlapCheck.params[2]).toISOString(),
    expectedEnd.toISOString()
  );
  assert.equal(
    transactionCalls.some((call) => call.sql.includes("FROM queues")),
    false
  );
  assert.equal(transactionCalls.at(-1).sql, "COMMIT");
});

test("booking list is scoped to the current customer, assigned barber, or admin", async () => {
  queryHandler = async () => ({
    rows: [{ id: bookingId, status: "pending" }],
  });

  const customerResponse = await fetch(`${baseUrl}/api/bookings`, {
    headers: { Authorization: `Bearer ${createToken("customer")}` },
  });
  assert.equal(customerResponse.status, 200);
  assert.match(queryCalls[0][0], /b\.customer_id = \$1/);
  assert.deepEqual(queryCalls[0][1], [customerId]);

  queryCalls = [];
  const barberResponse = await fetch(`${baseUrl}/api/bookings`, {
    headers: {
      Authorization: `Bearer ${createToken("barber", barberUserId)}`,
    },
  });
  assert.equal(barberResponse.status, 200);
  assert.match(queryCalls[0][0], /SELECT id FROM barbers WHERE user_id = \$1/);
  assert.deepEqual(queryCalls[0][1], [barberUserId]);

  queryCalls = [];
  const adminResponse = await fetch(`${baseUrl}/api/bookings`, {
    headers: { Authorization: `Bearer ${createToken("admin")}` },
  });
  assert.equal(adminResponse.status, 200);
  assert.doesNotMatch(queryCalls[0][0], /WHERE b\.customer_id/);
  assert.deepEqual(queryCalls[0][1], []);
});

test("customer sees booking details with item snapshots and cannot see another booking", async () => {
  queryHandler = async (sql, params) => {
    if (sql.includes("booking_code")) {
      return { rows: [{ id: bookingId, customer_id: customerId }] };
    }
    if (sql.includes("FROM booking_items")) {
      return { rows: [{ service_name: "Haircut", subtotal: "25000.00" }] };
    }
    return { rows: [] };
  };

  const response = await fetch(`${baseUrl}/api/bookings/${bookingId}`, {
    headers: { Authorization: `Bearer ${createToken("customer")}` },
  });
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(body.data.items[0].service_name, "Haircut");
  assert.deepEqual(queryCalls[0][1], [bookingId, customerId]);

  queryHandler = async () => ({ rows: [] });
  const hiddenResponse = await fetch(`${baseUrl}/api/bookings/${bookingId}`, {
    headers: {
      Authorization: `Bearer ${createToken("customer", barberUserId)}`,
    },
  });
  assert.equal(hiddenResponse.status, 404);
});

test("customer cancellation is limited to pending or confirmed future bookings", async () => {
  const statusToReturn = { value: "confirmed" };
  const voucherId = "936fd05a-c130-40e7-9e0a-71d8084c77c4";
  useMockTransaction(async (sql) => {
    if (sql === "BEGIN" || sql === "COMMIT" || sql === "ROLLBACK") {
      return { rows: [] };
    }
    if (sql.includes("SELECT barber_id FROM bookings")) {
      return { rows: [{ barber_id: barberId }] };
    }
    if (sql.includes("FROM barbers") && sql.includes("FOR UPDATE")) {
      return { rows: [{ id: barberId, user_id: barberUserId }] };
    }
    if (sql.includes("customer_id = $2") && sql.includes("FOR UPDATE")) {
      return {
        rows: [{
          id: bookingId,
          status: statusToReturn.value,
          voucher_id: voucherId,
          booking_code: "CK-CANCEL",
        }],
      };
    }
    if (sql.includes("SET status = 'cancelled'")) {
      return { rows: [{ id: bookingId, status: "cancelled" }] };
    }
    if (sql.includes("SET used_count = used_count - 1")) {
      return { rows: [{ id: voucherId }] };
    }
    if (sql.includes("role = 'admin'")) {
      return { rows: [{ id: adminUserId }] };
    }
    if (sql.includes("INSERT INTO notifications")) {
      return { rows: [] };
    }
    return { rows: [] };
  });

  const response = await fetch(`${baseUrl}/api/bookings/${bookingId}/cancel`, {
    method: "PATCH",
    headers: { Authorization: `Bearer ${createToken("customer")}` },
  });
  assert.equal(response.status, 200);
  assert.equal(transactionCalls.at(-1).sql, "COMMIT");
  const cancellationNotification = transactionCalls.find((call) =>
    call.sql.includes("INSERT INTO notifications")
  );
  assert.deepEqual(cancellationNotification.params[0], [
    customerId,
    barberUserId,
    adminUserId,
  ]);
  assert.equal(
    transactionCalls.filter((call) =>
      call.sql.includes("SET used_count = used_count - 1")
    ).length,
    1
  );

  transactionCalls = [];
  statusToReturn.value = "in_progress";
  const rejected = await fetch(`${baseUrl}/api/bookings/${bookingId}/cancel`, {
    method: "PATCH",
    headers: { Authorization: `Bearer ${createToken("customer")}` },
  });
  assert.equal(rejected.status, 409);
  assert.equal(transactionCalls.at(-1).sql, "ROLLBACK");
  assert.equal(
    transactionCalls.some((call) =>
      call.sql.includes("SET used_count = used_count - 1")
    ),
    false
  );
});

test("barber status changes require ownership and a valid state transition", async () => {
  let assignedUserId = barberUserId;
  let currentStatus = "pending";
  useMockTransaction(async (sql, params) => {
    if (sql === "BEGIN" || sql === "COMMIT" || sql === "ROLLBACK") {
      return { rows: [] };
    }
    if (sql.includes("SELECT barber_id FROM bookings")) {
      return { rows: [{ barber_id: barberId }] };
    }
    if (sql.includes("FROM barbers") && sql.includes("FOR UPDATE")) {
      return { rows: [{ id: barberId, user_id: assignedUserId }] };
    }
    if (sql.includes("SELECT id, status, voucher_id")) {
      return { rows: [{
        id: bookingId,
        status: currentStatus,
        start_at: futureStartAt(),
        barber_id: barberId,
        customer_id: customerId,
        booking_code: "CK-CONFIRM",
      }] };
    }
    if (sql.includes("UPDATE bookings") && sql.includes("SET status = $2")) {
      currentStatus = params[1];
      return { rows: [{ id: bookingId, status: "confirmed" }] };
    }
    if (sql.includes("SELECT id FROM queues WHERE booking_id = $1")) {
      return { rows: [] };
    }
    if (sql.includes("FROM bookings b") && sql.includes("FOR UPDATE")) {
      return {
        rows: [{
          id: bookingId,
          barber_id: barberId,
          customer_id: customerId,
          start_at: futureStartAt(),
          status: "confirmed",
        }],
      };
    }
    if (sql.includes("SELECT id FROM barbers WHERE id = $1 FOR UPDATE")) {
      return { rows: [{ id: barberId }] };
    }
    if (sql.includes("COALESCE(MAX(queue_number)")) {
      return { rows: [{ next_number: 1 }] };
    }
    if (sql.includes("INSERT INTO queues")) {
      return { rows: [{ id: "5e0e58e8-a7e4-41af-b77e-fc5fe10eb5fe" }] };
    }
    if (sql.includes("INSERT INTO notifications")) {
      return { rows: [] };
    }
    if (sql.includes("FROM queues q") && sql.includes("duration_minutes")) {
      return { rows: [] };
    }
    if (sql.includes("FROM queues q") && sql.includes("WHERE q.id = $1")) {
      return {
        rows: [{
          id: "5e0e58e8-a7e4-41af-b77e-fc5fe10eb5fe",
          booking_id: bookingId,
          barber_id: barberId,
          queue_date: "2026-11-21",
          queue_number: 1,
          status: "waiting",
          customer_id: customerId,
        }],
      };
    }
    if (sql.includes("FROM booking_items") && sql.includes("WHERE booking_id = $1")) {
      return { rows: [] };
    }
    return { rows: [] };
  });

  const path = `${baseUrl}/api/bookings/${bookingId}/status`;
  const invalidStatus = await fetch(path, {
    method: "PATCH",
    headers: {
      Authorization: `Bearer ${createToken("admin")}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ status: "unrecognized" }),
  });
  assert.equal(invalidStatus.status, 400);
  assert.equal(connectCalls, 0);

  const confirmed = await fetch(path, {
    method: "PATCH",
    headers: {
      Authorization: `Bearer ${createToken("barber", barberUserId)}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ status: "confirmed" }),
  });
  assert.equal(confirmed.status, 200);
  const confirmedBody = await confirmed.json();
  assert.equal(confirmedBody.data.status, "confirmed");
  assert.equal(transactionCalls.at(-1).sql, "COMMIT");
  const confirmationNotifications = transactionCalls.filter((call) =>
    call.sql.includes("INSERT INTO notifications")
  );
  assert.equal(confirmationNotifications.length, 1);
  assert.deepEqual(confirmationNotifications[0].params[0], [customerId]);

  transactionCalls = [];
  const duplicateConfirmation = await fetch(path, {
    method: "PATCH",
    headers: {
      Authorization: `Bearer ${createToken("barber", barberUserId)}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ status: "confirmed" }),
  });
  assert.equal(duplicateConfirmation.status, 409);
  assert.equal(
    transactionCalls.some((call) => call.sql.includes("INSERT INTO notifications")),
    false
  );

  transactionCalls = [];
  assignedUserId = "5a22d7d2-8b62-4b79-9d4c-6d3e8bd92e42";
  const notAssigned = await fetch(path, {
    method: "PATCH",
    headers: {
      Authorization: `Bearer ${createToken("barber", barberUserId)}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ status: "confirmed" }),
  });
  assert.equal(notAssigned.status, 404);
  assert.equal(transactionCalls.at(-1).sql, "ROLLBACK");

  transactionCalls = [];
  assignedUserId = barberUserId;
  currentStatus = "pending";
  const invalidTransition = await fetch(path, {
    method: "PATCH",
    headers: {
      Authorization: `Bearer ${createToken("admin")}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ status: "completed" }),
  });
  assert.equal(invalidTransition.status, 409);
  assert.equal(transactionCalls.at(-1).sql, "ROLLBACK");
});

test("booking in_progress rejects a second queue serving for the same barber", async () => {
  let reservation = null;
  let firstBookingStatus = "confirmed";
  let secondBookingStatus = "confirmed";
  let notificationInserts = 0;

  useMockTransaction(async (sql, params) => {
    if (sql === "BEGIN" || sql === "COMMIT" || sql === "ROLLBACK") return { rows: [] };
    if (sql.includes("SELECT barber_id FROM bookings")) {
      return { rows: [{ barber_id: barberId }] };
    }
    if (sql.includes("FROM barbers") && sql.includes("FOR UPDATE")) {
      return { rows: [{ id: barberId, user_id: barberUserId }] };
    }
    if (sql.includes("SELECT id, status, voucher_id")) {
      const targetId = params[0];
      return { rows: [{
        id: targetId,
        status: targetId === secondBookingId ? secondBookingStatus : firstBookingStatus,
        start_at: futureStartAt(),
        barber_id: barberId,
        customer_id: customerId,
        booking_code: targetId === secondBookingId ? "CK-SECOND" : "CK-FIRST",
      }] };
    }
    if (sql.includes("SELECT id, barber_id, queue_date, status") &&
        sql.includes("FROM queues")) {
      return { rows: [{
        id: params[0] === secondBookingId ? "second-queue" : "first-queue",
        barber_id: barberId,
        queue_date: "2026-11-20",
        status: "waiting",
      }] };
    }
    if (sql.includes("AND status = 'serving'")) {
      if (reservation) return { rows: [{ id: reservation, queue_number: 1 }] };
      reservation = "reserved-during-request";
      return { rows: [] };
    }
    if (sql.includes("UPDATE bookings") && sql.includes("SET status = $2")) {
      if (params[0] === secondBookingId) secondBookingStatus = params[1];
      else firstBookingStatus = params[1];
      reservation = params[0];
      return { rows: [{ id: params[0], status: params[1] }] };
    }
    if (sql.includes("UPDATE queues") && sql.includes("SET status = 'serving'")) {
      return { rows: [{ id: "first-queue", queue_number: 1 }] };
    }
    if (sql.includes("INSERT INTO notifications")) {
      notificationInserts += 1;
      return { rows: [] };
    }
    if (sql.includes("FROM queues q") && sql.includes("duration_minutes")) return { rows: [] };
    if (sql.includes("FROM booking_items")) return { rows: [] };
    if (sql.includes("SELECT queue_date, barber_id")) {
      return { rows: [{ barber_id: barberId, queue_date: "2026-11-20" }] };
    }
    return { rows: [] };
  });

  const path = `${baseUrl}/api/bookings`;
  const first = await fetch(`${path}/${bookingId}/status`, {
    method: "PATCH",
    headers: {
      Authorization: `Bearer ${createToken("barber", barberUserId)}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ status: "in_progress" }),
  });
  assert.equal(first.status, 200);

  const second = await fetch(`${path}/${secondBookingId}/status`, {
    method: "PATCH",
    headers: {
      Authorization: `Bearer ${createToken("barber", barberUserId)}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ status: "in_progress" }),
  });
  assert.equal(second.status, 409);
  assert.equal(secondBookingStatus, "confirmed");
  assert.equal(notificationInserts, 1);
  assert.equal(transactionCalls.at(-1).sql, "ROLLBACK");
});

test("admin cancellation emits one notification batch and rejects a repeated transition", async () => {
  let currentStatus = "pending";
  useMockTransaction(async (sql, params) => {
    if (sql === "BEGIN" || sql === "COMMIT" || sql === "ROLLBACK") {
      return { rows: [] };
    }
    if (sql.includes("SELECT barber_id FROM bookings")) {
      return { rows: [{ barber_id: barberId }] };
    }
    if (sql.includes("FROM barbers") && sql.includes("FOR UPDATE")) {
      return { rows: [{ id: barberId, user_id: barberUserId }] };
    }
    if (sql.includes("SELECT id, status, voucher_id")) {
      return {
        rows: [{
          id: bookingId,
          status: currentStatus,
          start_at: futureStartAt(),
          barber_id: barberId,
          customer_id: customerId,
          booking_code: "CK-UPDATE-CANCEL",
        }],
      };
    }
    if (sql.includes("UPDATE bookings") && sql.includes("SET status = $2")) {
      currentStatus = params[1];
      return { rows: [{ id: bookingId, status: currentStatus }] };
    }
    if (sql.includes("role = 'admin'")) {
      return { rows: [{ id: adminUserId }] };
    }
    if (sql.includes("INSERT INTO notifications")) {
      return { rows: [] };
    }
    return { rows: [] };
  });

  const path = `${baseUrl}/api/bookings/${bookingId}/status`;
  const response = await fetch(path, {
    method: "PATCH",
    headers: adminHeaders(),
    body: JSON.stringify({ status: "cancelled" }),
  });
  assert.equal(response.status, 200);
  const notifications = transactionCalls.filter((call) =>
    call.sql.includes("INSERT INTO notifications")
  );
  assert.equal(notifications.length, 1);
  assert.deepEqual(notifications[0].params[0], [
    customerId,
    barberUserId,
    adminUserId,
  ]);
  assert.equal(transactionCalls.at(-1).sql, "COMMIT");

  transactionCalls = [];
  const duplicate = await fetch(path, {
    method: "PATCH",
    headers: adminHeaders(),
    body: JSON.stringify({ status: "cancelled" }),
  });
  assert.equal(duplicate.status, 409);
  assert.equal(
    transactionCalls.some((call) => call.sql.includes("INSERT INTO notifications")),
    false
  );
  assert.equal(transactionCalls.at(-1).sql, "ROLLBACK");
});

test("notification insert failure rolls booking cancellation back", async () => {
  useMockTransaction(async (sql) => {
    if (sql === "BEGIN" || sql === "COMMIT" || sql === "ROLLBACK") {
      return { rows: [] };
    }
    if (sql.includes("SELECT barber_id FROM bookings")) {
      return { rows: [{ barber_id: barberId }] };
    }
    if (sql.includes("FROM barbers") && sql.includes("FOR UPDATE")) {
      return { rows: [{ id: barberId, user_id: barberUserId }] };
    }
    if (sql.includes("customer_id = $2") && sql.includes("FOR UPDATE")) {
      return {
        rows: [{
          id: bookingId,
          status: "pending",
          voucher_id: null,
          booking_code: "CK-ROLLBACK",
        }],
      };
    }
    if (sql.includes("UPDATE bookings") && sql.includes("SET status = 'cancelled'")) {
      return { rows: [{ id: bookingId, status: "cancelled" }] };
    }
    if (sql.includes("role = 'admin'")) {
      return { rows: [{ id: adminUserId }] };
    }
    if (sql.includes("INSERT INTO notifications")) {
      throw new Error("simulated notification insert failure");
    }
    return { rows: [] };
  });

  const response = await fetch(`${baseUrl}/api/bookings/${bookingId}/cancel`, {
    method: "PATCH",
    headers: { Authorization: `Bearer ${createToken("customer")}` },
  });

  assert.equal(response.status, 500);
  assert.equal(transactionCalls.at(-1).sql, "ROLLBACK");
  assert.equal(transactionCalls.some((call) => call.sql === "COMMIT"), false);
  assert.ok(transactionCalls.some((call) =>
    call.sql.includes("UPDATE bookings") && call.sql.includes("SET status = 'cancelled'")
  ));
});

test("completed booking awards points to its customer in the booking transaction", async () => {
  useMockTransaction(async (sql, params) => {
    if (sql === "BEGIN" || sql === "COMMIT" || sql === "ROLLBACK") {
      return { rows: [] };
    }
    if (sql.includes("SELECT barber_id FROM bookings")) {
      return { rows: [{ barber_id: barberId }] };
    }
    if (sql.includes("FROM barbers") && sql.includes("FOR UPDATE")) {
      return { rows: [{ id: barberId, user_id: barberUserId }] };
    }
    if (sql.includes("SELECT id, status, voucher_id")) {
      return {
        rows: [{
          id: bookingId,
          status: "in_progress",
          start_at: new Date(Date.now() - 60_000).toISOString(),
          barber_id: barberId,
          has_started: true,
        }],
      };
    }
    if (sql.includes("SET status = $2")) {
      return { rows: [{ id: bookingId, status: "completed" }] };
    }
    if (sql.includes("FROM bookings b") && sql.includes("total_price")) {
      return { rows: [{ customer_id: customerId, total_price: "25999.99" }] };
    }
    if (sql.includes("INSERT INTO loyalty_points")) {
      return { rows: [{ booking_id: params[1], points: params[2] }] };
    }
    if (sql.includes("SELECT queue_date, barber_id")) {
      return { rows: [] };
    }
    return { rows: [] };
  });

  const response = await fetch(`${baseUrl}/api/bookings/${bookingId}/status`, {
    method: "PATCH",
    headers: {
      ...adminHeaders(),
    },
    body: JSON.stringify({ status: "completed" }),
  });
  assert.equal(response.status, 200);
  const earn = transactionCalls.find((call) => call.sql.includes("INSERT INTO loyalty_points"));
  assert.deepEqual(earn.params, [customerId, bookingId, 2]);
  assert.equal(transactionCalls.at(-1).sql, "COMMIT");
});

test("admin can mark a booking no-show only after its start time", async () => {
  let bookingStart = futureStartAt();
  useMockTransaction(async (sql) => {
    if (sql === "BEGIN" || sql === "COMMIT" || sql === "ROLLBACK") {
      return { rows: [] };
    }
    if (sql.includes("SELECT barber_id FROM bookings")) {
      return { rows: [{ barber_id: barberId }] };
    }
    if (sql.includes("FROM barbers") && sql.includes("FOR UPDATE")) {
      return { rows: [{ id: barberId, user_id: barberUserId }] };
    }
    if (sql.includes("SELECT id, status, voucher_id")) {
      return {
        rows: [
          {
            id: bookingId,
            status: "confirmed",
            start_at: bookingStart,
            barber_id: barberId,
            voucher_id: "936fd05a-c130-40e7-9e0a-71d8084c77c4",
            has_started: new Date(bookingStart).getTime() <= Date.now(),
          },
        ],
      };
    }
    if (sql.includes("SET status = $2")) {
      return { rows: [{ id: bookingId, status: "no_show" }] };
    }
    return { rows: [] };
  });

  const path = `${baseUrl}/api/bookings/${bookingId}/status`;
  const request = () =>
    fetch(path, {
      method: "PATCH",
      headers: {
        ...adminHeaders(),
      },
      body: JSON.stringify({ status: "no_show" }),
    });

  const tooEarly = await request();
  assert.equal(tooEarly.status, 409);
  assert.equal(transactionCalls.at(-1).sql, "ROLLBACK");

  transactionCalls = [];
  bookingStart = new Date(Date.now() - 60_000).toISOString();
  const afterStart = await request();
  assert.equal(afterStart.status, 200);
  assert.equal(transactionCalls.at(-1).sql, "COMMIT");
  assert.equal(
    transactionCalls.some((call) =>
      call.sql.includes("SET used_count = used_count - 1")
    ),
    false
  );
});

test("admin can start and complete a walk-in booking without a customer account", async () => {
  let bookingStatus = "confirmed";
  let queueStatus = "waiting";
  let startedAt = null;
  let pendingPayments = 0;
  let notificationInserts = 0;

  useMockTransaction(async (sql, params) => {
    if (["BEGIN", "COMMIT", "ROLLBACK"].includes(sql)) return { rows: [] };
    if (sql.includes("SELECT barber_id FROM bookings")) {
      return { rows: [{ barber_id: barberId }] };
    }
    if (sql.includes("FROM barbers") && sql.includes("FOR UPDATE")) {
      return { rows: [{ id: barberId, user_id: barberUserId }] };
    }
    if (sql.includes("SELECT id, status, voucher_id, customer_id")) {
      return {
        rows: [{
          id: bookingId,
          status: bookingStatus,
          voucher_id: null,
          customer_id: null,
          booking_code: "WI-TEST",
          barber_id: barberId,
          source: "walk_in",
        }],
      };
    }
    if (
      sql.includes("SELECT id, barber_id, queue_date, status, checked_in_at")
    ) {
      return {
        rows: [{
          id: "walk-in-queue-id",
          barber_id: barberId,
          queue_date: "2026-12-04",
          status: queueStatus,
          checked_in_at: "2026-12-04T15:00:00.000Z",
        }],
      };
    }
    if (sql.includes("SELECT id, status") && sql.includes("FROM queues")) {
      return { rows: [{ id: "walk-in-queue-id", status: queueStatus }] };
    }
    if (sql.startsWith("SELECT") && sql.includes("AND status = 'serving'")) {
      return { rows: [] };
    }
    if (sql.includes("UPDATE bookings") && sql.includes("SET status = $2")) {
      bookingStatus = params[1];
      return { rows: [{ id: bookingId, status: bookingStatus }] };
    }
    if (sql.includes("UPDATE queues") && sql.includes("SET status = 'serving'")) {
      queueStatus = "serving";
      startedAt = new Date().toISOString();
      return { rows: [{ id: "walk-in-queue-id", queue_number: 1 }] };
    }
    if (sql.includes("UPDATE queues") && sql.includes("SET status = 'completed'")) {
      queueStatus = "completed";
      return { rows: [{ id: "walk-in-queue-id", queue_number: 1 }] };
    }
    if (sql.includes("INSERT INTO payments")) {
      pendingPayments += 1;
      return {
        rows: [{
          id: "walk-in-payment-id",
          booking_id: bookingId,
          amount: "35000.00",
          payment_method: "cash",
          payment_status: "pending",
        }],
      };
    }
    if (sql.includes("SELECT queue_date, barber_id")) {
      return { rows: [{ queue_date: "2026-12-04", barber_id: barberId }] };
    }
    if (sql.includes("SET estimated_start_at = NULL")) return { rows: [] };
    if (sql.includes("FROM queues q") && sql.includes("duration_minutes")) {
      return queueStatus === "serving"
        ? {
            rows: [{
              id: "walk-in-queue-id",
              status: queueStatus,
              queue_number: 1,
              started_at: startedAt,
              created_at: "2026-12-04T14:59:00.000Z",
              booking_start_at: startedAt,
              source: "walk_in",
              duration_minutes: 30,
            }],
          }
        : { rows: [] };
    }
    if (sql.includes("SET estimated_start_at = $2::timestamptz")) {
      return { rows: [] };
    }
    if (sql.includes("INSERT INTO notifications")) {
      notificationInserts += 1;
      return { rows: [] };
    }
    return { rows: [] };
  });

  const path = `${baseUrl}/api/bookings/${bookingId}/status`;
  const start = await fetch(path, {
    method: "PATCH",
    headers: adminHeaders(),
    body: JSON.stringify({ status: "in_progress" }),
  });
  assert.equal(start.status, 200);
  assert.equal(bookingStatus, "in_progress");
  assert.equal(queueStatus, "serving");

  const complete = await fetch(path, {
    method: "PATCH",
    headers: adminHeaders(),
    body: JSON.stringify({ status: "completed" }),
  });
  assert.equal(complete.status, 200);
  assert.equal(bookingStatus, "awaiting_payment");
  assert.equal(queueStatus, "completed");
  assert.equal(pendingPayments, 1);
  assert.equal(notificationInserts, 0);
});

test("concurrent requests for the same barber and time cannot double-book", async () => {
  let lockTail = Promise.resolve();
  const committedBookings = [];
  const transactionHistory = [];

  pool.connect = async () => {
    let releaseBarberLock;
    let pendingBooking = null;
    const queries = [];
    transactionHistory.push(queries);

    return {
      query: async (sql, params = []) => {
        queries.push({ sql, params });
        if (sql === "BEGIN" || sql === "ROLLBACK") {
          return { rows: [] };
        }
        if (sql === "COMMIT") {
          if (pendingBooking) {
            committedBookings.push(pendingBooking);
          }
          if (releaseBarberLock) {
            releaseBarberLock();
          }
          return { rows: [] };
        }
        if (sql.includes("role = 'customer'")) {
          return { rows: [{ id: customerId }] };
        }
        if (sql.includes("FOR UPDATE OF b, u")) {
          const previous = lockTail;
          lockTail = new Promise((resolve) => {
            releaseBarberLock = resolve;
          });
          await previous;
          return {
            rows: [
              {
                id: barberId,
                user_id: barberUserId,
                is_available: true,
                user_is_active: true,
              },
            ],
          };
        }
        if (sql.includes("FROM barber_services")) {
          return { rows: [{ service_id: serviceId }] };
        }
        if (sql.includes("FROM services")) {
          return {
            rows: [
              {
                id: serviceId,
                service_name: "Haircut",
                price: "25000.00",
                duration_minutes: 30,
              },
            ],
          };
        }
        if (sql.includes("FROM schedules")) {
          return { rows: [{ id: "available-schedule" }] };
        }
        if (sql.includes("FROM bookings") && sql.includes("status IN")) {
          const start = new Date(params[1]).getTime();
          const end = new Date(params[2]).getTime();
          return {
            rows: committedBookings.filter(
              (booking) =>
                new Date(booking.startAt).getTime() < end &&
                new Date(booking.endAt).getTime() > start
            ),
          };
        }
        if (sql.includes("INSERT INTO bookings")) {
          pendingBooking = {
            id: crypto.randomUUID(),
            startAt: params[3],
            endAt: params[4],
          };
          return { rows: [{ id: pendingBooking.id }] };
        }
        if (sql.includes("INSERT INTO booking_items")) {
          return { rows: [] };
        }
        if (sql.includes("booking_code")) {
          return { rows: [{ id: pendingBooking.id, booking_code: "CK-CONCURRENT" }] };
        }
        if (sql.includes("FROM booking_items")) {
          return { rows: [] };
        }
        return { rows: [] };
      },
      release: () => {},
    };
  };

  const request = () =>
    fetch(`${baseUrl}/api/bookings`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${createToken("customer")}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(createRequestBody()),
    });

  const responses = await Promise.all([request(), request()]);
  const statuses = responses.map((response) => response.status).sort();

  assert.deepEqual(statuses, [201, 409]);
  assert.equal(committedBookings.length, 1);
  assert.equal(
    transactionHistory.every((queries) =>
      queries.some((query) => query.sql.includes("FOR UPDATE OF b, u"))
    ),
    true
  );
});

test("Swagger documents booking operations, role restrictions, and payloads", () => {
  const paths = swaggerSpec.paths;
  assert.ok(paths["/api/bookings"].get);
  assert.ok(paths["/api/bookings"].post);
  assert.ok(paths["/api/bookings/{id}"].get);
  assert.ok(paths["/api/bookings/{id}/cancel"].patch);
  assert.ok(paths["/api/bookings/{id}/status"].patch);
  assert.ok(swaggerSpec.components.schemas.CreateBookingRequest);
  assert.ok(swaggerSpec.components.schemas.BookingStatusRequest);
  assert.deepEqual(paths["/api/bookings"].post.security, [{ bearerAuth: [] }]);
});
