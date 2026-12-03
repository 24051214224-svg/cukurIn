const { z } = require("zod");
const { barberIdSchema } = require("./barberValidator");
const { dateOnlySchema } = require("./dateOnlyValidator");

const createBarberTimeOffSchema = z
  .object({
    leave_date: dateOnlySchema,
  })
  .strict();

module.exports = {
  barberIdSchema,
  dateOnlySchema,
  createBarberTimeOffSchema,
};
