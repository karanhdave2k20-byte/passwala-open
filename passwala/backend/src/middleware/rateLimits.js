// Per-IP limits, on top of the per-phone OTP limits kept in the database.
import { rateLimit } from 'express-rate-limit';
import { env } from '../config/env.js';

const limiter = (windowMinutes, limit, message) => rateLimit({
  windowMs: windowMinutes * 60 * 1000,
  limit,
  standardHeaders: true,
  legacyHeaders: false,
  skip: (req) => [req.body?.phone, (req.user ?? req.vendor)?.phone]
    .some((p) => env.unlimitedPhones.includes(String(p ?? '').replace(/\D/g, '').slice(-10))),
  handler: (req, res) => res.status(429).json({ success: false, error: message }),
});

export const otpSendLimiter = limiter(15, 10, 'Too many OTP requests from this network. Try again in 15 minutes.');
export const otpVerifyLimiter = limiter(15, 30, 'Too many login attempts from this network. Try again in 15 minutes.');
const writeLimiter = limiter(1, 60, 'Too many requests. Please slow down.');

/** Limits every request that changes data. */
export const limitWrites = (req, res, next) => (req.method === 'GET' ? next() : writeLimiter(req, res, next));

/** Place search and map taps: they reach an outside service, so keep them modest. */
export const placesLimiter = limiter(1, 40, 'Too many searches. Please wait a minute.');
