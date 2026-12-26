# Main (customer) app — redesign report

Status as of 23 Dec 2026. Covers the work from 22–23 Dec (Phases 1–3 plus this pass). Everything is local; nothing has been pushed or built since `f0aa8e3`.

## Done

### Home (customer-first, Events first)
- **Greeting.** Shows "Good morning/afternoon/evening, <first name>" when logged in, else "Welcome to Passwala" (`home_screen.dart` `_greeting`, `_loadName`).
- **Order on the page:**
  1. Festival card
  2. **Events spotlight** (large banner of the next event + poster rail, "View all" → Events hub)
  3. Service tiles (Events first, then Near Shops, Services)
  4. **Shops near you**
  5. **Services near you**
  6. Quick discovery
- **Shops near you / Services near you.** These replace the mixed "Popular Near You" list. Each card shows the photo when the business has one (otherwise orange art), the shop category or provider name, and the distance. A rating shows **only when real reviews exist**; before, the card always showed "★ 0.0".

### Events hub (`events_home_screen.dart`)
- One hub instead of three overlapping screens.
- Sections: Don't miss (featured first), format tabs (Single / Multi-day / Tours), Trending (real bookings), Near you, This week, Categories, Upcoming, Tours & trips, Multi-day festivals, Recently added, Past events.
- Empty sections are hidden.
- No back button: it is a root page, and the bottom bar is always shown.

### Event details / booking / My Tickets
- **Details.** Poster header, type and status pills, dates/departures, tickets grouped by date, tour details, good to know, cancellation policy, terms, booking deadline and map pin. The sticky CTA depends on the event type, and is disabled for past, sold-out, closed or cancelled events.
- **Booking.** Shows only the tickets for the chosen date; a pass skips the date. Paid tickets are paid online with Passwala Pay, with a pre-filled UPI top-up when the balance is short.
- **My Tickets.** Real ticket type, booked session, booking ID, entry status (Confirmed / Entry used / Attended / Cancelled).

### Near Shop
- **"Shop radar" map card** (`widgets/near_radar_map.dart`), replacing the old "within X km" chip card:
  - OpenStreetMap
  - the real distance circle in metres, with a rotating sweep
  - a pulsing "you" dot
  - a pin per shop (grey when closed; the nearest shop shows its name); tap opens the shop
  - a full-screen map you can pan and zoom
  - a segmented 1 / 2 / 5 / 10 km / Any control
- **Products.** "Only N left", quantity capped at stock, sold-out products unavailable, and the shop's real product categories as filter chips.
- Root page: no back button.

### Service
- **Details.** Price range, where the service happens, included/not included, map pin and working hours.
- **Booking.** Shows the hours and blocks times outside them (the server enforces this too).
- Root page: no back button.

### Navigation
- Every reachable page has the same bottom bar; the Search Filters page was the one without it.
- Auth and onboarding pages intentionally have no bar.

### Brand palette
`AppColors` now uses the brand values: text secondary `#777777`, border `#E5E5E5`, soft background `#F8F9FA`. 122 files had these as hard-coded literals (`0xFF6B6B6B`, `0xFFEDEDED`, `0xFFFAFAFA`); they were swapped to the brand values, a value-only change.

## Not done in this pass (honest list)
- **Not every screen redesigned.** Not re-laid-out: profile, settings, wallet, notifications, support, the shop details layout and the checkout layout. They keep their existing designs, now in the brand palette.
- **Animations not built:** splash, 3D onboarding, add-to-cart, a booking-success animation, and Hero poster transitions. The existing ones remain: FadeSlideIn, Pressable, HeartBurst, Lottie/pass_anim, the radar sweep, count-ups (vendor).
- **Buying is hidden.** Near Shop buying (cart/checkout) is still switched off by `FeatureFlags.showBuying = false`. This is your existing product decision; it can be turned on (see FEATURES_REQUIRING_APPROVAL.md).
- **Product variants** are not built: no columns for them.
- **Not checked on a real phone yet.**
