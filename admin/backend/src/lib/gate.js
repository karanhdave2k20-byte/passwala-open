// When a ticket may be scanned: from 1 hour before the event until it is over.
// The same file is in the vendor and the admin backend.
import { db } from '../config/supabase.js';
import { check } from './http.js';

const HOUR = 3600 * 1000;
const OPENS_BEFORE = HOUR;
const LASTS = 6 * HOUR; // when no end time is set

const span = (s) => {
  const start = new Date(s.starts_at).getTime();
  const end = s.ends_at ? new Date(s.ends_at).getTime() : 0;
  return { start, opens: start - OPENS_BEFORE, closes: Math.max(end, start + LASTS) };
};

/** { state: 'open' | 'early' | 'over', start, opens } for one ticket booking. */
export async function gateState(booking, now = Date.now()) {
  const event = check(await db.from('app_events').select('starts_at, ends_at').eq('id', booking.event_id).single());
  const { data: dates } = await db.from('app_event_dates').select('id, starts_at, ends_at').eq('event_id', booking.event_id);
  const own = (dates || []).find((d) => d.id === booking.event_date_id);
  // A pass without one date works on every date of the event.
  const spans = (own ? [own] : dates?.length ? dates : [event]).map(span).sort((a, b) => a.start - b.start);
  const open = spans.find((s) => now >= s.opens && now <= s.closes);
  const next = spans.find((s) => now < s.opens);
  const s = open || next || spans.at(-1);
  return {
    state: open ? 'open' : next ? 'early' : 'over',
    start: new Date(s.start).toISOString(),
    opens: new Date(s.opens).toISOString(),
  };
}

export const indiaTime = (iso) => new Date(iso).toLocaleString('en-IN', {
  timeZone: 'Asia/Kolkata', day: 'numeric', month: 'short', year: 'numeric', hour: 'numeric', minute: '2-digit',
}).replace(/\b(am|pm)\b/, (m) => m.toUpperCase());
