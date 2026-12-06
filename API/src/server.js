
require("dotenv").config();

const app = require("./app");
const pool = require("./config/database");
const { processOverdueNoShows } = require("./services/noShowScheduler");

const PORT = process.env.PORT || 3000;
const NO_SHOW_CHECK_INTERVAL_MS = 60_000;

const runNoShowCheck = async () => {
  try {
    const processed = await processOverdueNoShows();
    if (processed > 0) {
      console.log(`No-show otomatis diproses: ${processed} reservasi.`);
    }
  } catch (error) {
    console.error("No-show scheduler error:", error.message);
  }
};

const startServer = async () => {
  try {
    await pool.query("SELECT 1");

    console.log("Database PostgreSQL berhasil terhubung.");

    app.listen(PORT, () => {
      console.log(`CukurIn API berjalan di http://localhost:${PORT}`);
      void runNoShowCheck();
      const noShowInterval = setInterval(
        () => void runNoShowCheck(),
        NO_SHOW_CHECK_INTERVAL_MS
      );
      noShowInterval.unref();
    });
  } catch (error) {
    console.error("Gagal menghubungkan database:", error.message);
    process.exit(1);
  }
};

startServer();
