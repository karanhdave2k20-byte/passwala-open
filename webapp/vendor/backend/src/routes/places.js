// Place search for the business location map: the same real place data the
// customer app uses (Photon, then OpenStreetMap Nominatim), asked from here so
// we keep to their rules and cache answers. GET /places/search?q=  and
// GET /places/reverse?lat&lng
import express from 'express';
import { fail, handle } from '../lib/http.js';
import { requireVendor } from '../middleware/auth.js';
import { placesLimiter } from '../middleware/rateLimits.js';
import { searchPlaces, reversePlace } from '../services/places.js';

const router = express.Router();
router.use('/places', requireVendor, placesLimiter);

router.get('/places/search', handle(async (req, res) => {
  const q = String(req.query.q ?? '').trim().replace(/\s+/g, ' ').slice(0, 100);
  if (q.length < 2) fail(400, 'Type at least 2 letters.');
  const lat = Number(req.query.lat);
  const lng = Number(req.query.lng);
  const near = Number.isFinite(lat) && Number.isFinite(lng) && lat && lng ? { lat, lng } : null;
  try {
    res.json({ success: true, places: await searchPlaces(q, near) });
  } catch (e) {
    console.warn('place search failed:', e.message);
    fail(502, 'Place search is not available right now. Tap the map to choose a place.');
  }
}));

router.get('/places/reverse', handle(async (req, res) => {
  const lat = Number(req.query.lat);
  const lng = Number(req.query.lng);
  if (!(lat >= 6 && lat <= 38) || !(lng >= 68 && lng <= 98)) fail(400, 'Choose a place in India.');
  try {
    res.json({ success: true, place: await reversePlace(lat, lng) });
  } catch {
    res.json({ success: true, place: { name: 'Pinned location', address: 'Pinned location', lat, lng } });
  }
}));

export default router;
