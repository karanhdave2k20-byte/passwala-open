# Passwala — Three-Service Audit & Implementation Report
### Near Shop · Service · Events (Events = main focus)

Date: 22 Dec 2026 · Scope: Customer app (`passwala/`), Vendor app (`vendor/`), both Node backends, `database/*.sql`
Status: **Phase 1 and Phase 2 done (22 Dec 2026), local only, not committed, no APK built.** Phase 3 (schema) still needs approval. See §7 for what changed.

---

## 1. Summary

The three services already exist end to end. The vendor and customer apps share **one database**: a vendor's shops, products, services and events go straight into `app_shops / app_products / app_services / app_events`, and customer bookings land in `app_bookings`, which the vendor app reads. Ownership checks are correct: a product can only be ordered from its own shop, and a vendor only sees bookings on their own listings.

The main gaps:

1. **Events are the weakest part of the data model, even though they should be the main focus.** Events have no draft/publish status, no booking deadline, no terms, no map point, no tour fields (itinerary, inclusions, return date), and seat counts are not tracked per session.
2. **Several vendor screens keep data only on the phone.** It is lost on reinstall and never reaches customers. This affects Tours, event session schedules, attendees, product categories/stock/variants, and service working hours/availability.
3. **Some workflows don't behave the way their screens say they do.** Examples: "Save draft" publishes the event live, and service bookings are auto-confirmed, so the vendor's "Confirm" button can never be used.
4. **The customer home screen puts Events last**, and there are three overlapping Events home screens.

---

## 2. What exists today (inventory)

### Database (shared)
| Area | Tables / columns | Notes |
|---|---|---|
| Shops | `app_shops` (name, description, phone, address, city, lat/lng, image_url, opens_at/closes_at, delivery_fee, rating, vendor_id) | One image only (no logo vs cover). |
| Products | `app_products` (shop_id, name, description, unit, price, mrp, image_url, in_stock) | **No stock quantity, category, variants.** Stock is a boolean only. |
| Services | `app_services` (category, name, description, provider_name/phone, base_price, duration_min, city, image_url, rating, vendor_id) | **No address, lat/lng, working hours, price range, availability.** |
| Events | `app_events` (+ `event_type` single/multi_day/tour, vendor_id, price, total/available_seats, starts_at/ends_at, venue, city, organizer) | **No draft/published/cancelled status, booking window, terms, policy, lat/lng, tour fields.** |
| Event tickets | `app_event_tickets` (name, price, total/available seats, sort_order) | Seats are **per event, not per date/session.** |
| Event dates | `app_event_dates` (starts_at, ends_at, venue, city) | Used for multi-day sessions and tour departures. No session title. |
| Bookings | `app_bookings` kind = shop_order / service / event; status pending → confirmed → in_progress → completed / cancelled; ticket_id, event_date_id, ticket_name, checked_in_at | Single table for all three services. Good. |
| Vendors | `app_vendors.vendor_type` = shop / service / event / rider; extra businesses through `owner_id` (sub-accounts) | One type per account; a multi-business owner switches accounts. |

### Backend endpoints
- **Customer** (`passwala/backend`): `/shops`, `/shops/:id` (with products), `/products/:id`, `/services`, `/services/:id`, `/events`, `/events/:id` (with tickets + dates), `/search`, `/bookings` CRUD + cancel (atomic seat reserve/release, wallet debit/refund).
- **Vendor** (`vendor/backend`): CRUD for shops, products, services and events, plus `PUT /events/:id/tickets` and `PUT /events/:id/dates`; `/orders`, `/orders/:id/status`, `/dashboard`, `/tickets/lookup`, `/tickets/check-in` (QR), uploads, wallet/payouts.

### Real QR ticketing
The customer e-ticket shows a QR (`PASSWALA-TICKET:<bookingId>`). The vendor scan screen calls `/tickets/check-in`, which sets `checked_in_at` once. **This is real and supported.**

---

## 3. Findings by module

