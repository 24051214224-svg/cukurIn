const express = require("express");
const {
  getBarbers,
  getBarbersForAdmin,
  getBarberServices,
  assignBarberService,
  removeBarberService,
  getBarberById,
  createBarber,
  updateBarber,
  deactivateBarber,
} = require("../controllers/barberController");
const {
  getBarberSchedules,
  createBarberSchedule,
  updateBarberSchedule,
  deleteBarberSchedule,
} = require("../controllers/scheduleController");
const {
  createBarberTimeOff,
  cancelBarberTimeOff,
} = require("../controllers/barberTimeOffController");
const {
  authenticateToken,
  authorizeRoles,
} = require("../middlewares/authMiddleware");
const { getTodayQueues } = require("../controllers/queueController");
const {
  getBarberPortfolios,
  getBarberPortfolioById,
} = require("../controllers/portfolioController");
const { listBarberStatuses } = require("../controllers/barberStatusController");

const router = express.Router();

router.get("/", getBarbers);
router.get(
  "/status",
  authenticateToken,
  authorizeRoles("customer"),
  listBarberStatuses
);
router.get(
  "/:barberId/services",
  authenticateToken,
  authorizeRoles("admin", "customer"),
  getBarberServices
);
router.post(
  "/:barberId/services",
  authenticateToken,
  authorizeRoles("admin"),
  assignBarberService
);
router.delete(
  "/:barberId/services/:serviceId",
  authenticateToken,
  authorizeRoles("admin"),
  removeBarberService
);
router.get("/:barberId/portfolios", getBarberPortfolios);
router.get(
  "/:barberId/portfolios/:portfolioId",
  getBarberPortfolioById
);
router.get("/:barberId/schedules", getBarberSchedules);
router.get(
  "/:barberId/queues/today",
  authenticateToken,
  authorizeRoles("barber", "admin"),
  getTodayQueues
);
router.post(
  "/:barberId/schedules",
  authenticateToken,
  authorizeRoles("admin"),
  createBarberSchedule
);
router.patch(
  "/:barberId/schedules/:scheduleId",
  authenticateToken,
  authorizeRoles("admin"),
  updateBarberSchedule
);
router.delete(
  "/:barberId/schedules/:scheduleId",
  authenticateToken,
  authorizeRoles("admin"),
  deleteBarberSchedule
);
router.post(
  "/:barberId/time-off",
  authenticateToken,
  authorizeRoles("admin"),
  createBarberTimeOff
);
router.delete(
  "/:barberId/time-off/:leaveDate",
  authenticateToken,
  authorizeRoles("admin"),
  cancelBarberTimeOff
);
router.get(
  "/admin",
  authenticateToken,
  authorizeRoles("admin"),
  getBarbersForAdmin
);
router.post(
  "/",
  authenticateToken,
  authorizeRoles("admin"),
  createBarber
);
router.get("/:id", getBarberById);
router.put(
  "/:id",
  authenticateToken,
  authorizeRoles("admin"),
  updateBarber
);
router.delete(
  "/:id",
  authenticateToken,
  authorizeRoles("admin"),
  deactivateBarber
);

module.exports = router;
