
const pool = require("../config/database");
const jwt = require("jsonwebtoken");

const authenticateToken = async (req, res, next) => {
  const authHeader = req.headers.authorization;
  const token = authHeader?.startsWith("Bearer ")
    ? authHeader.split(" ")[1]
    : null;

  if (!token) {
    return res.status(401).json({
      success: false,
      message: "Token tidak ditemukan",
    });
  }

  let decoded;
  try {
    decoded = jwt.verify(token, process.env.JWT_SECRET);
  } catch (error) {
    return res.status(401).json({
      success: false,
      message: "Token tidak valid atau kedaluwarsa",
    });
  }

  if (
    decoded === null ||
    typeof decoded !== "object" ||
    typeof decoded.id !== "string"
  ) {
    return res.status(401).json({
      success: false,
      message: "Token tidak valid atau kedaluwarsa",
    });
  }

  let account;
  try {
    const result = await pool.query(
      "SELECT id, role, is_active FROM users WHERE id = $1",
      [decoded.id]
    );
    account = result.rows[0];
  } catch (error) {
    console.error("Authentication account lookup failed:", error.message);
    return res.status(503).json({
      success: false,
      message: "Sesi tidak dapat diverifikasi. Coba lagi nanti.",
    });
  }

  if (!account || account.is_active !== true) {
    return res.status(401).json({
      success: false,
      message: "Token tidak valid atau kedaluwarsa",
    });
  }

  req.user = { ...decoded, id: account.id, role: account.role };
  return next();
};

const authorizeRoles = (...roles) => {
  return (req, res, next) => {
    if (!roles.includes(req.user.role)) {
      return res.status(403).json({
        success: false,
        message: "Kamu tidak memiliki akses",
      });
    }

    next();
  };
};

module.exports = { authenticateToken, authorizeRoles };
