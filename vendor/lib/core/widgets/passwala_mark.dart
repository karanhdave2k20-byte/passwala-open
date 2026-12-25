import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';

import '../theme/vendor_colors.dart';
import 'shop_mark_glyph.dart';

/// The approved logo gold (same as the app icon).
const _logoGold = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFFF5CC6A), Color(0xFFE8B23E)],
);

/// The Passwala mark (the same P-pin as the customer app), in dark ink on a
/// gold rounded square, like the app icon.
class PasswalaMark extends StatelessWidget {
  final double size;
  final bool shadow;

  /// Dark square with a gold "P" (for coloured backgrounds).
  final bool inverted;

  const PasswalaMark({
    super.key,
    this.size = 56,
    this.shadow = true,
    this.inverted = false,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.28);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: _logoGold,
        borderRadius: radius,
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: size * 0.30,
                  offset: Offset(0, size * 0.10),
                ),
              ]
            : null,
      ),
      padding: EdgeInsets.all(size * 0.15),
      child: ShopMarkGlyph(
        size: size * 0.70,
        color: const Color(0xFF1C1607),
      ),
    );
  }
}

/// "Passwala" word with the orange "Business" pill under or beside it.
class PasswalaWordmark extends StatelessWidget {
  final double fontSize;
  final bool onOrange;
  final bool stacked;

  const PasswalaWordmark({
    super.key,
    this.fontSize = 26,
    this.onOrange = false,
    this.stacked = true,
  });

  @override
  Widget build(BuildContext context) {
    final word = Text(
      'Passwala',
      style: GoogleFonts.poppins(
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        height: 1.05,
        color: onOrange ? VendorColors.primaryText : VendorColors.primaryText,
      ),
    );
    final pill = Container(
      padding: EdgeInsets.symmetric(
        horizontal: fontSize * 0.34,
        vertical: fontSize * 0.08,
      ),
      decoration: BoxDecoration(
        color: onOrange
            ? Colors.white.withValues(alpha: 0.22)
            : VendorColors.lightOrange,
        borderRadius: BorderRadius.circular(fontSize),
      ),
      child: Text(
        'BUSINESS',
        style: GoogleFonts.poppins(
          fontSize: fontSize * 0.36,
          fontWeight: FontWeight.w700,
          letterSpacing: fontSize * 0.08,
          color: onOrange ? VendorColors.primaryText : VendorColors.primaryOrange,
        ),
      ),
    );
    return stacked
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              word,
              SizedBox(height: fontSize * 0.22),
              pill,
            ],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              word,
              SizedBox(width: fontSize * 0.3),
              pill,
            ],
          );
  }
}
