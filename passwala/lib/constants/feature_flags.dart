class FeatureFlags {
  /// Rides (Bike, Auto, Car) are hidden for now. The code is all still here:
  /// set this to true to bring the Rider tile, ride card and booking back.
  static const bool showRider = false;

  /// Buying (cart, checkout, "Add to Cart") is hidden: Near Shops only shows
  /// which shops are near and what products they have. A test can switch it on.
  static bool showBuying = false;

  static const bool showRides = false;
  static const bool showCommunity = false;
  static const bool showMovies = false;

  /// "Become a Partner" and the partner dashboard preview in Settings are
  /// hidden: businesses use the Passwala Business app. The screens stay.
  static const bool showPartner = false;

  /// Google login: the server verifies Google's idToken (POST /auth/google).
  /// Needs GOOGLE_CLIENT_ID set on the server.
  static const bool showGoogleLogin = true;
}
