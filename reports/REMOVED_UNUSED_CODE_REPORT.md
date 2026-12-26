# Removed unused code

Removed only when the analyzer showed nothing used it, and the analyzer and tests passed afterwards.

## Removed
| File | What | Why |
|------|------|-----|
| `passwala/lib/screens/events_screen.dart` | whole screen | Duplicate Events home; replaced by the Events hub (22 Dec) |
| `passwala/lib/screens/shop_listing_screen.dart` | whole screen (1,508 lines) | Never opened from anywhere (22 Dec) |
| `explore_screen.dart` | `_exploreCategories`, `_popularSearchKeywords`, `_onKeywordSelected`, `_buildCategoryRow`, `_showInfoSheet`, and the imports `book_show_screen`, `communicate_screen`, `rides_screen` | All unreferenced; they had been hidden by `// ignore_for_file: unused_field, unused_element` |
| `nearby_shops_screen.dart` | `_StorefrontIllustrationPainter` | Never drawn (hidden by `ignore_for_file`) |
| `shopping_cart_screen.dart` | `_CartEmptyIllustrationPainter` | Never drawn (hidden by `ignore_for_file`) |
| `home_screen.dart` | old combined "Popular Near You" section and its `_livePopular` field | Replaced by separate shop and service rails |
| `event_details_screen.dart` | old layout methods | Replaced by the new layout |
| `events_home_screen.dart`, `nearby_shops_screen.dart` | `PageBack` import | Back button removed from root pages |

The three `// ignore_for_file` lines that were hiding dead code were removed. The analyzer now reports **no issues** in either app.

## Kept on purpose
- **Rides / Rider, Movies, Community** screens: switched off by `FeatureFlags`, not deleted. These are business features and need your decision (see FEATURES_REQUIRING_APPROVAL.md).
- **Vendor `features/tours/`** (phone-only tours): kept readable for vendors who saved tours there.
- **Assets:** none deleted (see EXISTING_ASSETS_REUSE_REPORT.md).
- **Dependencies:** not removed in this pass. Removing a package safely needs a full build to confirm, and I didn't build without your permission.
