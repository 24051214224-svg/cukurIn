const { z } = require("zod");
const { dateOnlySchema } = require("./dateOnlyValidator");

const barberIdSchema = z.string().uuid();
const serviceIdSchema = z.string().uuid();
const serviceIdsQuerySchema = z
  .string()
  .transform((value) => value.split(","))
  .pipe(z.array(serviceIdSchema).min(1).max(10))
  .refine((serviceIds) => new Set(serviceIds).size === serviceIds.length, {
    message: "ID layanan tidak boleh duplikat",
  });
const assignBarberServiceSchema = z
  .object({ service_id: serviceIdSchema })
  .strict();

const nameSchema = z.string().trim().min(3).max(100);
const emailSchema = z
  .string()
  .trim()
  .email()
  .max(150)
  .transform((value) => value.toLowerCase());
const phoneNumberSchema = z.string().trim().min(10).max(20);
const passwordSchema = z
  .string()
  .min(8)
  .refine((value) => Buffer.byteLength(value, "utf8") <= 72, {
    message: "Password tidak boleh lebih dari 72 byte",
  });
const bioSchema = z.string().trim().max(2000).nullable();
const profilePhotoUrlSchema = z.string().url().nullable();

const listBarbersQuerySchema = z
  .object({
    is_available: z
      .enum(["true", "false"])
      .transform((value) => value === "true")
      .optional(),
    date: dateOnlySchema.optional(),
    service_ids: serviceIdsQuerySchema.optional(),
  })
  .strict();

const createBarberSchema = z
  .object({
    full_name: nameSchema,
    email: emailSchema,
    phone_number: phoneNumberSchema,
    password: passwordSchema,
    profile_photo_url: profilePhotoUrlSchema.optional(),
    bio: bioSchema.optional(),
    experience_years: z.number().int().min(0).default(0),
    is_available: z.boolean().default(true),
  })
  .strict();

const updateBarberSchema = z
  .object({
    full_name: nameSchema.optional(),
    email: emailSchema.optional(),
    phone_number: phoneNumberSchema.optional(),
    password: passwordSchema.optional(),
    profile_photo_url: profilePhotoUrlSchema.optional(),
    bio: bioSchema.optional(),
    experience_years: z.number().int().min(0).optional(),
    is_available: z.boolean().optional(),
    is_active: z.boolean().optional(),
  })
  .strict()
  .refine((value) => Object.keys(value).length > 0, {
    message: "Setidaknya satu field harus diperbarui",
  });

module.exports = {
  barberIdSchema,
  assignBarberServiceSchema,
  listBarbersQuerySchema,
  createBarberSchema,
  updateBarberSchema,
};
