const pool = require("../config/database");

const BUSINESS_TIME_ZONE = process.env.BUSINESS_TIME_ZONE || "Asia/Jakarta";
const WEEKDAY_NUMBERS = {
  Sun: 0,
  Mon: 1,
  Tue: 2,
  Wed: 3,
  Thu: 4,
  Fri: 5,
  Sat: 6,
};

const businessTimeFormatter = new Intl.DateTimeFormat("en-US", {
  timeZone: BUSINESS_TIME_ZONE,
  weekday: "short",
  year: "numeric",
  month: "2-digit",
  day: "2-digit",
  hour: "2-digit",
  minute: "2-digit",
  second: "2-digit",
  hourCycle: "h23",
});

const getBusinessDateTime = (date) => {
  const parts = Object.fromEntries(
    businessTimeFormatter
      .formatToParts(date)
      .map(({ type, value }) => [type, value])
  );

  return {
    dayOfWeek: WEEKDAY_NUMBERS[parts.weekday],
    date: `${parts.year}-${parts.month}-${parts.day}`,
    time: `${parts.hour}:${parts.minute}:${parts.second}`,
  };
};

const toMinuteOfDay = (time) => {
  const [hours, minutes] = time.split(":").map(Number);
  return hours * 60 + minutes;
};

const getCurrentStatus = (barber, localTime) => {
  if (!barber.user_is_active || !barber.barber_is_available) {
    return "unavailable";
  }
  if (barber.is_on_time_off) {
    return "unavailable";
  }
  if (Number(barber.serving_count) > 0) {
    return "serving";
  }

  const schedules = Array.isArray(barber.today_schedule)
    ? barber.today_schedule
    : [];
  if (schedules.length === 0) {
    return "off";
  }

  const currentMinute = toMinuteOfDay(localTime);
  const intervals = schedules.map((schedule) => ({
    start: toMinuteOfDay(schedule.start_time),
    end: toMinuteOfDay(schedule.end_time),
  }));
  if (currentMinute < intervals[0].start) {
    return "not_started";
  }

  for (let index = 0; index < intervals.length; index += 1) {
    const interval = intervals[index];
    if (currentMinute >= interval.start && currentMinute < interval.end) {
      return "available";
    }

    const nextInterval = intervals[index + 1];
    if (
      nextInterval &&
      currentMinute >= interval.end &&
      currentMinute < nextInterval.start
    ) {
      return "break";
    }
  }

  return "off";
};

const serializeBarberStatus = (barber, now, localDateTime) => {
  const status = getCurrentStatus(barber, localDateTime.time);
  const todaySchedule = Array.isArray(barber.today_schedule)
    ? barber.today_schedule.map((schedule) => ({
        start_time: schedule.start_time,
        end_time: schedule.end_time,
      }))
    : [];
  let estimatedServiceEndAt = null;

  if (status === "serving" && Number(barber.serving_count) === 1) {
    const startedAt = barber.serving_started_at
      ? new Date(barber.serving_started_at).getTime()
      : Number.NaN;
    const durationMinutes = Number(barber.serving_duration_minutes);
    const estimatedEnd = startedAt + durationMinutes * 60_000;

    if (
      Number.isFinite(startedAt) &&
      Number.isSafeInteger(durationMinutes) &&
      durationMinutes > 0 &&
      estimatedEnd > now.getTime()
    ) {
      estimatedServiceEndAt = new Date(estimatedEnd).toISOString();
    }
  }

  return {
    id: barber.id,
    full_name: barber.full_name,
    profile_photo_url: barber.profile_photo_url ?? null,
    status,
    today_schedule: todaySchedule,
    estimated_service_end_at: estimatedServiceEndAt,
    estimate_is_approximate: estimatedServiceEndAt !== null,
    as_of: now.toISOString(),
  };
};

const getBarberStatuses = async (now = new Date()) => {
  const localDateTime = getBusinessDateTime(now);
  const result = await pool.query(
    `WITH serving_queues AS (
       SELECT q.barber_id,
              COUNT(*)::integer AS serving_count,
              CASE WHEN COUNT(*) = 1 THEN MAX(q.started_at) END
                AS serving_started_at,
              CASE WHEN COUNT(*) = 1 THEN MAX(duration.duration_minutes) END
                AS serving_duration_minutes
       FROM queues q
       CROSS JOIN LATERAL (
         SELECT COALESCE(
                  SUM(bi.duration_minutes * bi.quantity),
                  0
                )::integer AS duration_minutes
         FROM booking_items bi
         WHERE bi.booking_id = q.booking_id
       ) duration
       WHERE q.queue_date = $1::date
         AND q.status = 'serving'
       GROUP BY q.barber_id
     )
     SELECT b.id,
            u.full_name,
            u.profile_photo_url,
            b.is_available AS barber_is_available,
            u.is_active AS user_is_active,
            EXISTS (
              SELECT 1
              FROM barber_time_off time_off
              WHERE time_off.barber_id = b.id
                AND time_off.leave_date = $1::date
            ) AS is_on_time_off,
            COALESCE((
              SELECT json_agg(
                json_build_object(
                  'start_time', s.start_time::text,
                  'end_time', s.end_time::text
                )
                ORDER BY s.start_time
              )
              FROM schedules s
              WHERE s.barber_id = b.id
                AND s.day_of_week = $2::smallint
                AND s.is_available = TRUE
            ), '[]'::json) AS today_schedule,
            COALESCE(serving_queues.serving_count, 0)::integer
              AS serving_count,
            serving_queues.serving_started_at,
            serving_queues.serving_duration_minutes
     FROM barbers b
     JOIN users u ON u.id = b.user_id
     LEFT JOIN serving_queues ON serving_queues.barber_id = b.id
     WHERE u.role = 'barber'
     ORDER BY u.full_name ASC, b.id ASC`,
    [localDateTime.date, localDateTime.dayOfWeek]
  );

  return result.rows.map((barber) =>
    serializeBarberStatus(barber, now, localDateTime)
  );
};

module.exports = { getBarberStatuses, serializeBarberStatus };
