import { isConfigured } from '../config/env.js';

// Always https, no use of the camera, location... and no other site may hold
// this one in a window or load its files.
const COMMON = {
  'Strict-Transport-Security': 'max-age=31536000; includeSubDomains',
  'Permissions-Policy': 'camera=(), microphone=(), geolocation=(), payment=(), usb=()',
  'Cross-Origin-Opener-Policy': 'same-origin',
  'Cross-Origin-Resource-Policy': 'same-origin',
  'X-Content-Type-Options': 'nosniff',
  'Referrer-Policy': 'no-referrer',
  'X-Frame-Options': 'DENY',
};

/** Safe response headers for the API. */
export function apiHeaders(req, res, next) {
  res.set({
    ...COMMON,
    'Cache-Control': 'no-store',
  });
  next();
}

/** Headers for the admin web pages: only our own scripts may run. */
export function pageHeaders(req, res, next) {
  res.set({
    'Content-Security-Policy': [
      "default-src 'self'",
      "object-src 'none'",
      "script-src 'self'",
      "style-src 'self' https://fonts.googleapis.com",
      "font-src 'self' https://fonts.gstatic.com",
      "img-src 'self' https: data: blob:",
      "connect-src 'self'",
      "frame-ancestors 'none'",
      "base-uri 'none'",
      "form-action 'self'",
    ].join('; '),
    ...COMMON,
    'X-Robots-Tag': 'noindex, nofollow',
  });
  next();
}

/** Answer 503 until the database and secret are set up. */
export function requireConfigured(req, res, next) {
  if (!isConfigured) {
    return res.status(503).json({ success: false, error: 'Server is not configured yet.' });
  }
  next();
}
