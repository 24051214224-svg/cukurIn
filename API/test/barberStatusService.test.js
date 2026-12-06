const assert = require("node:assert/strict");
const { test } = require("node:test");
const pool = require("../src/config/database");
const {
  getBarberStatuses,
  serializeBarberStatus,
} = require("../src/services/barberStatusService");

const now = new Date("2026-12-04T06:00:00.000Z");
const workingHours = [
  { start_time: "12:00:00", end_time: "14:00:00" },
  { start_time: "16:00:00", end_time: "20:00:00" },
];

const barberRow = (overrides = {}) => ({
  id: "barber-id",
  full_name: "Budi Barber",
  profile_photo_url: null,
  user_is_active: true,
  barber_is_available: true,
  is_on_time_off: false,
  today_schedule: workingHours,
  serving_count: 0,
  serving_started_at: null,
  serving_duration_minutes: null,
  ...overrides,
});

const serialize = (row, time = "13:00:00", currentTime = now) =>
  serializeBarberStatus(row, currentTime, { time });

test("inactive accounts and time-off take priority over a serving queue", () => {
  const serving = {
    serving_count: 1,
    serving_started_at: now.toISOString(),
    serving_duration_minutes: 30,
  };

  assert.equal(
    serialize(barberRow({ ...serving, user_is_active: false })).status,
    "unavailable"
  );
  assert.equal(
    serialize(barberRow({ ...serving, barber_is_available: false })).status,
    "unavailable"
  );
  assert.equal(
    serialize(barberRow({ ...serving, is_on_time_off: true })).status,
    "unavailable"
  );
});

test("serving remains the status past shift end without an estimated end", () => {
  const status = serialize(
    barberRow({
      serving_count: 1,
      serving_started_at: "2026-12-04T04:00:00.000Z",
      serving_duration_minutes: 30,
      updated_at: "2026-12-04T06:00:00.000Z",
    }),
    "21:00:00"
  );

  assert.equal(status.status, "serving");
  assert.equal(status.estimated_service_end_at, null);
  assert.equal(status.estimate_is_approximate, false);
});

test("does not use updated_at when started_at is missing", () => {
  const status = serialize(
    barberRow({
      serving_count: 1,
      serving_started_at: null,
      serving_duration_minutes: 30,
      updated_at: now.toISOString(),
    })
  );

  assert.equal(status.status, "serving");
  assert.equal(status.estimated_service_end_at, null);
});

test("estimates completion only from started_at and snapshot duration", () => {
  const startedAt = "2026-12-04T05:45:00.000Z";
  const status = serialize(
    barberRow({
      serving_count: 1,
      serving_started_at: startedAt,
      serving_duration_minutes: 30,
    })
  );

  assert.equal(status.status, "serving");
  assert.equal(
    status.estimated_service_end_at,
    "2026-12-04T06:15:00.000Z"
  );
  assert.equal(status.estimate_is_approximate, true);
});

test("uses weekly work intervals to determine non-serving states", () => {
  assert.equal(serialize(barberRow(), "11:00:00").status, "not_started");
  assert.equal(serialize(barberRow(), "15:00:00").status, "break");
  assert.equal(serialize(barberRow(), "13:00:00").status, "available");
  assert.equal(serialize(barberRow(), "21:00:00").status, "off");
  assert.equal(
    serialize(barberRow({ today_schedule: [] }), "13:00:00").status,
    "off"
  );
});

test("loads the current Jakarta weekday schedule for status calculation", async () => {
  const originalQuery = pool.query;
  let capturedQuery;
  pool.query = async (sql, params) => {
    capturedQuery = { sql, params };
    return { rows: [barberRow()] };
  };

  try {
    const statuses = await getBarberStatuses(
      new Date("2026-12-04T06:00:00.000Z")
    );

    assert.deepEqual(capturedQuery.params, ["2026-12-04", 5]);
    assert.match(capturedQuery.sql, /s\.day_of_week = \$2::smallint/);
    assert.equal(statuses[0].status, "available");
  } finally {
    pool.query = originalQuery;
  }
});

test("serializes only customer-safe barber status fields", () => {
  const status = serialize(
    barberRow({
      customer_name: "Do not expose",
      customer_phone: "081234567890",
      booking_id: "booking-id",
      queue_id: "queue-id",
      today_schedule: [
        {
          start_time: "12:00:00",
          end_time: "22:00:00",
          customer_name: "Do not expose",
        },
      ],
    })
  );

  assert.deepEqual(Object.keys(status), [
    "id",
    "full_name",
    "profile_photo_url",
    "status",
    "today_schedule",
    "estimated_service_end_at",
    "estimate_is_approximate",
    "as_of",
  ]);
  assert.deepEqual(status.today_schedule, [
    { start_time: "12:00:00", end_time: "22:00:00" },
  ]);
});
