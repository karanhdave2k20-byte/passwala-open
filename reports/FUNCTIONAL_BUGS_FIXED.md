# Functional bugs fixed (22–23 Dec 2026)

Each fix was checked with an automated test or by the analyzer; none is claimed from code reading alone.

| # | Bug | Fix | Checked by |
|---|-----|-----|------------|
| 1 | Shop orders and service bookings were auto-confirmed, so the vendor's Accept/Confirm never worked | Now created `pending`; event tickets stay `confirmed` | customer + vendor e2e |
| 2 | Multi-day events disappeared from the list once day 1 started | Listed until the last date ends | customer e2e |
| 3 | The vendor "create event" published the event before its tickets and dates existed | Publishes once, after the draft is complete (wizard) | vendor e2e |
| 4 | Removing or cancelling an event left customers holding tickets for a hidden event | Cancels and refunds every ticket, notifies customers | vendor e2e |
| 5 | Reschedule, attendees and check-in only changed the vendor's phone | Now saved on the server | vendor e2e |
| 6 | The vendor's organizer name and contact were collected but dropped | Saved | vendor e2e |
| 7 | Product stock, service hours and inclusions lived only on the vendor phone | Saved on the server; stock is taken all-or-nothing | customer + vendor e2e |
| 8 | Two people could buy the last piece of a counted product | `app_take_product_stock` locks the rows | customer e2e |
| 9 | Home cards showed "★ 0.0" for businesses with no reviews | A rating is shown only with real reviews | analyzer + code review |
| 10 | Events list "View all" lost the section's title and search text | `EventListingScreen` takes a title and initial query | events hub test |
| 11 | Admin could "show" a vendor's draft or a cancelled event | Refused | admin e2e |

## Test-suite fixes (the apps were fine; the tests were wrong)
- **`auth_profile_test.dart`:** the fake IP could come out as `10.7.7.08`, which is invalid, so the server's rate limiter couldn't key it.
- **`customer_fixes_test.dart`:** the event booking test used the old button text and booked without money. It now tops up the wallet (test sandbox) and taps "Pay … with Passwala Pay". **Passes** against the test server.
- **`location_test.dart`:**
  - The wait loop stopped at the new "1 km" chip before the shops had loaded.
  - The nearest shop's name now also appears on the map label.
  - The map's tile cache folder is mocked.
  - **Passes** against the test server.
- **Admin e2e:** a new order must be accepted before it can be completed (the new rule).

## Found, not fixed
- **Sign-in tests (`auth_profile_test`):**
  - "Sign Up: shows the real number…": at a 360×780 screen size the **Create Account / terms checkbox tap lands on another widget** (Flutter reports the target as obscured). This may be a real overlap on small phones. **Check on a small device.**
  - "Email login…" ends with "a Timer is still pending after the widget tree was disposed". The login screen cancels its own timers in `dispose`, so the pending timer is probably in the test harness. Not resolved.
- **Customer test numbers:**
  - Without the test server: **144 pass**; the 10 that fail are the integration tests that need it.
  - With the test server: **14 / 16** integration tests pass; the 2 sign-in tests above remain.
