"use strict";

const assert = require("node:assert/strict");
const test = require("node:test");
const {
  TARGET_DATABASE_NAME,
  assertTargetDatabaseConfiguration,
  assertConnectedDatabaseName,
  createFirstAdmin,
} = require("../scripts/provisionFirstAdmin");

const makeClient = ({
  databaseName = TARGET_DATABASE_NAME,
  admins = [],
  identities = [],
} = {}) => {
  const calls = [];
  return {
    calls,
    async query(sql, params) {
      calls.push({ sql, params });
      if (sql.includes("SELECT current_database()")) {
        return { rows: [{ database_name: databaseName }] };
      }
      if (sql.includes("WHERE role = 'admin'")) {
        return { rows: admins };
      }
      if (sql.includes("lower(email) = $1")) {
        return { rows: identities };
      }
      return { rows: [] };
    },
  };
};

const sampleAdmin = {
  full_name: "Demo Admin",
  email: "Demo-Admin@Example.Invalid",
  phone_number: "081234567890",
};

test("admin provisioning requires the exact configured and connected database", () => {
  assert.doesNotThrow(() =>
    assertTargetDatabaseConfiguration(TARGET_DATABASE_NAME)
  );
  assert.throws(
    () => assertTargetDatabaseConfiguration("cukurin_p0_test"),
    /DB_NAME is exactly cukurin_db/
  );
  assert.throws(
    () => assertTargetDatabaseConfiguration(" cukurin_db "),
    /DB_NAME is exactly cukurin_db/
  );
  assert.doesNotThrow(() =>
    assertConnectedDatabaseName(TARGET_DATABASE_NAME)
  );
  assert.throws(
    () => assertConnectedDatabaseName("cukurin_p0_test"),
    /not the approved target/
  );
});

test("first-admin provisioning inserts only when no admin or identity exists", async () => {
  const client = makeClient();

  await createFirstAdmin(client, sampleAdmin, "bcrypt-hash");

  assert.ok(client.calls.some((call) => call.sql.includes("BEGIN")));
  assert.ok(client.calls.some((call) => call.sql.includes("LOCK TABLE users")));
  const insert = client.calls.find((call) =>
    call.sql.includes("INSERT INTO users")
  );
  assert.ok(insert);
  assert.deepEqual(insert.params, [
    sampleAdmin.full_name,
    sampleAdmin.email.toLowerCase(),
    sampleAdmin.phone_number,
    "bcrypt-hash",
  ]);
  const identityCheck = client.calls.find((call) =>
    call.sql.includes("lower(email) = $1")
  );
  assert.deepEqual(identityCheck.params, [
    sampleAdmin.email.toLowerCase(),
    sampleAdmin.phone_number,
  ]);
  assert.equal(client.calls.at(-1).sql, "COMMIT");
  assert.equal(
    client.calls.some((call) => /\b(UPDATE|DELETE)\b/i.test(call.sql)),
    false
  );
});

test("first-admin provisioning rolls back on existing admin or identity", async (t) => {
  await t.test("existing admin", async () => {
    const client = makeClient({ admins: [{ id: "existing-admin" }] });

    await assert.rejects(
      createFirstAdmin(client, sampleAdmin, "bcrypt-hash"),
      /admin account already exists/
    );
    assert.equal(client.calls.at(-1).sql, "ROLLBACK");
    assert.equal(
      client.calls.some((call) => call.sql.includes("INSERT INTO")),
      false
    );
  });

  await t.test("existing email or phone", async () => {
    const client = makeClient({ identities: [{ id: "existing-user" }] });

    await assert.rejects(
      createFirstAdmin(client, sampleAdmin, "bcrypt-hash"),
      /already in use/
    );
    assert.equal(client.calls.at(-1).sql, "ROLLBACK");
    assert.equal(
      client.calls.some((call) => call.sql.includes("INSERT INTO")),
      false
    );
  });
});

test("first-admin provisioning refuses a connection to another database before writes", async () => {
  const client = makeClient({ databaseName: "cukurin_p0_test" });

  await assert.rejects(
    createFirstAdmin(client, sampleAdmin, "bcrypt-hash"),
    /not the approved target/
  );
  assert.equal(
    client.calls.some((call) => /\b(BEGIN|INSERT|UPDATE|DELETE)\b/i.test(call.sql)),
    false
  );
});
