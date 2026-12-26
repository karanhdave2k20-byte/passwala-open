# Passwala – UI/UX Upgrade Plan (for approval, no code changed for this yet)

Brand stays: orange #FF6B00 / #FF8A24, white cards, background #F8F9FA, Poppins. Android configuration, APIs, database, login and navigation logic are not touched.

## 1. What I found

| | Main app | Vendor app |
|---|---|---|
| Icons | 1,298 Material icon uses in 145 files | 1,209 in 195 files |
| Animation packages | none | none |
| Chart package | none | none |
| Maps | flutter_map + Google Maps | same |
| Existing motion | page fade, entrance fade/slide, press scale, nav pill, breathing main buttons (done this week) | same |
| Existing charts | none | 5 analytics screens exist (`vendor_sales_analytics`, `_product_`, `_event_`, `_service_performance`, `_overview`), drawn without a chart library |

Data that real charts can use today:
- Vendor: `/dashboard` (orders today, earned today), `/orders` list, wallet transactions, event ticket orders.
- Rider: `stats.days` (trips, earnings and cancelled for the last 7 Indian days), already real.
- A sales-per-day graph for a vendor needs a per-day total. It can be worked out in the app from the orders list, or by a small **read-only** new API (`/dashboard/series`). **You decide** (see questions).

## 2. Packages and assets

| Item | Package | Licence | Size effect | Use |
|---|---|---|---|---|
| Icons | `lucide_icons_flutter` | ISC (free, commercial ok) | about 0.4 MB font | one icon family everywhere |
| Charts | `fl_chart` | MIT | small | vendor and rider graphs |
| Lottie player | `lottie` | MIT | about 0.3 MB | the few animations below |
| Rive | `rive` | MIT | **large (several MB)** | **not recommended** for low-end phones |

Lottie files: each file from LottieFiles has its own licence (many are "Lottie Simple License", free for commercial use, some are not). I will not add any file until its licence page is checked and I send you the file name, link and licence. A safe alternative is animations drawn in Flutter code (no files, no licence question, smaller, faster).

## 3. Plan by area

**A. Icons (both apps)**
- Add one file `AppIcons` that maps every icon used to a Lucide icon. Change screens to use it, starting with the screens people see most: bottom navigation, Home, Explore, Profile, rides, vendor dashboard. The remaining screens follow in later batches.
- Make each Home shortcut, bottom-nav item and Profile row a different icon and a different soft colour tint, so none look alike.

**B. Buttons**
- Primary, secondary, outline, text and icon buttons: one radius (16), one height scale (44/52), clear pressed, disabled and loading states (spinner inside the button, no double taps).
- Already done: gradient primary, press scale, breathing main button.

**C. Motion**
- Keep the page transition and staggered entrance. Add: count-up numbers on vendor totals, animated bars/lines drawing on first view, success check that draws itself, ride-searching pulse ring, tab-bar icon bounce.
- Performance rules: nothing loops in lists, loops stop when the screen is off, `RepaintBoundary` on animated parts, no animation when the phone's "reduce motion" is on.

**D. Lottie (or code-drawn equivalents)**
1. Loading (lists, splash).
2. Empty states (no orders, no bookings, no saved items, no rides).
3. Success (order placed, booking confirmed, ride booked, payment recorded).
4. Order / delivery tracking and "finding a rider".

**E. Vendor dashboard charts (FL Chart, real data only)**
- Sales and orders per day (last 7 / 30 days), earnings line, top products bar, event tickets sold per event, rider: earnings per day bar (data already exists).
- If there is no data, show an empty state, never a made-up chart.

**F. Cards, shadows, spacing**
- One card style (white, radius 20, soft shadow, 16 padding), one section-title style, consistent spacing scale (8/12/16/24).

**G. Bottom navigation**
- Customer: Home / Explore / Bookings / Profile, selected pill with bounce (done). Vendor: same visual language.

## 4. Screens and files (first batch, about 40 files)

Main app: `home_screen`, `explore_screen`, `profile_screen`, `bookings_screen`, `app_bottom_nav`, `passwala_nav_tab`, `ride_hero_card`, `rider_screen`, `rider_trip_screen`, `order_tracking_screen`, `order_confirmation_screen`, `event_booking_screen`, `movie_booking_summary_screen`, `custom_button`, `theme/app_theme`, plus new `widgets/empty_state`, `widgets/success_check`, `constants/app_icons`.

Vendor app: `vendor_main_dashboard_screen`, `vendor_shop_dashboard_screen`, `vendor_event_dashboard_screen`, `vendor_service_dashboard_screen`, `vendor_sales_analytics_screen`, `vendor_analytics_overview_screen`, `vendor_product_performance_screen`, `vendor_event_performance_screen`, `vendor_service_performance_screen`, `rider_home_screen`, `vendor_bottom_navigation`, `primary_button`, `theme/vendor_theme`, plus new `widgets/stat_chart`, `widgets/empty_state`, `core/constants/app_icons`.

`pubspec.yaml` of both apps gets `lucide_icons_flutter`, `fl_chart`, `lottie` (only if approved).

## 5. Order of work and checks

1. Icons + Home/Profile/nav unique look. 2. Buttons and cards. 3. Vendor charts. 4. Empty/success/tracking animations. 5. Remaining screens.
After each step: `flutter analyze`, the existing tests (customer live tests, vendor tests), screenshots of the changed screens checked by me, and a note of anything I could not verify on a phone.

## 6. Questions for you

1. Icons: use Lucide (needs the package) for all screens in batches, or only for the main screens?
2. Lottie: use LottieFiles files after I check each licence, or animations drawn in Flutter code (no files)? I suggest code-drawn for loading/empty/success and a Lottie only if you want a special one.
3. Charts: compute daily totals inside the app from the existing orders list, or add one small read-only API for daily sales? (The second is faster and more exact.)
4. Rive: skip it (recommended for low-end phones)?
5. Should I start with the main app, the vendor app, or both together?
