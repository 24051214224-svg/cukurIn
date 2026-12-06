const pool = require("../config/database");
const { bookingIdSchema } = require("../validators/bookingValidator");
const { awardCompletedBookingPoints } = require("../services/loyaltyService");

class RequestError extends Error {
  constructor(statusCode, message) {
    super(message);
    this.statusCode = statusCode;
  }
}

const withTransaction = async (operation, label) => {
  const client = await pool.connect();
  try {
    await client.query("BEGIN");
    const result = await operation(client);
    await client.query("COMMIT");
    return result;
  } catch (error) {
    try {
      await client.query("ROLLBACK");
    } catch (rollbackError) {
      console.error(`${label} rollback error:`, rollbackError.message);
    }
    throw error;
  } finally {
    client.release();
  }
};

const confirmCashPayment = async (req, res) => {
  const validation = bookingIdSchema.safeParse(req.params.id);
  if (!validation.success) {
    return res.status(400).json({
      success: false,
      message: "ID reservasi tidak valid",
      errors: validation.error.issues,
    });
  }

  try {
    const result = await withTransaction(async (client) => {
      const reference = await client.query(
        "SELECT barber_id FROM bookings WHERE id = $1",
        [validation.data]
      );
      if (reference.rows.length === 0) {
        throw new RequestError(404, "Reservasi tidak ditemukan");
      }

      await client.query(
        "SELECT id FROM barbers WHERE id = $1 FOR UPDATE",
        [reference.rows[0].barber_id]
      );
      const booking = await client.query(
        `SELECT id, status
         FROM bookings
         WHERE id = $1
         FOR UPDATE`,
        [validation.data]
      );
      if (booking.rows.length === 0) {
        throw new RequestError(404, "Reservasi tidak ditemukan");
      }
      if (booking.rows[0].status !== "awaiting_payment") {
        throw new RequestError(
          409,
          "Reservasi belum menunggu pembayaran tunai"
        );
      }

      const payment = await client.query(
        `UPDATE payments
         SET payment_status = 'paid',
             paid_at = COALESCE(paid_at, CURRENT_TIMESTAMP),
             updated_at = CURRENT_TIMESTAMP
         WHERE booking_id = $1
           AND payment_method = 'cash'
           AND payment_status = 'pending'
         RETURNING id, booking_id, amount, payment_method, payment_status,
                   paid_at`,
        [validation.data]
      );
      if (payment.rows.length === 0) {
        throw new RequestError(
          409,
          "Pembayaran tunai tidak ditemukan atau sudah diproses"
        );
      }

      const completedBooking = await client.query(
        `UPDATE bookings
         SET status = 'completed', updated_at = CURRENT_TIMESTAMP
         WHERE id = $1 AND status = 'awaiting_payment'
         RETURNING id, status, updated_at`,
        [validation.data]
      );
      if (completedBooking.rows.length === 0) {
        throw new RequestError(409, "Status reservasi sudah berubah");
      }

      await awardCompletedBookingPoints(client, validation.data);
      return {
        booking: completedBooking.rows[0],
        payment: payment.rows[0],
      };
    }, "Confirm cash payment");

    return res.status(200).json({
      success: true,
      message: "Pembayaran tunai berhasil dikonfirmasi",
      data: result,
    });
  } catch (error) {
    if (error instanceof RequestError) {
      return res.status(error.statusCode).json({
        success: false,
        message: error.message,
      });
    }
    console.error("Confirm cash payment error:", error.message);
    return res.status(500).json({
      success: false,
      message: "Gagal mengonfirmasi pembayaran tunai",
    });
  }
};

module.exports = { confirmCashPayment };
