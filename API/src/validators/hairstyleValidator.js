const { z } = require("zod");

const hairstyleIdSchema = z.string().uuid();

const hairstyleRecommendationQuerySchema = z
  .object({
    face_shape: z.enum([
      "oval",
      "round",
      "square",
      "heart",
      "oblong",
      "diamond",
    ]),
    hair_type: z.enum(["straight", "wavy", "curly", "coily"]),
  })
  .strict();

const hairstyleWriteSchema = z
  .object({
    hairstyle_name: z.string().trim().min(1).max(100),
    description: z.string().trim().nullable().optional(),
    image_url: z
      .string()
      .trim()
      .url({ protocol: /^https?$/i })
      .nullable()
      .optional(),
    face_shape: z.enum([
      "oval",
      "round",
      "square",
      "heart",
      "oblong",
      "diamond",
      "all",
    ]),
    hair_type: z.enum(["straight", "wavy", "curly", "coily", "all"]),
  })
  .strict();

const updateHairstyleSchema = hairstyleWriteSchema.extend({
  is_active: z.boolean().optional(),
});

module.exports = {
  hairstyleIdSchema,
  hairstyleRecommendationQuerySchema,
  hairstyleWriteSchema,
  updateHairstyleSchema,
};
