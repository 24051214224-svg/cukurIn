const pool = require("../config/database");
const { markQueueNoShowIfOverdue } = require("../controllers/queueController");

const processOverdueNoShows = async () => {
  const candidates = await pool.query(
    `SELECT q.id
     FROM queues q
     JOIN bookings b ON b.id = q.booking_id
     WHERE b.status = 'confirmed'
       AND b.start_at + INTERVAL '10 minutes' < statement_timestamp()
       AND q.status IN ('waiting', 'called')
       AND q.checked_in_at IS NULL
       AND q.started_at IS NULL
     ORDER BY b.start_at ASC, q.id ASC
     LIMIT 100`
  );

  let processed = 0;
  for (const candidate of candidates.rows) {
    if (await markQueueNoShowIfOverdue(candidate.id)) {
      processed++;
    }
  }
  return processed;
};

module.exports = { processOverdueNoShows };
