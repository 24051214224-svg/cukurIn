require("dotenv").config();
const fs = require("node:fs");
const path = require("node:path");
const pool = require("../src/config/database");

const migrationName = "020_add_walk_in_booking_support.sql";
const requiredColumns = {
  customer_id: { nullable: "YES", type: "uuid" },
  source: {
    nullable: "NO",
    type: "character varying",
    length: 20,
    defaultValue: "online",
  },
  guest_customer_name: {
    nullable: "YES",
    type: "character varying",
    length: 100,
  },
  guest_phone_number: {
    nullable: "YES",
    type: "character varying",
    length: 20,
  },
};

const verifyWalkInSchema = async (client) => {
  const columns = await client.query(
    `SELECT column_name, data_type, is_nullable, character_maximum_length,
            column_default
     FROM information_schema.columns
     WHERE table_schema = 'public'
       AND table_name = 'bookings'
       AND column_name = ANY($1::text[])`,
    [Object.keys(requiredColumns)]
  );
  const columnsByName = new Map(
    columns.rows.map((column) => [column.column_name, column])
  );

  for (const [name, expected] of Object.entries(requiredColumns)) {
    const column = columnsByName.get(name);
    if (
      !column ||
      column.is_nullable !== expected.nullable ||
      column.data_type !== expected.type ||
      (expected.length && column.character_maximum_length !== expected.length) ||
      (expected.defaultValue &&
        (!column.column_default ||
          !column.column_default.includes(`'${expected.defaultValue}'`)))
    ) {
      throw new Error(`Unexpected or missing bookings.${name} definition`);
    }
  }

  const constraints = await client.query(
    `SELECT conname, pg_get_constraintdef(oid) AS definition
     FROM pg_constraint
     WHERE conrelid = 'public.bookings'::regclass
       AND conname = ANY($1::text[])`,
    [["chk_bookings_source_customer", "chk_bookings_source_value"]]
  );
  const constraintsByName = new Map(
    constraints.rows.map((constraint) => [
      constraint.conname,
      constraint.definition.toLowerCase(),
    ])
  );
  const customerConstraint = constraintsByName.get(
    "chk_bookings_source_customer"
  );
  const sourceConstraint = constraintsByName.get("chk_bookings_source_value");
  if (
    !customerConstraint ||
    !customerConstraint.includes("customer_id") ||
    !customerConstraint.includes("guest_customer_name") ||
    !sourceConstraint ||
    !sourceConstraint.includes("walk_in") ||
    !sourceConstraint.includes("online")
  ) {
    throw new Error("Walk-in booking constraints are missing or unexpected");
  }

  const index = await client.query(
    `SELECT indexdef
     FROM pg_indexes
     WHERE schemaname = 'public'
       AND tablename = 'bookings'
       AND indexname = 'idx_bookings_source'`
  );
  if (
    index.rows.length !== 1 ||
    !index.rows[0].indexdef.includes("(source, start_at)")
  ) {
    throw new Error("Walk-in booking index is missing or unexpected");
  }

  return {
    columns: columns.rows,
    constraints: constraints.rows,
    index: index.rows[0].indexdef,
  };
};

