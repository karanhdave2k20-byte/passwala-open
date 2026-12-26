import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../widgets/motion.dart';
import 'vendor_colors.dart';

class VendorTheme {
  /// The theme for the current mode (light or dark, see PassTheme).
  static ThemeData get lightTheme {
    final baseTextTheme = PassTheme.dark
        ? Typography.material2021().white
        : Typography.material2021().black;
    final jakartaTextTheme = GoogleFonts.poppinsTextTheme(baseTextTheme);
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: VendorColors.border),
    );

    return ThemeData(
      useMaterial3: true,
      pageTransitionsTheme: passwalaPageTransitionsTheme,
      splashFactory: InkSparkle.splashFactory,
      // Poppins everywhere, also where a widget sets no font of its own.
      fontFamily: GoogleFonts.poppins().fontFamily,
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: VendorColors.action,
          foregroundColor: VendorColors.onAction,
          elevation: 0,
          shadowColor: const Color(0x14000000),
          textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ).copyWith(backgroundBuilder: passwalaButtonShine),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: VendorColors.action,
          foregroundColor: VendorColors.onAction,
          elevation: 0,
          shadowColor: const Color(0x14000000),
          textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ).copyWith(backgroundBuilder: passwalaButtonShine),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: VendorColors.primaryOrange,
          side: const BorderSide(color: VendorColors.primaryOrange),
          textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: VendorColors.primaryOrange,
          textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: VendorColors.white,
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: const BorderSide(
            color: VendorColors.primaryOrange,
            width: 1.5,
          ),
        ),
        labelStyle: GoogleFonts.poppins(color: VendorColors.secondaryText),
        hintStyle: GoogleFonts.poppins(color: VendorColors.tertiaryText),
        floatingLabelStyle: GoogleFonts.poppins(
          color: VendorColors.primaryOrange,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(VendorColors.onAction),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? VendorColors.primaryOrange
              : const Color(0xFFB9C4C8),
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        checkColor: WidgetStateProperty.all(VendorColors.onAction),
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? VendorColors.primaryOrange
              : null,
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? VendorColors.primaryOrange
              : VendorColors.tertiaryText,
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: VendorColors.primaryOrange,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: VendorColors.action,
        foregroundColor: VendorColors.onAction,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: VendorColors.action,
        contentTextStyle: GoogleFonts.poppins(color: VendorColors.onAction),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      brightness: PassTheme.dark ? Brightness.dark : Brightness.light,
      primaryColor: VendorColors.primaryOrange,
      scaffoldBackgroundColor: Colors.transparent,
      colorScheme: ColorScheme(
        brightness: PassTheme.dark ? Brightness.dark : Brightness.light,
        onError: VendorColors.onAction,
        primary: VendorColors.primaryOrange,
        secondary: VendorColors.secondaryOrange,
        surface: VendorColors.white,
        error: Color(0xFFC2343C),
        onPrimary: VendorColors.onAction,
        onSecondary: VendorColors.onAction,
        onSurface: VendorColors.primaryText,
      ),
      textTheme: jakartaTextTheme.copyWith(
        displayLarge: GoogleFonts.poppins(
          fontSize: 32,
          fontWeight: FontWeight.w800,
          color: VendorColors.primaryText,
          letterSpacing: -0.8,
          height: 1.2,
        ),
        displayMedium: GoogleFonts.poppins(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          color: VendorColors.primaryText,
          letterSpacing: -0.6,
          height: 1.25,
        ),
        headlineLarge: GoogleFonts.poppins(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: VendorColors.primaryText,
          letterSpacing: -0.5,
          height: 1.3,
        ),
        headlineMedium: GoogleFonts.poppins(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: VendorColors.primaryText,
          letterSpacing: -0.4,
          height: 1.35,
        ),
        titleLarge: GoogleFonts.poppins(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: VendorColors.primaryText,
          letterSpacing: -0.3,
        ),
        titleMedium: GoogleFonts.poppins(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: VendorColors.primaryText,
          letterSpacing: -0.2,
        ),
        titleSmall: GoogleFonts.poppins(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: VendorColors.primaryText,
        ),
        bodyLarge: GoogleFonts.poppins(
          fontSize: 15,
          fontWeight: FontWeight.w400,
          color: VendorColors.primaryText,
          height: 1.5,
        ),
        bodyMedium: GoogleFonts.poppins(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: VendorColors.secondaryText,
          height: 1.5,
        ),
        bodySmall: GoogleFonts.poppins(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: VendorColors.secondaryText,
          height: 1.4,
        ),
        labelLarge: GoogleFonts.poppins(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: VendorColors.primaryText,
          letterSpacing: 0.1,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: VendorColors.primaryText,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        systemOverlayStyle: PassTheme.bars,
        titleTextStyle: GoogleFonts.poppins(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: VendorColors.primaryText,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: VendorColors.cardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: VendorColors.border, width: 1),
        ),
      ),
      tabBarTheme: const TabBarThemeData(dividerColor: VendorColors.border),
      dividerTheme: const DividerThemeData(
        color: VendorColors.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      // ---- Shared look (same in the customer and vendor apps): cream-to-mint page,
      // quiet borders, rounded 16 px cards, black actions (Passwala AQUA).
      chipTheme: ChipThemeData(
        backgroundColor: VendorColors.cardBg,
        selectedColor: VendorColors.glow,
        side: const BorderSide(color: VendorColors.border),
        shape: const StadiumBorder(),
        labelStyle: GoogleFonts.poppins(fontSize: 12.5, fontWeight: FontWeight.w600, color: VendorColors.primaryText),
        secondaryLabelStyle: GoogleFonts.poppins(fontSize: 12.5, fontWeight: FontWeight.w700, color: VendorColors.onPrimary),
        checkmarkColor: VendorColors.primaryOrange,
        // The fill and border show the choice; a tick would squeeze the label.
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 6),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: VendorColors.cardBg,
        surfaceTintColor: Colors.transparent,
        showDragHandle: false,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: VendorColors.cardBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: GoogleFonts.poppins(fontSize: 17, fontWeight: FontWeight.w700, color: VendorColors.primaryText),
      ),
    );
  }
}

/// The Passwala button look: a soft shine on the top and a little shade at the
/// bottom, over any button colour. Used by every elevated and filled button.
Widget passwalaButtonShine(BuildContext context, Set<WidgetState> states, Widget? child) {
  if (states.contains(WidgetState.disabled)) return child ?? const SizedBox.shrink();
  return DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(states.contains(WidgetState.pressed) ? 0x08FFFFFF : 0x1FFFFFFF),
          const Color(0x00FFFFFF),
          const Color(0x12000000),
        ],
        stops: const [0, 0.5, 1],
      ),
    ),
    child: child,
  );
}
