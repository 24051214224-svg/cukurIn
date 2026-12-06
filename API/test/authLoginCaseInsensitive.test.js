const assert = require("node:assert/strict");
const { test } = require("node:test");
const bcrypt = require("bcryptjs");
const crypto = require("node:crypto");

const pool = require("../src/config/database");
const { login } = require("../src/controllers/authController");

test("login matches an email regardless of letter case", async () => {
  process.env.JWT_SECRET = "isolated-login-test-secret";
  const email = `${crypto.randomUUID()}@example.invalid`;
  const submittedEmail = email.toUpperCase();
  const password = crypto.randomBytes(18).toString("hex");
  const passwordHash = await bcrypt.hash(password, 4);
  const originalQuery = pool.query;
  let capturedQuery;

  pool.query = async (sql, params) => {
    capturedQuery = { sql, params };
    if (
      sql.includes("FROM users WHERE LOWER(email) = LOWER($1)") &&
      String(params[0]).toLowerCase() === email.toLowerCase()
    ) {
      return {
        rows: [{
          id: crypto.randomUUID(),
          full_name: "Test User",
          email,
          phone_number: "081234567890",
          password_hash: passwordHash,
          role: "customer",
          is_active: true,
        }],
      };
    }
    return { rows: [] };
  };

  const response = {
    statusCode: undefined,
    body: undefined,
    status(code) {
      this.statusCode = code;
      return this;
    },
    json(body) {
      this.body = body;
      return this;
    },
  };

  try {
    await login(
      { body: { email: submittedEmail, password } },
      response
    );
    assert.equal(capturedQuery.params[0], submittedEmail);
    assert.match(
      capturedQuery.sql,
      /WHERE LOWER\(email\) = LOWER\(\$1\)/
    );
    assert.equal(response.statusCode, 200);
    assert.equal(response.body.success, true);
  } finally {
    pool.query = originalQuery;
  }
});
