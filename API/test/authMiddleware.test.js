const assert = require("node:assert/strict");
const { after, before, beforeEach, test } = require("node:test");
const crypto = require("node:crypto");
const express = require("express");
const jwt = require("jsonwebtoken");

const testJwtSecret = crypto.randomBytes(32).toString("hex");
const previousJwtSecret = process.env.JWT_SECRET;
process.env.JWT_SECRET = testJwtSecret;

const pool = require("../src/config/database");
const { authenticateToken, authorizeRoles } = require("../src/middlewares/authMiddleware");

const app = express();
app.get(
  "/admin",
  authenticateToken,
  authorizeRoles("admin"),
  (req, res) => res.status(200).json({ user: req.user })
);

let server;
let baseUrl;
let queryHandler;
let queryCalls;
const originalQuery = pool.query;

const createToken = (role, id = "9271c3fb-e0f3-4f82-b830-488594b4eaf3") =>
  jwt.sign({ id, role }, testJwtSecret);

before(async () => {
  pool.query = (...args) => {
    queryCalls.push(args);
    return queryHandler(...args);
  };
  server = app.listen(0, "127.0.0.1");
  await new Promise((resolve) => server.once("listening", resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}`;
});

beforeEach(() => {
  queryCalls = [];
  queryHandler = async () => ({ rows: [] });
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

test("valid JWT uses the current active account role from the database", async () => {
  const id = "9271c3fb-e0f3-4f82-b830-488594b4eaf3";
  queryHandler = async () => ({
    rows: [{ id, role: "admin", is_active: true }],
  });

  const response = await fetch(`${baseUrl}/admin`, {
    headers: { Authorization: `Bearer ${createToken("customer", id)}` },
  });
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(body.user.role, "admin");
  assert.equal(queryCalls.length, 1);
  assert.deepEqual(queryCalls[0][1], [id]);
});

test("valid JWT for an inactive account is rejected", async () => {
  queryHandler = async () => ({
    rows: [{
      id: "9271c3fb-e0f3-4f82-b830-488594b4eaf3",
      role: "admin",
      is_active: false,
    }],
  });

  const response = await fetch(`${baseUrl}/admin`, {
    headers: { Authorization: `Bearer ${createToken("admin")}` },
  });

  assert.equal(response.status, 401);
  assert.equal(queryCalls.length, 1);
});

test("invalid JWT is rejected without querying the database", async () => {
  const response = await fetch(`${baseUrl}/admin`, {
    headers: { Authorization: "Bearer invalid-token" },
  });

  assert.equal(response.status, 401);
  assert.equal(queryCalls.length, 0);
});

test("missing token is rejected without querying the database", async () => {
  const response = await fetch(`${baseUrl}/admin`);

  assert.equal(response.status, 401);
  assert.equal(queryCalls.length, 0);
});

test("database failure denies access with a generic 503 response", async () => {
  queryHandler = async () => {
    throw new Error("private database detail");
  };

  const response = await fetch(`${baseUrl}/admin`, {
    headers: { Authorization: `Bearer ${createToken("admin")}` },
  });
  const body = await response.json();

  assert.equal(response.status, 503);
  assert.equal(body.success, false);
  assert.equal(body.message, "Sesi tidak dapat diverifikasi. Coba lagi nanti.");
  assert.doesNotMatch(JSON.stringify(body), /private database detail/);
});

test("database role is used to deny a stale privileged JWT", async () => {
  const id = "9271c3fb-e0f3-4f82-b830-488594b4eaf3";
  queryHandler = async () => ({
    rows: [{ id, role: "customer", is_active: true }],
  });

  const response = await fetch(`${baseUrl}/admin`, {
    headers: { Authorization: `Bearer ${createToken("admin", id)}` },
  });

  assert.equal(response.status, 403);
  assert.equal(queryCalls.length, 1);
});