### A. Near Shop
| # | Finding | Severity |
|---|---|---|
| S1 | Location discovery works: `/shops?lat&lng&radiusKm` returns real `distance_km`, nearest first. | ✅ |
| S2 | Products are always fetched by `shop_id`, and the backend rejects items from another shop (`Some items are not sold by this shop`). Shop ownership is correct. | ✅ |
| S3 | **Multi-shop cart is supported but not atomic.** `checkout_screen.dart:209` splits the cart into one order per shop, one after another. If shop 2 fails, shop 1's order stays placed. The UI reports it ("Placed: …"), but this is a partial checkout. | Medium |
| S4 | `checkout_screen.dart:211` uses `item.shop!`. A cart item added without a shop would crash checkout. | Low |
| S5 | Product **category, brand, variants, stock quantity and reorder threshold exist only on the vendor's phone** (`vendor_sync.dart:485-499`). The customer app never sees them, and they are lost on reinstall. | High |
| S6 | The vendor app manages **one shop per account** (`shopId`), but the backend allows 10. | Info |
| S7 | Shop orders are created as `confirmed` (the database default), so the vendor's "Accept / Reject" step is skipped. | Medium |
| S8 | `shop_listing_screen.dart` (1,508 lines) is **never opened from anywhere** (dead code). | Cleanup |

### B. Service
| # | Finding | Severity |
|---|---|---|
| V1 | **Service bookings are auto-confirmed.** `POST /bookings` never sets `status`, so it defaults to `confirmed`. The vendor's "Confirm" move only accepts `pending` (`orders.js:80`), so the vendor can never confirm, and the customer sees "Booking confirmed" before the provider has agreed. | **High** |
| V2 | Service **working hours, availability slots, pricing type, location type, inclusions/exclusions** live only on the vendor phone. Inclusions are folded into the description text. The customer app can't show real hours or slots, and booking accepts any time ≥30 min ahead. | High |
| V3 | `app_services` has **no address or map point**. Customer "Directions" is correctly disabled, but providers can never show a real address. | Medium |
| V4 | The customer app never calls `GET /services/:id`, so details come from the list row. That works today but will miss any future detail-only fields. | Low |
| V5 | "Contact" (call) and "Book" are separate actions in `service_details_screen.dart`, and missing data is shown honestly. | ✅ |
| V6 | Reschedule exists in the vendor UI (`vendor_appointment_reschedule_screen.dart`), but **there is no reschedule endpoint**. Check whether it only changes local state. | Medium |

### C. Events (main focus)
| # | Finding | Severity |
|---|---|---|
| E1 | **"Save draft" publishes the event live.** `vendor_create_event_screen.dart:272-288` builds a `draft` event, `saveEvent` sends `isActive = status != cancelled` (= true), and the success message says "is live". There is no real draft state on the server. | **High** |
| E2 | **The event goes live before tickets and dates are set.** Ticket types and dates are separate later screens. Customers can see and book a multi-day or tour event at the base price before its sessions and tickets exist. | **High** |
| E3 | **Tours are built twice.** `features/tours/*` (`VendorTourStore`) is a **phone-only** tour system (SharedPreferences, "nothing is synced to the server or the Passwala customer app"), separate from server events with `event_type = 'tour'`. Customers can never see these tours. | **High** |
| E4 | **Ticket seats aren't per session.** `app_event_tickets` belongs to the event, so "VIP" on Day 1 and Day 2 share one seat pool. Session-specific availability and "valid for one day / whole event" can't be shown. | High |
| E5 | **Ongoing multi-day events disappear.** The vendor dates sync sets `app_events.starts_at` to the first date, and `GET /events` filters `starts_at >= now`, so once Day 1 starts the event drops out of the customer list even though Day 2/3 can still be booked. | High |
| E6 | **No Past Events in the customer app.** The backend supports `include_past=true`, but the app never sends it. Event detail (`/events/:id`) also hides past dates. | Medium |
| E7 | The customer `EventModel` **doesn't read `event_type`**, so single, multi-day and tour events all look the same and get the same CTA. | Medium |
| E8 | The event schedule (sessions with title, speaker, stage) is **phone-only** (`VendorEventStore._scheduleItems`). | Medium |
| E9 | Ticket **sale start/end and per-customer limit** are entered in the vendor UI but never sent to the server. | Medium |
| E10 | **The vendor attendees list is always empty.** `VendorAttendeeStore` is never filled, although event bookings and real check-ins exist on the server. | Medium |
| E11 | Vendor `/orders` **doesn't return `ticket_name`, `event_date_id` or `checked_in_at`**, so the vendor can't see which ticket type or session was bought, or who has entered. | Medium |
| E12 | Event bookings default to `confirmed` (correct for tickets) and allow `cash` ("pay at venue"). Confirm this is intended. | Decision |
| E13 | **Three overlapping Events home screens:** `events_screen.dart` (opened from Home), `events_home_screen.dart` (from Discover/Search) and `event_listing_screen.dart`. None has Featured, Trending, Near You, Multi-day, Tours or Past sections. | High (UX) |
| E14 | No event map point, booking deadline, terms or cancellation policy. Customer cancellation is allowed any time before start. | Medium |
| E15 | QR e-ticket + vendor scan/check-in are **real and working.** | ✅ |

