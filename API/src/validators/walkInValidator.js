const { z } = require("zod");

const createWalkInSchema = z
  .object({
    customer_name: z.string().trim().min(1).max(100),
    phone_number: z
      .string()
      .trim()
      .max(20)
      .regex(/^[+0-9()\-\s]*$/)
      .optional(),
    service_id: z.string().uuid(),
    barber_id: z.string().uuid().optional(),
  })
  .strict();

module.exports = { createWalkInSchema };
