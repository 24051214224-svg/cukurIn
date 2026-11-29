
const express = require("express");
const router = express.Router();

const {
  register,
  login,
  getMe,
} = require("../controllers/authController");

const {
  authenticateToken,
} = require("../middlewares/authMiddleware");
const {
  createLoginRateLimiter,
} = require("../middlewares/loginRateLimiter");

const loginRateLimiter = createLoginRateLimiter();

router.post("/register", register);
router.post("/login", loginRateLimiter, login);
router.get("/me", authenticateToken, getMe);

module.exports = router;
