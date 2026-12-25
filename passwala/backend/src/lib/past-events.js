// Tickets of events that are over are completed by themselves. That is what
// puts the money of a paid ticket into the organiser's balance (database
// trigger), also when a guest never came to the gate.
import { db } from '../config/supabase.js';
import { check } from './http.js';

const AFTER_MS = 12 * 3600 * 1000;

/** Never throws. */
export async function completePastEvents(now = Date.now()) {
  try {
    const cutoff = now - AFTER_MS;
    const rows = check(await db.from('app_bookings')
      .select('id, scheduled_at, event_date_id, event:app_events(starts_at, ends_at)')
      .eq('kind', 'event').in('status', ['confirmed', 'in_progress'])
      .lt('scheduled_at', new Date(cutoff).toISOString()).limit(200));
    for (const b of rows) {
      // A ticket for one date ends with that date, others with the whole event.
      const ends = b.event_date_id ? [b.scheduled_at] : [b.scheduled_at, b.event?.starts_at, b.event?.ends_at];
      if (Math.max(...ends.filter(Boolean).map((t) => new Date(t).getTime())) > cutoff) continue;
      check(await db.from('app_bookings').update({ status: 'completed' })
        .eq('id', b.id).in('status', ['confirmed', 'in_progress']));
    }
  } catch (err) {
    console.error('past events:', err.cause?.message || err.message);
  }
}

export function startPastEventsTimer() {
  completePastEvents();
  setInterval(completePastEvents, 15 * 60 * 1000).unref();
}
