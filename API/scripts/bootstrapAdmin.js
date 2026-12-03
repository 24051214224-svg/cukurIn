"use strict";

const path = require("node:path");
const readline = require("node:readline/promises");
const { StringDecoder } = require("node:string_decoder");
const { stdin, stdout } = require("node:process");

const TARGET_DATABASE_NAME = "cukurin_p0_test";
const BCRYPT_COST = 12;

require("dotenv").config({
  path: path.resolve(__dirname, "../.env"),
  quiet: true,
});

const bcrypt = require("bcryptjs");
const pool = require("../src/config/database");
const { registerSchema } = require("../src/validators/authValidator");
const verifyPostgresTestDatabase = require("../test/helpers/verifyPostgresTestDatabase");

const readHiddenPassword = (prompt) =>
  new Promise((resolve, reject) => {
    if (!stdin.isTTY || typeof stdin.setRawMode !== "function") {
      reject(new Error("Password input requires an interactive terminal"));
      return;
    }

    stdout.write(prompt);
    try {
      stdin.setRawMode(true);
    } catch {
      reject(new Error("Could not enable hidden password input"));
      return;
    }

    stdin.resume();
    let password = "";
    let finished = false;
    const decoder = new StringDecoder("utf8");

    const finish = (error) => {
      if (finished) return;
      finished = true;
      stdin.removeListener("data", onData);
      stdin.removeListener("end", onEnd);
      stdin.removeListener("error", onError);

      let restoreError;
      try {
        stdin.setRawMode(false);
      } catch (caughtError) {
        restoreError = caughtError;
      }
      stdin.pause();
      stdout.write("\n");

      if (error) {
        reject(error);
      } else if (restoreError) {
        reject(new Error("Could not restore terminal input mode"));
      } else {
        resolve(password);
      }
    };

    const onData = (chunk) => {
      for (const character of decoder.write(chunk)) {
        if (character === "\u0003" || character === "\u0004") {
          finish(new Error("Password input cancelled"));
          return;
        }
        if (character === "\r" || character === "\n") {
          finish();
          return;
        }
        if (character === "\u0008" || character === "\u007f") {
          password = Array.from(password).slice(0, -1).join("");
          continue;
        }
        password += character;
      }
    };
    const onEnd = () => finish(new Error("Password input ended unexpectedly"));
    const onError = () => finish(new Error("Could not read password input"));

    stdin.on("data", onData);
    stdin.once("end", onEnd);
    stdin.once("error", onError);
  });

const promptForAdmin = async () => {
  const prompt = readline.createInterface({ input: stdin, output: stdout });
  let fullName;
  let email;
  let phoneNumber;

  try {
    fullName = await prompt.question("Full name: ");
    email = await prompt.question("Email: ");
    phoneNumber = await prompt.question("Phone number: ");
  } finally {
    prompt.close();
  }

  const password = await readHiddenPassword("Password (hidden): ");
  const validation = registerSchema.safeParse({
    full_name: fullName.trim(),
    email: email.trim().toLowerCase(),
    phone_number: phoneNumber.trim(),
    password,
  });

  if (!validation.success) {
    const messages = validation.error.issues
      .map((issue) => issue.message)
      .join("; ");
    throw new Error(`Input is invalid: ${messages}`);
  }

  const admin = validation.data;
  if (
    admin.full_name.length > 100 ||
    admin.email.length > 150 ||
    admin.phone_number.length > 20
  ) {
    throw new Error("Input exceeds the database field limits");
  }
  if (Buffer.byteLength(admin.password, "utf8") > 72) {
    throw new Error("Password cannot exceed 72 UTF-8 bytes");
  }

  return admin;
};

const assertTestDatabaseConfiguration = () => {
  if (
    process.env.DB_NAME?.trim() !== TARGET_DATABASE_NAME ||
    process.env.POSTGRES_TEST_DB_NAME?.trim() !== TARGET_DATABASE_NAME
  ) {
    throw new Error("Refusing to run unless the configured target is cukurin_p0_test");
  }
};

const main = async () => {
  let client;
  let transactionOpen = false;

  try {
    assertTestDatabaseConfiguration();
    await verifyPostgresTestDatabase(pool);

    const admin = await promptForAdmin();
    const passwordHash = await bcrypt.hash(admin.password, BCRYPT_COST);
    admin.password = "";

    client = await pool.connect();
    await client.query("BEGIN");
    transactionOpen = true;

    const databaseResult = await client.query(
      "SELECT current_database() AS database_name"
    );
    if (databaseResult.rows[0]?.database_name !== TARGET_DATABASE_NAME) {
      throw new Error("Connected database is not the approved test database");
    }

    // Serializes bootstrap runs; it blocks user writes briefly, not public pre-checks.
    await client.query("LOCK TABLE users IN SHARE ROW EXCLUSIVE MODE");
    const existingAdmin = await client.query(
      "SELECT id FROM users WHERE role = 'admin' LIMIT 1"
    );
    if (existingAdmin.rows.length > 0) {
      throw new Error("An admin account already exists; bootstrap stopped");
    }

    const existingUser = await client.query(
      `SELECT id
       FROM users
       WHERE lower(email) = $1 OR phone_number = $2`,
      [admin.email, admin.phone_number]
    );
    if (existingUser.rows.length > 0) {
      throw new Error("Email or phone number is already in use");
    }

    await client.query(
      `INSERT INTO users (
         full_name, email, phone_number, password_hash, role, is_active
       )
       VALUES ($1, $2, $3, $4, 'admin', TRUE)`,
      [admin.full_name, admin.email, admin.phone_number, passwordHash]
    );

    await client.query("COMMIT");
    transactionOpen = false;
    console.log("Bootstrap admin account created.");
  } catch (error) {
    if (client && transactionOpen) {
      try {
        await client.query("ROLLBACK");
      } catch (rollbackError) {
        console.error("Database rollback failed:", rollbackError.message);
      }
    }
    console.error("Bootstrap admin failed:", error.message);
    process.exitCode = 1;
  } finally {
    try {
      if (client) client.release();
    } finally {
      await pool.end();
    }
  }
};

main().catch((error) => {
  console.error("Bootstrap admin failed:", error.message);
  process.exitCode = 1;
});
