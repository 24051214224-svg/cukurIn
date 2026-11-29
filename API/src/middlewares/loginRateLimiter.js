const createLoginRateLimiter = ({
  windowMs = 15 * 60 * 1000,
  maxAttempts = 5,
  now = () => Date.now(),
} = {}) => {
  const attemptsByIp = new Map();

  const cleanupInterval = setInterval(() => {
    const currentTime = now();
    for (const [ip, entry] of attemptsByIp) {
      if (entry.resetAt <= currentTime) {
        attemptsByIp.delete(ip);
      }
    }
  }, windowMs);
  cleanupInterval.unref();

  return (req, res, next) => {
    const ip = req.ip || req.socket?.remoteAddress || "unknown";
    const currentTime = now();
    let entry = attemptsByIp.get(ip);

    if (!entry || entry.resetAt <= currentTime) {
      entry = { count: 0, resetAt: currentTime + windowMs };
      attemptsByIp.set(ip, entry);
    }

    if (entry.count >= maxAttempts) {
      const retryAfter = Math.max(
        1,
        Math.ceil((entry.resetAt - currentTime) / 1000)
      );
      res.set("Retry-After", String(retryAfter));
      return res.status(429).json({
        success: false,
        message: "Terlalu banyak percobaan login. Coba lagi nanti.",
      });
    }

    entry.count += 1;
    return next();
  };
};

module.exports = { createLoginRateLimiter };
