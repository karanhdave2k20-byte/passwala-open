# Events module report (customer + vendor + backend)

## Data (Neon, applied 22 Dec via the SQL Editor)
- **`app_events`:**
  - `event_type` (single / multi_day / tour) and `status` (draft / published / cancelled)
  - booking window: `booking_opens_at`, `booking_closes_at`
  - info: `terms`, `cancellation_policy`, `instructions`, `age_guidance`, `venue_address`
  - map pin: `latitude`, `longitude`; plus `is_featured` and `cancelled_at`
  - tour fields: `start_location`, `destination`, `returns_at`, `itinerary`, `inclusions`, `exclusions`
- **`app_event_dates`:** the dates, sessions or departures.
- **`app_event_tickets`:** price and seats for each ticket type, plus `event_date_id` (seats for one date) and `valid_for` (`date` / `all`).

## Statuses, all derived from real data
- **Upcoming / ongoing / past:** from the start and end times.
- **Sold out:** from the event's seats, or every ticket type still on sale.
- **Booking opens / closed:** from the booking window.
- **Cancelled:** from `status`.

Past, cancelled, sold-out and closed events have no active booking button.

## Workflows verified by automated tests
- Vendor creates a tour as a draft → it can't be published without departures → departures added → published → the customer API shows it with its tour details and booking deadline.
- Day tickets with their own seats: day 1 sells out while day 2 still has seats; the all-dates pass needs no date; a day ticket can't be used on another date; a ticket type with sales can't move to another date.
- Paid tickets: pay-at-venue refused; Passwala Pay required; the booking window is enforced.
- Vendor cancels an event: tickets cancelled, Passwala Pay refunded, the customer notified, the event hidden, and it can't be published again.
- Customer app (integration test with the test server): the event booking flow goes through details → booking → Pay with Passwala Pay → "Ticket booked" → My Bookings, and the seats go down by one.

## Remaining
- **No "related events"** on the details page yet.
- **No Hero transition** from poster to the details page.
- **Organizer profile page** exists, but isn't linked from the event details page.
- **Analytics:** there are no booking trend charts, since there's no reports endpoint.
