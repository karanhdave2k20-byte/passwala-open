// Per-IP limits, on top of the login limits kept in the database.
import { rateLimit } from 'express-rate-limit';

const limiter = (windowMinutes, limit, message) => rateLimit({
  windowMs: windowMinutes * 60 * 1000,
  limit,
  standardHeaders: true,
  legacyHeaders: false,
  handler: (req, res) => res.status(429).json({ success: false, error: message }),
});

/** Every request to the panel's API. */
export const apiLimiter = limiter(1, 300, 'Too many requests. Please slow down.');
export const approveLimiter = limiter(15, 30, 'Too many tries. Try again in 15 minutes.');
const writeLimiter = limiter(1, 60, 'Too many requests. Please slow down.');

/** Limits every request that changes data. */
export const limitWrites = (req, res, next) => (req.method === 'GET' ? next() : writeLimiter(req, res, next));
