import 'package:flutter/material.dart';

import '../theme/pass_theme.dart';

/// Passwala AQUA design system (customer app).
///
/// Light and airy: every page sits on a soft cream-to-mint gradient (see
/// PageCanvas in widgets/page_canvas.dart), cards are white, main buttons are
/// black, the selected tab or chip glows aqua and banners are peach. Deep teal
/// is the brand colour for links and icons. All text is dark ink.
///
/// Dark mode: every [PassColor] below also has its dark value (warm black to
/// deep teal pages, slate cards, light buttons).
/// Old token names are kept so every screen follows the palette.
/// The same palette is in the vendor app (core/theme/vendor_colors.dart).
class AppColors {
  // ---- AQUA palette
  static const Color navy = PassColor(0xFFFFFFFF, 0xFF18242A);
  static const Color navySoft = PassColor(0xFFFFFFFF, 0xFF18242A);
  static const Color navyLine = PassColor(0xFFD9E6E7, 0xFF2B3B43);
  static const Color violet = PassColor(0xFF6549C8, 0xFFB3A2F5);
  static const Color lime = PassColor(0xFF0A7480, 0xFF5FD3DB);
  static const Color cyan = PassColor(0xFF2A66B8, 0xFF8AB8F5);
  static const Color cloud = PassColor(0xFFF8FBFB, 0xFF1F2D34);

  /// Main buttons: black, white text on top.
  static const Color action = PassColor(0xFF111317, 0xFFEAF3F4);
  static const Color onAction = PassColor(0xFFFFFFFF, 0xFF0E1518);
  /// Solid aqua for the selected tab, chip or step (dark ink on top).
  static const Color glow = PassColor(0xFF63DCE2, 0xFF55CDD4);

  /// The aqua glow of the open tab: light in the middle, bright at the edge.
  static const RadialGradient glowGradient = RadialGradient(
    radius: 1.1,
    colors: [
      PassColor(0xFFD9FAFA, 0xFFD9FAFA),
      PassColor(0xFF6FE0E5, 0xFF6FE0E5),
      PassColor(0xFF35CBD5, 0xFF35CBD5),
    ],
    stops: [0, 0.62, 1],
  );

  /// The page background, top to bottom: cream, then mint.
  static const LinearGradient pageGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      PassColor(0xFFFDEBDC, 0xFF1A1917),
      PassColor(0xFFF7F4EC, 0xFF11191C),
      PassColor(0xFFDDF5EE, 0xFF0B1B1D),
    ],
    stops: [0, 0.45, 1],
  );

  // ---- Brand roles (names kept from the old theme so every screen follows)
  static const Color primary = PassColor(0xFF0A7480, 0xFF5FD3DB);
  static const Color primaryLight = PassColor(0xFF5CCFD6, 0xFF2C7E86);
  static const Color primaryDark = PassColor(0xFF075E66, 0xFF8FE3E8);
  static const Color secondary = cyan;
  /// Pale aqua tint.
  static const Color lightOrange = PassColor(0xFFE1F5F6, 0xFF17383D);
  static const Color violetTint = lightOrange;
  static const Color primaryGradientStart = violetSoft;
  static const Color primaryGradientEnd = violetDeep;

  /// Text and icons on solid aqua (dark ink).
  static const Color onPrimary = PassColor(0xFF0E2023, 0xFF0E2023);
  /// A surface one step above a card: snack bars, neutral buttons, tracks.
  static const Color raised = PassColor(0xFFE9F0F1, 0xFF26363D);
  /// Peach for hero banners and event art (dark text on top).
  static const Color violetSoft = PassColor(0xFFF8DCC6, 0xFF3B2C24);
  static const Color violetDeep = PassColor(0xFFEFC3A0, 0xFF553D2E);
  /// Text/icons placed on the selected colour.
  static const Color onLime = onPrimary;

  // ---- Backgrounds & surfaces
  static const Color background = PassColor(0xFFF9F1E9, 0xFF101A1E);
  static const Color lightBg = cloud;
  static const Color surface = PassColor(0xFFFFFFFF, 0xFF18242A);
  static const Color cardBg = PassColor(0xFFFFFFFF, 0xFF18242A);
  static const Color inputBg = PassColor(0xFFFFFFFF, 0xFF1F2D34);
  static const Color indicatorInactive = PassColor(0xFFCBD5D8, 0xFF3A4A52);

  // ---- Borders & dividers
  static const Color border = PassColor(0xFFE3E9EA, 0xFF2B3B43);
  static const Color borderLight = PassColor(0xFFEDF1F2, 0xFF24333A);
  static const Color borderFocused = primary;

  // ---- Typography
  static const Color textPrimary = PassColor(0xFF14171C, 0xFFEFF5F6);
  static const Color textSecondary = PassColor(0xFF545D6B, 0xFFB0BDC3);
  static const Color textMuted = PassColor(0xFF66707E, 0xFF94A4AB);
  static const Color textLight = PassColor(0xFF14171C, 0xFFEFF5F6);

  // ---- Module accents (Events lead with violet, Shops cyan, Services lime)
  static const Color badgeShop = PassColor(0xFFA8560F, 0xFFF0A868);
  static const Color badgeService = PassColor(0xFF0B7F56, 0xFF5FCB9D);
  static const Color badgeRide = PassColor(0xFF9A5E00, 0xFFE5B25C);
  static const Color badgeChat = PassColor(0xFF2A66B8, 0xFF8AB8F5);
  static const Color badgeShow = PassColor(0xFFB92E63, 0xFFF08DB3);
  static const Color badgeEvent = violet;

  // ---- Utility
  static const Color success = PassColor(0xFF0B7F56, 0xFF5FCB9D);
  static const Color error = PassColor(0xFFC2343C, 0xFFFF8F94);

  // ---- Gradients (use sparingly: hero areas and the main call to action)
  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [violetSoft, violetDeep],
  );
  static const LinearGradient nightGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [PassColor(0xFFD3F4F4, 0xFF17383D), PassColor(0xFFFBE6D6, 0xFF3B2C24)],
  );

  /// The main call to action: black, white text on top.
  static const LinearGradient actionGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [PassColor(0xFF2B2E35, 0xFFFFFFFF), PassColor(0xFF0C0D10, 0xFFD9E6E8)],
  );
}
