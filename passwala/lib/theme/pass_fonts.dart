import 'package:flutter/material.dart';

/// The app font. Poppins ships with the app (see pubspec.yaml), so a style is
/// a plain [TextStyle]: nothing is looked up or loaded while a page is built,
/// which the google_fonts package did for every single text.
/// The names match that package, so screens read the same.
class GoogleFonts {
  static const family = 'Poppins';

  static TextStyle poppins({
    TextStyle? textStyle,
    Color? color,
    Color? backgroundColor,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? wordSpacing,
    double? height,
    TextDecoration? decoration,
    Color? decorationColor,
    double? decorationThickness,
    List<Shadow>? shadows,
    List<FontFeature>? fontFeatures,
  }) {
    final style = TextStyle(
      fontFamily: family,
      color: color,
      backgroundColor: backgroundColor,
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontStyle: fontStyle,
      letterSpacing: letterSpacing,
      wordSpacing: wordSpacing,
      height: height,
      decoration: decoration,
      decorationColor: decorationColor,
      decorationThickness: decorationThickness,
      shadows: shadows,
      fontFeatures: fontFeatures,
    );
    return textStyle == null ? style : textStyle.merge(style);
  }

  static TextTheme poppinsTextTheme([TextTheme? base]) =>
      (base ?? ThemeData.light().textTheme).apply(fontFamily: family);
}