### D. Home screens
| # | Finding |
|---|---|
| H1 | Customer home (`home_screen.dart:51`) lists Near Shops, Services, (Rider), …, **Events last**, and the live "popular" strip loads **only shops and services**, never events. |
| H2 | The vendor dashboard already switches by `vendor_type` (`vendor_main_dashboard_screen.dart:317+`, `vendor_tab_router.dart`), which matches spec §20. Needs a content review, not a rebuild. |

---

## 4. Spec items that cannot be honest with today's data

Under the spec's "no fake data" rule, these must stay hidden until real data exists:

- **Featured events / shops / services.** There is no `is_featured` flag. Needs a column, plus an admin toggle.
- **Trending events.** Could be derived from real booking counts. Needs an aggregate endpoint.
- **Event status "Booking closed".** There is no booking deadline column.
- **Event status "Cancelled" vs "unpublished".** Both are `is_active = false` today.
- **Shop opening status.** `opens_at`/`closes_at` exist, so "Open now / Closed" **can** be shown when both are set. ✅
- **Product variants and stock counts.** No columns.
- **Service time slots.** No availability data on the server.

---

## 5. Proposed plan

### Phase 1 — UI / app work, **no backend or schema change** (can start now)
1. **Customer Home**: Events first, as a large featured-style banner from the real next upcoming events. Then the Near Shop and Service blocks. Add an "Events near you" strip (by city).
2. **Merge the three Events home screens into one** (keep `events_home_screen.dart`; point Home and Explore to it; retire `events_screen.dart` after checking nothing else depends on it). Sections from real data only: Upcoming, This week, Near you (city), Single-day / Multi-day / Tours (by `event_type`), Categories, Recently added (`created_at`), Past (`include_past=true`).
3. **Event details**: read `event_type`; CTA by type (Book Tickets / Select Date / Select Departure); disable booking for past or sold-out events; date chips show venue/city per date; tour layout.
4. **My Events** (`event_passes_screen.dart` already has Upcoming/Past): add a Cancelled tab, booking ID, ticket type and session.
5. **Vendor create-event**: turn it into the 7-step wizard (Type → Basics → Schedule → Location → Tickets → Extra info → Preview & Publish). It still uses today's endpoints, but publishes **once at the end**, so E1/E2 stop happening (nothing reaches the server until Publish). "Save draft" stays on the phone until the server supports drafts, and is labelled that way.
6. **Vendor Tours**: hide the phone-only Tours module and route "Create tour" into the event wizard with `event_type = tour` (no data loss: keep the local data readable until migrated).
7. Remove dead `shop_listing_screen.dart` after one more reference check.

### Phase 2 — backend code fixes, **no schema change** (need your OK)
- V1/S7: create service bookings (and optionally shop orders) as `pending`, so the vendor's Accept/Reject works and the customer sees "Waiting for provider".
- E5: list events by `coalesce(ends_at, starts_at) >= now` so ongoing multi-day events stay visible; add a `status=past` filter.
- E11: add `ticket_name, event_date_id, checked_in_at` to the vendor orders select; fill the Attendees screen from it (E10).
- Trending: an endpoint that ranks upcoming events by real booking count.
- V6: a reschedule endpoint (vendor proposes a new time, customer is notified).

