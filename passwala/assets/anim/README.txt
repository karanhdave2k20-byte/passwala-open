PASSWALA ANIMATION FILES
========================
Put Lottie files here (.json, or .lottie) with exactly these names.
When a file is here the app plays it; when it is missing the app shows its
own built-in animation. No code change is needed.

Where to get them (check each file's licence, keep any required credit):
  LottieFiles  - splash, login, delivery, add_to_cart, success (free ones)
  Lordicon     - the nav_* icons (animated icons, export as Lottie JSON)
  Storyset     - the empty_* pictures
  Icons8       - 3D pictures (PNG/WebP go in assets/images instead)

Names the CUSTOMER app looks for:
  splash.json          app start
  login.json           sign in screen picture
  add_to_cart.json     plays when a product is added to the cart
  order_success.json   order / booking placed
  delivery.json        order tracking
  location_pin.json    "You are here" card in Near Shops
  mascot.json          the Passwala mascot (empty screens, onboarding)
  empty_state.json     any empty list
  empty_cart.json      empty cart
  empty_search.json    search with no result
  support.json         Help and support screen
  nav_home.json  nav_explore.json  nav_bookings.json  nav_profile.json

Names the VENDOR app looks for:
  splash.json  login.json  mascot.json  empty_state.json
  dashboard.json       top of the dashboard
  nav_home.json  nav_business.json  nav_activity.json  nav_profile.json

Not supported on purpose:
  .riv (Rive)  - the new Rive package needs native build changes
  .glb         - real-time 3D needs a web view and Android changes
