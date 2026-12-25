// Place search for the ride screen: OpenStreetMap Nominatim, asked from here
// (not from every phone) so we send one clear User-Agent, keep to its
// one-request-per-second rule and cache answers.
const BASE = (process.env.NOMINATIM_URL || 'https://nominatim.openstreetmap.org').replace(/\/+$/, '');
const UA = 'PasswalaApp/1.0 (place search for ride booking)';
const cache = new Map(); // key -> { at, value }
const TTL = 6 * 60 * 60 * 1000;
let chain = Promise.resolve();
let waiting = 0;

function remember(key, value) {
  if (cache.size > 800) cache.delete(cache.keys().next().value);
  cache.set(key, { at: Date.now(), value });
}

/** Runs one request at a time, at least a second apart. */
function throttled(fn) {
  // Too many waiting: say no instead of letting the line grow.
  if (waiting >= 12) throw new Error('place search is busy');
  waiting += 1;
  const run = chain.then(fn, fn).finally(() => { waiting -= 1; });
  chain = run.then(() => new Promise((r) => setTimeout(r, process.env.NOMINATIM_URL ? 0 : 1100)), () => new Promise((r) => setTimeout(r, 1100)));
  return run;
}

async function getJson(path) {
  const res = await fetch(`${BASE}${path}`, { headers: { 'User-Agent': UA, 'Accept-Language': 'en' }, signal: AbortSignal.timeout(8000) });
  if (!res.ok) throw new Error(`places ${res.status}`);
  return res.json();
}

const shape = (r) => ({
  name: String(r.name || r.display_name || '').split(',')[0].trim() || 'Place',
  address: String(r.display_name || '').split(',').map((s) => s.trim()).filter((s) => s && !/(taluka|tehsil|tahsil|district|division|mandal)$/i.test(s)).join(', ').slice(0, 200),
  lat: Number(r.lat),
  lng: Number(r.lon),
});

const PHOTON = (process.env.PHOTON_URL || 'https://photon.komoot.io').replace(/\/+$/, '');
const INDIA_BOX = '68.1,6.5,97.5,37.1'; // west,south,east,north

function uniq(list) {
  const seen = new Set();
  return list.filter((v) => {
    const k = v.toLowerCase();
    if (!v || seen.has(k)) return false;
    seen.add(k);
    return true;
  });
}

/** Photon is made for type-as-you-type: it matches word starts ("mani" finds Maninagar). */
async function photonSearch(q, near, local = false) {
  const d = 0.45; // about 50 km around the user
  const box = local && near ? `${near.lng - d},${near.lat - d},${near.lng + d},${near.lat + d}` : INDIA_BOX;
  let path = `/api/?limit=${local ? 12 : 10}&lang=en&bbox=${box}&q=${encodeURIComponent(q)}`;
  if (near) path += `&lat=${near.lat}&lon=${near.lng}&location_bias_scale=0.8`;
  const res = await fetch(`${PHOTON}${path}`, { headers: { 'User-Agent': UA }, signal: AbortSignal.timeout(7000) });
  if (!res.ok) throw new Error(`photon ${res.status}`);
  const json = await res.json();
  return (json.features || []).map((f) => {
    const p = f.properties || {};
    const [lng, lat] = f.geometry?.coordinates || [];
    const name = String(p.name || p.street || '').trim();
    const admin = (v) => v && !/(taluka|tehsil|tahsil|district|division|mandal)$/i.test(String(v).trim());
    const address = uniq([name, p.housenumber && p.street ? `${p.housenumber} ${p.street}` : p.street, p.locality, admin(p.district) ? p.district : null, p.city, admin(p.county) ? p.county : null, p.state])
      .join(', ').slice(0, 200);
    return { name: name || 'Place', address: address || name, lat: Number(lat), lng: Number(lng), cc: p.countrycode };
  }).filter((r) => r.cc === 'IN' && Number.isFinite(r.lat) && Number.isFinite(r.lng));
}

/** Best matches first: name starts with what was typed, then name contains it, then the rest. */
function rank(list, q, near) {
  const words = q.toLowerCase().split(/\s+/).filter(Boolean);
  const score = (r) => {
    const name = r.name.toLowerCase();
    const all = `${name} ${r.address.toLowerCase()}`;
    if (!words.every((w) => all.includes(w))) return -1; // unrelated: drop
    // A place within about 50 km of the user beats a better name far away.
    const bonus = near && Math.abs(r.lat - near.lat) < 0.45 && Math.abs(r.lng - near.lng) < 0.45 ? 4 : 0;
    if (name.startsWith(q.toLowerCase())) return 3 + bonus;
    if (words.every((w) => name.includes(w))) return 2 + bonus;
    return 1 + bonus;
  };
  const seen = new Set();
  return list
    .map((r) => ({ r, s: score(r) }))
    .filter((x) => x.s > 0)
    .sort((a, b) => b.s - a.s) // stable: keeps the "near you" order inside a score
    .map((x) => x.r)
    .filter((r) => {
      const k = `${r.name.toLowerCase()}|${r.lat.toFixed(3)},${r.lng.toFixed(3)}`;
      if (seen.has(k)) return false;
      seen.add(k);
      return true;
    })
    .slice(0, 8)
    .map(({ name, address, lat, lng }) => ({ name, address, lat, lng }));
}

async function nominatimSearch(q, near) {
  let path = `/search?format=jsonv2&limit=8&countrycodes=in&addressdetails=0&q=${encodeURIComponent(q)}`;
  if (near) {
    const d = 0.6; // about 60 km around the user
    path += `&viewbox=${near.lng - d},${near.lat + d},${near.lng + d},${near.lat - d}`;
  }
  const rows = await throttled(() => getJson(path));
  return (Array.isArray(rows) ? rows : []).map(shape).filter((p) => Number.isFinite(p.lat) && Number.isFinite(p.lng));
}

/** Up to 8 places in India matching the text, best match first, near [near] when given. */
export async function searchPlaces(q, near) {
  const key = `s:${q.toLowerCase()}:${near ? `${near.lat.toFixed(1)},${near.lng.toFixed(1)}` : ''}`;
  const hit = cache.get(key);
  if (hit && Date.now() - hit.at < TTL) return hit.value;
  let value = [];
  let failed = null;
  try {
    // Places near the user first (a school typed in Surat is the one in Surat),
    // then the rest of India.
    const [localList, wide] = await Promise.all([
      near ? photonSearch(q, near, true).catch(() => []) : [],
      photonSearch(q, near),
    ]);
    value = rank([...localList, ...wide], q, near);
  } catch (e) {
    failed = e;
  }
  if (!value.length) {
    try {
      value = rank((await nominatimSearch(q, near)).map((r) => ({ ...r, cc: 'IN' })), q, near);
      failed = null;
    } catch (e) {
      failed = failed || e;
    }
  }
  if (failed && !value.length) throw failed; // both down: say so, do not cache
  remember(key, value);
  return value;
}

/** The address of a point (a tap on the map). */
export async function reversePlace(lat, lng) {
  const key = `r:${lat.toFixed(4)},${lng.toFixed(4)}`;
  const hit = cache.get(key);
  if (hit && Date.now() - hit.at < TTL) return hit.value;
  const row = await throttled(() => getJson(`/reverse?format=jsonv2&zoom=17&lat=${lat}&lon=${lng}`));
  const value = row && row.display_name ? { ...shape({ ...row, lat, lon: lng }) } : { name: 'Pinned location', address: 'Pinned location', lat, lng };
  remember(key, value);
  return value;
}