### Phase 3 — schema additions (need your approval; additive, `add column if not exists`, nothing dropped)
- `app_events`: `status` (draft/published/cancelled), `booking_opens_at`, `booking_closes_at`, `terms`, `cancellation_policy`, `instructions`, `latitude`, `longitude`, `is_featured`; tour fields `start_location`, `destination`, `returns_at`, `itinerary jsonb`, `inclusions`, `exclusions`.
- `app_event_tickets`: `event_date_id` (nullable: null = valid for whole event), `sale_starts_at`, `sale_ends_at`, `per_customer_limit`.
- `app_event_dates`: `title` (session name).
- `app_services`: `address`, `latitude`, `longitude`, `working_hours jsonb`, `price_max`, `pricing_type`, `inclusions`, `exclusions`.
- `app_products`: `category`, `stock_qty` (with atomic decrement on order), optional `variants jsonb`.
- `app_shops`: `logo_url` (keep `image_url` as cover), `is_featured`.

---

## 7. Done — Phase 1 + Phase 2 (22 Dec 2026)

**Backend (no schema change)**
- Shop orders and service bookings are created as `pending`; the vendor accepts or declines them. Event tickets stay `confirmed`. Customer notifications say "Order sent to shop" or "Booking request sent". (V1, S7)
- `GET /events`: ongoing multi-day events stay listed. New `when=upcoming|past|all`, `type=`, `sort=recent` params; `include_past=true` still works. (E5, E6)
- New `GET /events/trending`: ranked by tickets booked in the last 30 days; empty when there are none.
- `GET /events/:id` adds `all_dates` (past dates included, for display only).
- Vendor `/orders` returns `ticket_name`, `event_date`, `checked_in_at`, `event_type`. It falls back to the old columns on a database that hasn't run the ticket migrations. (E11)
- New vendor `PATCH /orders/:id/reschedule` (service bookings only; customer is notified). (V6)
- Vendor events accept `organizerName` / `organizerContact` (before, these were silently dropped).
- Tests: customer 178/178, vendor 243/243 (22 new).

**Customer app**
- One Events hub (`events_home_screen.dart`). `events_screen.dart` and the dead `shop_listing_screen.dart` were removed. Sections: Don't miss (carousel), format tabs (All / Single-day / Multi-day / Tours), Trending, Near you, This week, Categories, Upcoming, Tours & trips, Multi-day festivals, Recently added, Past events. Empty sections are hidden.
- Home: Events is first in the service grid, and a live Events spotlight (big banner + poster rail) replaces the placeholder "Explore Now" banner.
- Event details: large poster, type and status pills, dates/departures list, ticket types with real seats left, sticky CTA by type (Book tickets / Select date / Choose departure / Book tour). The CTA is disabled for past, sold-out or closed events.
- My Tickets: the real ticket type, the booked session date, booking ID, Confirmed / Entry used / Attended / Cancelled status, and the poster.
- Service bookings now show "Awaiting provider", and My Bookings shows "Awaiting confirmation" / "Waiting for shop" for pending bookings.
- New `widgets/event_cards.dart` and `test/events_hub_test.dart`.

**Vendor app**
- Create event is now a 7-step wizard: Type → Basics → Schedule → Location → Tickets → Extra info → Preview & Publish. Publishing creates the event hidden, saves its type, dates and ticket types, then switches it on; if any step fails it is removed again. "Save draft" keeps the form on the phone only. (E1, E2)
- Tour, itinerary, inclusions/exclusions, terms and cancellation policy are saved into the event description until Phase 3 adds columns for them.
- The Tours tile now opens the wizard as a tour event. The old phone-only tours are still reachable under "Old tours on this phone" (only shown when there are any). (E3)
- Attendees are filled from real ticket bookings; check-in goes through the server (same as a QR scan). (E10)
- Ticket orders show the real ticket type and session.
- Reschedule saves on the server.

**Known pre-existing test failures (unchanged):** 10 customer widget tests in `auth_profile_test`, `customer_fixes_test`, `location_test` and `location_suggest_test`. They fail the same way on the code before these changes.

## 8. Done — Phase 3 (events) + online ticket payment (22 Dec 2026)

**Decisions:** Phase 3 approved for event fields only. Paid event tickets are paid online with Passwala Pay, topped up through Passwala's own UPI gateway (no third-party gateway, no pay-at-venue).

