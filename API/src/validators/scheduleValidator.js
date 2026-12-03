const { z } = require("zod");
const {
  isBusinessEndTime,
  isBusinessStartTime,
  timeToSeconds,
} = require("../utils/businessHours");

const barberIdSchema = z.string().uuid();
const scheduleIdSchema = z.string().uuid();

const timeSchema = z
  .string()
  .regex(/^([01]\d|2[0-3]):[0-5]\d(:[0-5]\d)?$/, {
    message: "Format waktu harus HH:mm atau HH:mm:ss",
  })
  .transform((value) => (value.length === 5 ? `${value}:00` : value));

const dayOfWeekSchema = z.number().int().min(0).max(6);

const isValidTimeRange = (startTime, endTime) => {
  return timeToSeconds(endTime) > timeToSeconds(startTime);
};

const createScheduleSchema = z
  .object({
    day_of_week: dayOfWeekSchema,
    start_time: timeSchema,
    end_time: timeSchema,
    is_available: z.boolean().default(true),
  })
  .strict()
  .refine(
    (schedule) => isValidTimeRange(schedule.start_time, schedule.end_time),
    {
      message: "Jam selesai harus setelah jam mulai pada hari yang sama",
      path: ["end_time"],
    }
  )
  .superRefine((schedule, context) => {
    if (!isBusinessStartTime(schedule.start_time)) {
      context.addIssue({
        code: "custom",
        message: "Jadwal harus dimulai antara pukul 12.00 dan sebelum 22.00 WIB",
        path: ["start_time"],
      });
    }

    if (!isBusinessEndTime(schedule.end_time)) {
      context.addIssue({
        code: "custom",
        message: "Jadwal harus selesai setelah pukul 12.00 dan paling lambat 22.00 WIB",
        path: ["end_time"],
      });
    }
  });

const updateScheduleSchema = z
  .object({
    day_of_week: dayOfWeekSchema.optional(),
    start_time: timeSchema.optional(),
    end_time: timeSchema.optional(),
    is_available: z.boolean().optional(),
  })
  .strict()
  .refine((schedule) => Object.keys(schedule).length > 0, {
    message: "Setidaknya satu field harus diperbarui",
  })
  .superRefine((schedule, context) => {
    if (
      schedule.start_time &&
      schedule.end_time &&
      !isValidTimeRange(schedule.start_time, schedule.end_time)
    ) {
      context.addIssue({
        code: "custom",
        message: "Jam selesai harus setelah jam mulai pada hari yang sama",
        path: ["end_time"],
      });
    }

    if (
      schedule.start_time &&
      !isBusinessStartTime(schedule.start_time)
    ) {
      context.addIssue({
        code: "custom",
        message: "Jam mulai harus berada dari pukul 12.00 hingga sebelum 22.00 WIB",
        path: ["start_time"],
      });
    }

    if (
      schedule.end_time &&
      !isBusinessEndTime(schedule.end_time)
    ) {
      context.addIssue({
        code: "custom",
        message: "Jam selesai harus setelah pukul 12.00 dan paling lambat 22.00 WIB",
        path: ["end_time"],
      });
    }
  });

module.exports = {
  barberIdSchema,
  scheduleIdSchema,
  createScheduleSchema,
  updateScheduleSchema,
  isValidTimeRange,
};
