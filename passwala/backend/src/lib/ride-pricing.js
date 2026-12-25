// Ride prices. The admin panel saves them in app_ride_settings ('pricing');
// until then these defaults are used. The server always works out the fare
// itself: the app only shows what the server said.
import { db } from '../config/supabase.js';
import { check, fail } from './http.js';

export const VEHICLES = ['bike', 'auto', 'car'];

export const DEFAULT_PRICING = {
  enabled: true,
  roadFactor: 1.3, // roads are longer than a straight line
  maxKm: 60,
  vehicles: {
    bike: { baseFare: 10, perKm: 5.5, minFare: 25 },
    auto: { baseFare: 15, perKm: 6.5, minFare: 40 },
    car: { baseFare: 25, perKm: 10, minFare: 70 },
  },
  // Times are Indian time. "22:00" to "05:00" runs past midnight.
  timeRules: [
    { label: 'Evening rush', from: '17:00', to: '21:00', multiplier: 1.25 },
    { label: 'Late night', from: '22:00', to: '05:00', multiplier: 1.3 },
  ],
};

const HHMM = /^([01]\d|2[0-3]):[0-5]\d$/;
const num = (v, name, min, max) => {
  const n = Number(v);
  if (!Number.isFinite(n) || n < min || n > max) fail(400, `${name} must be between ${min} and ${max}.`);
  return Math.round(n * 100) / 100;
};

/** Checks and cleans pricing sent by the admin panel. Throws a 400 on bad input. */
export function normalizePricing(raw) {
  if (!raw || typeof raw !== 'object') fail(400, 'Send the ride prices.');
  const vehicles = {};
  for (const v of VEHICLES) {
    const r = raw.vehicles?.[v];
    if (!r) fail(400, `Prices for ${v} are missing.`);
    const out = {
      baseFare: num(r.baseFare, `${v}: starting fare`, 0, 1000),
      perKm: num(r.perKm, `${v}: price per km`, 0, 200),
      minFare: num(r.minFare, `${v}: minimum fare`, 0, 5000),
    };
    if (out.perKm === 0 && out.baseFare === 0) fail(400, `${v}: set a starting fare or a price per km.`);
    vehicles[v] = out;
  }
  const rules = Array.isArray(raw.timeRules) ? raw.timeRules : [];
  if (rules.length > 8) fail(400, 'At most 8 time rules.');
  const timeRules = rules.map((r, i) => {
    if (!HHMM.test(String(r?.from)) || !HHMM.test(String(r?.to))) fail(400, `Time rule ${i + 1}: use times like 17:00.`);
    if (r.from === r.to) fail(400, `Time rule ${i + 1}: start and end time are the same.`);
    const label = String(r.label ?? '').trim().slice(0, 30);
    if (!label) fail(400, `Time rule ${i + 1}: give it a name.`);
    return { label, from: r.from, to: r.to, multiplier: num(r.multiplier, `Time rule ${i + 1}: multiplier`, 0.5, 5) };
  });
  return {
    enabled: raw.enabled !== false,
    roadFactor: num(raw.roadFactor ?? 1.3, 'Road factor', 1, 3),
    maxKm: num(raw.maxKm ?? 60, 'Longest ride (km)', 1, 500),
    vehicles,
    timeRules,
  };
}

export async function getPricing() {
  const { data, error } = await db.from('app_ride_settings').select('value').eq('key', 'pricing').maybeSingle();
  check({ data, error });
  if (!data?.value) return DEFAULT_PRICING;
  try { return normalizePricing(data.value); } catch { return DEFAULT_PRICING; }
}

const minutesOf = (hhmm) => Number(hhmm.slice(0, 2)) * 60 + Number(hhmm.slice(3));

/** Minutes since midnight in India. */
export function istMinutes(date = new Date()) {
  const ist = new Date(date.getTime() + 5.5 * 60 * 60 * 1000);
  return ist.getUTCHours() * 60 + ist.getUTCMinutes();
}

/** The time rule that applies now (the highest multiplier if several), or null. */
export function activeRule(pricing, date = new Date()) {
  const now = istMinutes(date);
  let best = null;
  for (const r of pricing.timeRules || []) {
    const a = minutesOf(r.from);
    const b = minutesOf(r.to);
    const inside = a < b ? now >= a && now < b : now >= a || now < b;
    if (inside && (!best || r.multiplier > best.multiplier)) best = r;
  }
  return best;
}

export function straightKm(lat1, lng1, lat2, lng2) {
  const rad = (d) => (d * Math.PI) / 180;
  const a = Math.sin(rad(lat2 - lat1) / 2) ** 2
    + Math.cos(rad(lat1)) * Math.cos(rad(lat2)) * Math.sin(rad(lng2 - lng1) / 2) ** 2;
  return 2 * 6371 * Math.asin(Math.sqrt(a));
}

/** Fare for one vehicle. */
export function fareFor(pricing, vehicle, km, date = new Date()) {
  const p = pricing.vehicles[vehicle];
  const rule = activeRule(pricing, date);
  const mult = rule ? rule.multiplier : 1;
  const fare = Math.max(p.minFare, Math.round((p.baseFare + p.perKm * km) * mult));
  return { fare, multiplier: mult, note: rule ? `${rule.label} x${mult}` : null };
}

/** Road distance in km (2 decimals) between two points, for this pricing. */
export function roadKm(pricing, a, b) {
  return Math.round(straightKm(a.lat, a.lng, b.lat, b.lng) * pricing.roadFactor * 100) / 100;
}
