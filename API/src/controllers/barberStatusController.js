const { getBarberStatuses } = require("../services/barberStatusService");

const listBarberStatuses = async (_req, res) => {
  try {
    const data = await getBarberStatuses();
    return res.status(200).json({
      success: true,
      message: "Status barber berhasil diambil",
      data,
    });
  } catch (error) {
    console.error("Get barber statuses error:", error.message);
    return res.status(500).json({
      success: false,
      message: "Gagal mengambil status barber",
    });
  }
};

module.exports = { listBarberStatuses };
