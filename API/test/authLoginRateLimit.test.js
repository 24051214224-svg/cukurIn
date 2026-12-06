const assert = require("node:assert/strict");
const { after, before, test } = require("node:test");
const bcrypt = require("bcryptjs");
const crypto = require("node:crypto");

const testJwtSecret = crypto.randomBytes(32).toString("hex");
const previousJwtSecret = process.env.JWT_SECRET;
process.env.JWT_SECRET = testJwtSecret;

const app = require("../src/app");
const pool = require("../src/config/database");

const email = "login-test@example.invalid";
const password = "test-password-123";
const userId = "9271c3fb-e0f3-4f82-b830-488594b4eaf3";
let passwordHash;
let server;
let baseUrl;
const originalQuery = pool.query;

const login = (submittedPassword = password, submittedEmail = email) =>
  fetch(`${baseUrl}/api/auth/login`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ email: submittedEmail, password: submittedPassword }),
  });

before(async () => {
  passwordHash = await bcrypt.hash(password, 4);
  pool.query = async (sql, params) => {
    if (
      sql.includes("FROM users WHERE LOWER(email) = LOWER($1)") &&
      String(params[0]).toLowerCase() === email.toLowerCase()
    ) {
      return {
        rows: [{
          id: userId,
          full_name: "Test User",
          email,
          phone_number: "081234567890",
          password_hash: passwordHash,
          role: "customer",
          is_active: true,
        }],
      };
    }
    throw new Error("Unexpected database query in login rate limit test.");
  };
  server = app.listen(0, "127.0.0.1");
  await new Promise((resolve) => server.once("listening", resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}`;
});

after(async () => {
  pool.query = originalQuery;
  await new Promise((resolve, reject) => {
    server.close((error) => (error ? reject(error) : resolve()));
  });
  if (previousJwtSecret === undefined) {
    delete process.env.JWT_SECRET;
  } else {
    process.env.JWT_SECRET = previousJwtSecret;
  }
});

test("login works, returns 429 at the limit, and works after the window expires", async () => {
  const successfulLogin = await login(undefined, email.toUpperCase());
  const successfulBody = await successfulLogin.json();
  assert.equal(successfulLogin.status, 200);
  assert.equal(successfulBody.success, true);
  assert.equal(typeof successfulBody.data.token, "string");

  for (let attempt = 0; attempt < 4; attempt += 1) {
    const response = await login("incorrect-password");
    assert.equal(response.status, 401);
  }

  const limitedResponse = await login();
  const limitedBody = await limitedResponse.json();
  assert.equal(limitedResponse.status, 429);
  assert.equal(Number(limitedResponse.headers.get("retry-after")) > 0, true);
  assert.equal(
    limitedBody.message,
    "Terlalu banyak percobaan login. Coba lagi nanti."
  );
  assert.doesNotMatch(JSON.stringify(limitedBody), /password|login-test@example/i);

  const realNow = Date.now;
  Date.now = () => realNow() + 15 * 60 * 1000 + 1000;
  let responseAfterWindow;
  try {
    responseAfterWindow = await login();
  } finally {
    Date.now = realNow;
  }

  assert.equal(responseAfterWindow.status, 200);
});