(async () => {
  let client;
  try {
    client = await pool.connect();
    await client.query("BEGIN");

    const target = await client.query(
      `SELECT current_database() AS database,
              host(inet_server_addr()) AS address,
              inet_server_port() AS port`
    );
    const connected = target.rows[0];
    if (
      process.env.DB_HOST !== "127.0.0.1" ||
      process.env.DB_NAME !== "cukurin_db" ||
      Number(process.env.DB_PORT) !== 5433 ||
      connected.database !== "cukurin_db" ||
      connected.address !== "127.0.0.1" ||
      Number(connected.port) !== 5433
    ) {
      throw new Error("Refusing to apply migration: database target is not the local cukurin_db on port 5433");
    }

    const migrationTable = await client.query(
      "SELECT to_regclass('public.schema_migrations') AS name"
    );
    if (!migrationTable.rows[0].name) {
      throw new Error("schema_migrations is missing; cannot verify migration state");
    }
    const recorded = await client.query(
      "SELECT migration_name FROM public.schema_migrations WHERE migration_name = $1",
      [migrationName]
    );

    if (recorded.rows.length > 0) {
      const schema = await verifyWalkInSchema(client);
      await client.query("COMMIT");
      console.log(
        JSON.stringify({
          database: connected.database,
          port: Number(connected.port),
          migrationName,
          alreadyApplied: true,
          appliedNow: false,
          schema,
        })
      );
      return;
    }

    const prerequisites = await client.query(
      `SELECT migration_name
       FROM public.schema_migrations
       WHERE migration_name = ANY($1::text[])`,
      [[
        "005_create_bookings.sql",
        "019_add_awaiting_payment_booking_status.sql",
      ]]
    );
    const prerequisiteNames = new Set(
      prerequisites.rows.map((row) => row.migration_name)
    );
    if (
      !prerequisiteNames.has("005_create_bookings.sql") ||
      !prerequisiteNames.has("019_add_awaiting_payment_booking_status.sql")
    ) {
      throw new Error("Required booking migrations 005 or 019 are not recorded");
    }

    const existingWalkInSchema = await client.query(
      `SELECT column_name
       FROM information_schema.columns
       WHERE table_schema = 'public'
         AND table_name = 'bookings'
         AND column_name = ANY($1::text[])`,
      [["source", "guest_customer_name", "guest_phone_number"]]
    );
    const existingConstraints = await client.query(
      `SELECT conname
       FROM pg_constraint
       WHERE conrelid = 'public.bookings'::regclass
         AND conname = ANY($1::text[])`,
      [["chk_bookings_source_customer", "chk_bookings_source_value"]]
    );
    const existingIndex = await client.query(
      `SELECT 1
       FROM pg_indexes
       WHERE schemaname = 'public'
         AND tablename = 'bookings'
         AND indexname = 'idx_bookings_source'`
    );
    if (
      existingWalkInSchema.rows.length > 0 ||
      existingConstraints.rows.length > 0 ||
      existingIndex.rows.length > 0
    ) {
      throw new Error(
        "Walk-in schema is partially present but migration 020 is unrecorded; refusing to rerun SQL"
      );
    }

    const customerColumn = await client.query(
      `SELECT is_nullable
       FROM information_schema.columns
       WHERE table_schema = 'public'
         AND table_name = 'bookings'
         AND column_name = 'customer_id'`
    );
    const bookingStatusConstraint = await client.query(
      `SELECT pg_get_constraintdef(oid) AS definition
       FROM pg_constraint
       WHERE conrelid = 'public.bookings'::regclass
         AND conname = 'bookings_status_check'`
    );
    if (
      customerColumn.rows.length !== 1 ||
      customerColumn.rows[0].is_nullable !== "NO" ||
      bookingStatusConstraint.rows.length !== 1 ||
      !bookingStatusConstraint.rows[0].definition.includes("awaiting_payment")
    ) {
      throw new Error("Current bookings schema does not match migration prerequisites");
    }

    const sql = fs.readFileSync(
      path.join(__dirname, "..", "database", "migrations", migrationName),
      "utf8"
    );
    await client.query(sql);
    const schema = await verifyWalkInSchema(client);
    await client.query(
      `INSERT INTO public.schema_migrations (migration_name)
       VALUES ($1)
       ON CONFLICT DO NOTHING`,
      [migrationName]
    );
    await client.query("COMMIT");
    console.log(
      JSON.stringify({
        database: connected.database,
        port: Number(connected.port),
        migrationName,
        alreadyApplied: false,
        appliedNow: true,
        schema,
      })
    );
  } catch (error) {
    if (client) {
      await client.query("ROLLBACK").catch(() => {});
    }
    console.error(error.message);
    process.exitCode = 1;
  } finally {
    if (client) client.release();
    await pool.end();
  }
})();
