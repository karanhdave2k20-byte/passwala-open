# Vendor app — redesign report

Status as of 23 Dec 2026.

## Event organizer (highest priority)
- **Create event = 7-step wizard** (`vendor_create_event_screen.dart`): Type → Basics → Schedule → Location → Tickets → Extra info → Preview & Publish.
  - Draft is saved on the phone; Publish works once: it is saved as a draft on the server, then dates and tickets are added, then it goes to published. If any step fails, the event is removed again.
  - Tours: departures, destination, itinerary, included/excluded.
  - Optional booking window, map pin, "separate seats for each date" (on by default) and "pass for all dates".
- **Event dashboard** (`vendor_event_dashboard_screen.dart`), new this pass:
  - **Sales panel:** tickets sold and ticket revenue, from confirmed bookings only.
  - **Pipeline:** Drafts / Upcoming / Ongoing / Past / Cancelled, worked out from the events' real dates and status.
  - Numbers count up once (a single tween, nothing runs continuously).
- **Edit / cancel.** Choosing "Cancelled", or removing an event, asks for confirmation; the server then cancels and refunds every ticket. A cancelled event can't be edited.
- **Tickets and attendees.**
  - Ticket orders show the real ticket type and session.
  - Attendees are filled from real bookings.
  - Manual check-in uses the server, the same as a QR scan.
  - Each ticket card shows which date it is for.
- **Old phone-only Tours** are still reachable under "Old tours on this phone" (only shown when there are some).

## Shop vendor
- Product stock, category, brand and reorder level are saved on the server. Orders lower the stock; cancelling returns it. The server's count is used after orders.
- New orders arrive **pending** and are accepted or rejected in the existing screens.

## Service vendor
- **Saved on the server:** pricing type, where the service happens, included/not included, the business address and working hours.
- **Working-hours screen** now saves to every service, so customers can only book inside those hours.
- **Reschedule** saves on the server and notifies the customer.
- New bookings arrive **pending** (confirm/reject works).

## Brand palette
Vendor tokens already matched the brand values. The leftover hard-coded greys were swapped in 20 files.

## Not done in this pass
- **Dashboards not redesigned:** the shop and service dashboards were not re-laid-out (beyond the data changes above).
- **No booking-trend charts:** booking trends over time need a reports endpoint, which doesn't exist yet. A chart was not faked.
- **"Remaining seats"** is not shown on the dashboard: the vendor app does not load the live remaining seats for each ticket type.
- Not checked on a real phone yet.