**Database** (`database/main_database.sql`, section `2026-12-22_event_fields.sql`, additive): `app_events` gets these columns:
- `status` (draft/published/cancelled)
- `booking_opens_at`, `booking_closes_at`
- `terms`, `cancellation_policy`, `instructions`, `age_guidance`, `venue_address`
- `latitude`, `longitude`, `is_featured`, `cancelled_at`
- tour fields: `start_location`, `destination`, `returns_at`, `itinerary`, `inclusions`, `exclusions`

Run it with `node database/apply.mjs main` **before deploying the new backends**.

**Backend**
- Vendor events: accept the new fields; draft → published, refused while a multi-day event or tour has no dates.
- New `POST /events/:id/cancel`: cancels every open ticket, refunds Passwala Pay and notifies customers. `DELETE` now does the same. A cancelled event cannot be republished.
- Customer bookings: the booking window is enforced; paid tickets must use `paymentMethod: wallet`.

**Apps**
- Customer:
  - Event page shows tour details, good to know, cancellation policy, terms, the booking deadline and a map pin.
  - New statuses: Cancelled / Booking closed / Booking opens on a date.
  - Paying for a ticket checks the wallet; if it is short, the customer is offered "Add ₹X" (the existing UPI top-up sheet, pre-filled), then the ticket is paid.
- Vendor:
  - The wizard saves real fields, plus an optional booking window and a map pin.
  - Publishing is draft → published.
  - Edit-screen "Cancelled" and "Remove" warn that tickets will be cancelled and refunded.

**Tests:** customer backend 184/184, vendor backend 255/255, vendor app 151 pass, customer app: the same 10 pre-existing failures only.

## 9. Done — the rest of Phase 3 (22 Dec 2026, approved "kar")

**Database** (`database/main_database.sql`, section `2026-12-22_stock_services_date_seats.sql`, additive):
- `app_products`:
  - new columns `stock_qty` (null = not counted), `reorder_level`, `category`, `brand`
  - `app_take_product_stock(uuid[], int[])`: takes stock for every line of an order or none
  - `app_return_product_stock(booking)`: gives stock back on cancel
- `app_services`: `address`, `latitude`/`longitude`, `working_hours` (jsonb, India time), `pricing_type`, `price_max`, `service_location`, `inclusions`, `exclusions`.
- `app_event_tickets`: `event_date_id` (seats for one date) and `valid_for` (`date` / `all` = pass for all dates).

**Backend**
- Customer:
  - Shop orders take stock and fail cleanly when it runs out ("Toor Dal does not have enough stock left").
  - Service bookings must fall inside the working hours, and need no address when the service is done at the provider's place.
  - Event tickets check their date; a pass needs no date.
- Vendor and admin cancellations return stock.
- Vendor API accepts all the new fields. A ticket type with sales cannot move to another date.
- Admin panel: Events now has a **Featured** switch and a Status column. Showing a draft or cancelled event is refused.

**Apps**
- Vendor:
  - Product stock, category, brand and reorder level are saved on the server, and the server's count wins after orders.
  - Service pricing type, where it happens, included/not included, the business address and **working hours** are saved online. The availability screen now saves to every service.
  - Wizard: "Separate seats for each date/departure" (on by default) and "Pass valid for all dates" per ticket.
  - The ticket card shows which date each type is for.
- Customer:
  - Product cards show "Only N left", quantity is capped at the stock, and sold-out products are unavailable. The shop's real categories are used as filter chips.
  - Service page shows the price range, where it happens, included/not included, a map pin and working hours. The booking screen shows the hours and blocks times outside them.
  - Event booking shows only the tickets for the chosen date and hides the date picker for a pass. The event page groups tickets by date.

**Tests:** customer backend 192/192, vendor backend 269/269, admin backend 197/197, vendor app 151 pass, customer app: the same 10 pre-existing failures only (+ `test/phase3_models_test.dart`).

**Not done:** product variants (sizes/colours with their own price) are not built; the vendor's local variants stay on the phone. Two admin tests that expected a new order to be completable without being accepted were updated for the Phase 2 "pending first" rule.

## 6. Decisions needed from you
1. Can I start **Phase 1** (app-only)?
2. Do you approve **Phase 2** backend changes, especially making service bookings `pending` until the vendor confirms?
3. Which **Phase 3** schema additions do you want? (Events first is recommended.)
4. Should event tickets keep allowing **cash / pay at venue**?
5. Can the phone-only vendor **Tours** module be retired in favour of tour-type events?
