import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/utils/color_palette.dart';

/// Central theme system for the Halkhata app
/// Contains design tokens extracted from Tailwind design (code.html)
class AppTheme {
  // ============================================================================
  // Colors
  // ============================================================================

  /// Brand yellow - CTA buttons, accents, decorative bars
  static const Color primaryYellow = ColorPalette.appBarStart;

  /// Primary hover state (#E6B32F)
  static const Color primaryHover = Color(0xFFE6B32F);

  /// Secondary blue (#1A56DB) - Helpline button border
  static const Color secondaryBlue = Color(0xFF1A56DB);

  /// Background colors
  static const Color backgroundWhite = Colors.white;
  static const Color backgroundGray = ColorPalette.gray100;
  static const Color backgroundLight = Color(0xFFF8F9FA);

  /// Text colors
  static const Color textPrimary = ColorPalette.gray900;
  static const Color textSecondary = ColorPalette.gray500;
  static const Color textLight = Color(0xFF111827);

  /// Error colors
  static const Color errorLight = Color(0xFFDC2626);

  /// Border colors
  static const Color borderGray = ColorPalette.gray200;

  /// Gray scale colors
  static const Color gray300 = ColorPalette.gray300;
  static const Color gray400 = ColorPalette.gray400;
  static const Color gray500 = ColorPalette.gray500;

  /// Utility colors
  static const Color successGreen = Color(0xFF10B981); // emerald-500
  static const Color yellow50 = ColorPalette.yellow50;
  static const Color yellow100 = Color(0xFFFEF3C7);

  // ============================================================================
  // Typography (Noto Sans Bengali, as Hishabee)
  // ============================================================================

  /// Title style: 20px, weight 700 (bold), line-height 1.3
  static TextStyle get titleBold => GoogleFonts.notoSansBengali(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.3,
        color: textPrimary,
      );

  /// Body style: 16px, weight 400 (regular)
  static TextStyle get bodyRegular => GoogleFonts.notoSansBengali(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: textPrimary,
      );

  /// Label medium: 14px, weight 500
  static TextStyle get labelMedium => GoogleFonts.notoSansBengali(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: textSecondary,
      );

  /// Label semibold: 14px, weight 600
  static TextStyle get labelSemibold => GoogleFonts.notoSansBengali(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: textPrimary,
      );

  /// Button style: 16px, weight 600 (semibold)
  static TextStyle get buttonSemibold => GoogleFonts.notoSansBengali(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: textPrimary,
      );

  /// Small text: 12px, weight 400
  static TextStyle get smallRegular => GoogleFonts.notoSansBengali(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: textSecondary,
      );

  // ============================================================================
  // Spacing (Tailwind → Flutter)
  // ============================================================================

  static const double spacingXs = 4.0;   // gap-1
  static const double spacingSm = 6.0;   // gap-1.5
  static const double spacingMd = 8.0;   // gap-2
  static const double spacingLg = 12.0;  // gap-3
  static const double spacingXl = 16.0;  // gap-4
  static const double spacing2xl = 24.0; // px-6
  static const double spacing3xl = 32.0; // pt-8

  /// Input vertical padding (py-3.5 = 14px)
  static const double spacingInput = 14.0;

  // ============================================================================
  // Border Radius
  // ============================================================================

  static const double radiusSm = 8.0;    // rounded-md
  static const double radiusMd = 12.0;   // rounded-lg
  static const double radiusLg = 16.0;   // rounded-2xl
  static const double radiusFull = 9999; // rounded-full

  // ============================================================================
  // Shadows
  // ============================================================================

  /// Soft shadow (Tailwind shadow-soft)
  static const List<BoxShadow> softShadow = [
    BoxShadow(
      offset: Offset(0, 4),
      blurRadius: 6,
      spreadRadius: -1,
      color: Color.fromRGBO(0, 0, 0, 0.05),
    ),
    BoxShadow(
      offset: Offset(0, 2),
      blurRadius: 4,
      spreadRadius: -1,
      color: Color.fromRGBO(0, 0, 0, 0.03),
    ),
  ];


  // ============================================================================
  // App-wide theme (F2)
  // ============================================================================

  /// Status bar: brand yellow with dark icons, on every screen.
  static const SystemUiOverlayStyle statusBarStyle = SystemUiOverlayStyle(
    statusBarColor: ColorPalette.statusBar,
    statusBarIconBrightness: Brightness.dark, // Android
    statusBarBrightness: Brightness.light, // iOS: dark icons
    systemNavigationBarColor: Color(0xFF000000),
    systemNavigationBarIconBrightness: Brightness.light,
  );

