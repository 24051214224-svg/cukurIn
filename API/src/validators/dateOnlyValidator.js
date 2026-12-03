const { z } = require("zod");

const isValidDateOnly = (value) => {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) {
    return false;
  }

  const parsed = new Date(`${value}T00:00:00.000Z`);
  return (
    Number.isFinite(parsed.getTime()) &&
    parsed.toISOString().slice(0, 10) === value
  );
};

const dateOnlySchema = z.string().refine(isValidDateOnly, {
  message: "Tanggal harus menggunakan format YYYY-MM-DD yang valid",
});

module.exports = { dateOnlySchema };
