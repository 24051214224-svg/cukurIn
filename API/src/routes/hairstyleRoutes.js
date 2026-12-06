const express = require("express");
const {
  getHairstyles,
  getRecommendations,
  createHairstyle,
  updateHairstyle,
  deleteHairstyle,
} = require("../controllers/hairstyleController");
const {
  authenticateToken,
  authorizeRoles,
} = require("../middlewares/authMiddleware");

const router = express.Router();

router.get(
  "/",
  authenticateToken,
  authorizeRoles("customer", "admin"),
  getHairstyles
);

router.get(
  "/recommendations",
  authenticateToken,
  authorizeRoles("customer"),
  getRecommendations
);

router.post(
  "/",
  authenticateToken,
  authorizeRoles("admin"),
  createHairstyle
);

router.put(
  "/:id",
  authenticateToken,
  authorizeRoles("admin"),
  updateHairstyle
);

router.delete(
  "/:id",
  authenticateToken,
  authorizeRoles("admin"),
  deleteHairstyle
);

module.exports = router;