  static ThemeData light() {
    const primary = ColorPalette.primary;
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        primary: primary,
        error: ColorPalette.danger,
        surface: ColorPalette.surface,
      ),
    );
    final textTheme = _capWeights(
      GoogleFonts.notoSansBengaliTextTheme(base.textTheme),
    ).apply(
      bodyColor: textPrimary,
      displayColor: textPrimary,
    );

    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(HkRadius.button),
    );
    const buttonSize = Size(64, HkSize.button);
    final buttonText = HkText.button;

    OutlineInputBorder outline(Color c) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(HkRadius.button),
          borderSide: BorderSide(color: c, width: 1),
        );

    return base.copyWith(
      scaffoldBackgroundColor: ColorPalette.canvas,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: HkSize.appBar,
        // Flat fallback; HkAppBar (F3) draws ColorPalette.appBarGradient.
        backgroundColor: ColorPalette.appBarStart,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: statusBarStyle,
        titleTextStyle: HkText.title,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: buttonSize,
          shape: buttonShape,
          backgroundColor: primary,
          foregroundColor: Colors.white,
          textStyle: buttonText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonSize,
          shape: buttonShape,
          backgroundColor: primary,
          foregroundColor: Colors.white,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonSize,
          shape: buttonShape,
          foregroundColor: primary,
          side: const BorderSide(color: primary, width: 1),
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(textStyle: buttonText),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ColorPalette.surface,
        border: outline(ColorPalette.gray300),
        enabledBorder: outline(ColorPalette.gray300),
        focusedBorder: outline(primary),
        errorBorder: outline(ColorPalette.danger),
        focusedErrorBorder: outline(ColorPalette.danger),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HkRadius.chip),
        ),
        labelStyle: GoogleFonts.notoSansBengali(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: ColorPalette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 1,
        shadowColor: const Color(0x14000000),
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HkRadius.card),
        ),
      ),
      // Floating by default so snackbars do not sit on bottom bars.
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Caps theme weights at 600 (no 700-800 in labels/buttons).
  static TextTheme _capWeights(TextTheme t) {
    TextStyle? cap(TextStyle? s) {
      final w = s?.fontWeight;
      if (w == null || w.value <= 600) return s;
      return s!.copyWith(fontWeight: FontWeight.w600);
    }

    return t.copyWith(
      displayLarge: cap(t.displayLarge),
      displayMedium: cap(t.displayMedium),
      displaySmall: cap(t.displaySmall),
      headlineLarge: cap(t.headlineLarge),
      headlineMedium: cap(t.headlineMedium),
      headlineSmall: cap(t.headlineSmall),
      titleLarge: cap(t.titleLarge),
      titleMedium: cap(t.titleMedium),
      titleSmall: cap(t.titleSmall),
      bodyLarge: cap(t.bodyLarge),
      bodyMedium: cap(t.bodyMedium),
      bodySmall: cap(t.bodySmall),
      labelLarge: cap(t.labelLarge),
      labelMedium: cap(t.labelMedium),
      labelSmall: cap(t.labelSmall),
    );
  }

  // ============================================================================
  // Responsive Breakpoints
  // ============================================================================

  /// Tablet/desktop breakpoint (600px)
  static const double tabletBreakpoint = 600.0;

  /// Maximum login container width (400px)
  static const double maxLoginWidth = 400.0;

  // ============================================================================
  // Helper Methods
  // ============================================================================

  /// Check if screen width is tablet/desktop
  static bool isTablet(double width) => width >= tabletBreakpoint;

  /// Get responsive padding based on screen width
  static EdgeInsets getResponsivePadding(double width) {
    return isTablet(width)
        ? const EdgeInsets.all(spacing2xl)
        : const EdgeInsets.symmetric(
            horizontal: spacing2xl,
            vertical: spacing3xl,
          );
  }
}

/// Spacing tokens (dp).
abstract final class HkSpace {
  static const double screenMargin = 8;
  static const double cardPadding = 12;
  static const double gap = 8;
}

/// Corner radius tokens (dp).
abstract final class HkRadius {
  static const double card = 8;
  static const double button = 8;
  static const double chip = 6;
  static const double pill = 999;
}

/// Component size tokens (dp).
abstract final class HkSize {
  static const double appBar = 64;
  static const double homeAppBar = 69;
  static const double button = 48;

  /// Drawn height of a small inline button (e.g. "এডিট করুন"); its tap
  /// area is still [minTap].
  static const double denseButton = 32;
  static const double searchField = 50;
  static const double chip = 30;
  static const double chipTap = 48;
  static const double minTap = 48;

  /// [base] grown for the system font size: [textHeight] is the part of
  /// [base] taken by text (at 1.0x), scaled like 14sp body text. Use it for
  /// boxes that need a fixed height (PageView, grid rows) but hold text.
  static double grow(TextScaler scaler, double base, double textHeight) {
    final k = scaler.scale(14) / 14 - 1;
    return k > 0 ? base + textHeight * k : base;
  }
}

/// Type tokens. Bangla font: Noto Sans Bengali.
abstract final class HkText {
  /// Screen / app-bar title: 20sp bold.
  static TextStyle get title => GoogleFonts.notoSansBengali(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: AppTheme.textPrimary,
      );

  /// Body: 14sp regular.
  static TextStyle get body => GoogleFonts.notoSansBengali(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: AppTheme.textPrimary,
      );

  /// Labels on tiles: 14sp regular.
  static TextStyle get tileLabel => body;

  /// Stats numbers: 16sp regular ([statSmall] 14sp).
  static TextStyle get stat => GoogleFonts.notoSansBengali(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: AppTheme.textPrimary,
      );
  static TextStyle get statSmall => stat.copyWith(fontSize: 14);

  /// Buttons: 14sp semibold (not 700-800).
  static TextStyle get button => GoogleFonts.notoSansBengali(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      );
}
