const createPendingCashPayment = async (client, bookingId) => {
  const inserted = await client.query(
    `INSERT INTO payments (
       booking_id, amount, payment_method, payment_status
     )
     SELECT id, total_price, 'cash', 'pending'
     FROM bookings
     WHERE id = $1
     ON CONFLICT (booking_id) DO NOTHING
     RETURNING id, booking_id, amount, payment_method, payment_status`,
    [bookingId]
  );
  if (inserted.rows.length > 0) {
    return inserted.rows[0];
  }

  const existing = await client.query(
    `SELECT id, booking_id, amount, payment_method, payment_status
     FROM payments
     WHERE booking_id = $1
     FOR UPDATE`,
    [bookingId]
  );
  if (
    existing.rows.length === 0 ||
    existing.rows[0].payment_method !== "cash" ||
    existing.rows[0].payment_status !== "pending"
  ) {
    throw new Error("Booking sudah memiliki pembayaran yang tidak tertunda");
  }
  return existing.rows[0];
};

module.exports = { createPendingCashPayment };
