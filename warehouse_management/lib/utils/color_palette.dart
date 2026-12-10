import 'package:flutter/material.dart';

mixin ColorPalette {
  // ==========================================================================
  // Halkhata design tokens (F2). Screens use these, not ad-hoc hex values.
  // ==========================================================================

  /// App bar gradient, left → right. The one app-bar yellow.
  static const Color appBarStart = Color(0xFFF8AE17);
  static const Color appBarEnd = Color(0xFFF59F0B);
  static const LinearGradient appBarGradient = LinearGradient(
    colors: [appBarStart, appBarEnd],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  /// Status bar colour (with dark icons), app-wide.
  static const Color statusBar = Color(0xFFF8AE17);

  /// Screen background behind cards.
  static const Color canvas = Color(0xFFF3F4F6);

  /// Cards, tiles, list rows, inputs.
  static const Color surface = Color(0xFFFFFFFF);

  static const Color primary = Color(0xFF2563EB);
  static const Color success = Color(0xFF22C55E);
  // danger (#EF4444) is defined below.

  /// Soft card shadow: 0 1 4 rgba(0,0,0,.08).
  static const List<BoxShadow> cardShadow = [
    BoxShadow(offset: Offset(0, 1), blurRadius: 4, color: Color(0x14000000)),
  ];

  static const Color aquaHaze =  Color(0xffeff5f4);
  static const Color pacificBlue =  Color(0xff00b7b7);
  static const Color white =  Color(0xffffffff);
  static const Color mandy =  Color(0xffe75757);
  static const Color timberGreen =  Color(0xff1a2e35);
  static const Color nileBlue =  Color(0xff1a535c);
  static const Color bondyBlue =  Color(0xff0096a5);
  static const Color geyser =  Color(0xffd5e2e3);
  static const Color warningOrange = Color(0xffFF9800);

  // Text & UI colors
  static const Color slate50 = Color(0xFFF8FAFC);
  static const Color slate100 = Color(0xFFF1F5F9);
  static const Color slate200 = Color(0xFFE2E8F0);
  static const Color slate400 = Color(0xFF94A3B8);
  static const Color slate500 = Color(0xFF64748B);
  static const Color slate700 = Color(0xFF334155);
  static const Color slate800 = Color(0xFF1E293B);

  // Status colors
  static const Color warningAmber = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFEF4444);

  // Royal Blue accent (updated app accent color)
  static const Color tealAccent = Color(0xFF2A5FD1);
  static const Color tealDark = Color(0xFF00897b);
  static const Color tealPrimary = Color(0xFF26A69A);  // HTML spec primary
  static const Color slate600 = Color(0xFF475569);

  // Extended gray scale (for text hierarchy and backgrounds)
  static const Color gray50 = Color(0xFFF9FAFB);
  static const Color gray100 = Color(0xFFF3F4F6);
  static const Color gray200 = Color(0xFFE5E7EB);
  static const Color gray300 = Color(0xFFD1D5DB);
  static const Color gray400 = Color(0xFF9CA3AF);
  static const Color gray500 = Color(0xFF6B7280);
  static const Color gray600 = Color(0xFF4B5563);
  static const Color gray700 = Color(0xFF374151);
  static const Color gray800 = Color(0xFF1F2937);
  static const Color gray900 = Color(0xFF111827);

  // Extended slate variants
  static const Color slate300 = Color(0xFFCBD5E1);
  static const Color slate900 = Color(0xFF0F172A);

  // Extended teal variants (brand family)
  static const Color teal50 = Color(0xFFF0FDFA);
  static const Color teal100 = Color(0xFFCCFBF1);
  static const Color teal200 = Color(0xFF99F6E4);
  static const Color teal500 = Color(0xFF14B8A6);  // Splash screen light bg
  static const Color teal600 = Color(0xFF14B8A6);
  static const Color tealPrimaryBrand = Color(0xFF0D9488);  // Brand anchor
  static const Color teal700 = Color(0xFF0F766E);
  static const Color teal800 = Color(0xFF115E59);  // Splash screen dark bg
  static const Color teal900 = Color(0xFF134E4A);

  // Semantic colors for due transactions (CRITICAL: Keep separate from brand)
  // Rose colors indicate GIVE transactions (money leaving business)
  static const Color rose50 = Color(0xFFFFF1F2);
  static const Color rose100 = Color(0xFFFFE4E6);
  static const Color rose500 = Color(0xFFF43F5E);
  static const Color rose600 = Color(0xFFE11D48);
  static const Color rose900 = Color(0xFF881337);

  // Emerald colors indicate TAKE transactions (money entering business)
  static const Color emerald50 = Color(0xFFF0FDF4);
  static const Color emerald100 = Color(0xFFD1FAE5);
  static const Color emerald600 = Color(0xFF059669);
  static const Color emerald700 = Color(0xFF047857);
  static const Color emerald900 = Color(0xFF064E3B);

  // Additional semantic colors
  static const Color green600 = Color(0xFF16A34A);

  // Accent colors for product categories
  @Deprecated('Use appBarStart')
  static const Color amberYellow = appBarStart;
  static const Color blue = Color(0xFF2196F3);

  // Stitch Design - Offer Banner Yellow Gradient
  @Deprecated('Use appBarStart / appBarGradient')
  static const Color offerYellowStart = appBarStart;
  @Deprecated('Use appBarEnd / appBarGradient')
  static const Color offerYellowEnd = appBarEnd;

  // Additional colors for grid items
  static const Color orange100 = Color(0xFFFFEDD5);
  static const Color orange600 = Color(0xFFEA580C);
  static const Color blue50 = Color(0xFFE8EFFD);   // Royal Blue tint
  static const Color blue100 = Color(0xFFDBEAFE);
  static const Color blue600 = Color(0xFF2563EB);
  static const Color red100 = Color(0xFFFEE2E2);
  static const Color red500 = Color(0xFFEF4444);
  static const Color red600 = Color(0xFFDC2626);
  static const Color indigo100 = Color(0xFFE0E7FF);
  static const Color indigo600 = Color(0xFF4F46E5);
  static const Color amber100 = Color(0xFFFEF3C7);
  static const Color amber600 = Color(0xFFD97706);
  static const Color lime100 = Color(0xFFECFCCB);
  static const Color lime600 = Color(0xFF65A30D);
  static const Color sky100 = Color(0xFFE0F2FE);
  static const Color sky600 = Color(0xFF0284C7);
  static const Color purple100 = Color(0xFFF3E8FF);
  static const Color purple600 = Color(0xFF9333EA);
  static const Color violet100 = Color(0xFFEDE9FE);
  static const Color violet600 = Color(0xFF7C3AED);
  static const Color fuchsia100 = Color(0xFFFAE8FF);
  static const Color fuchsia600 = Color(0xFFC026D3);
  static const Color cyan100 = Color(0xFFCFFAFE);
  static const Color cyan600 = Color(0xFF0891B2);
  static const Color yellow50 = Color(0xFFFFFBEB);   // Info banner background
  static const Color yellow100 = Color(0xFFFEF9C3);
  static const Color yellow600 = Color(0xFFCA8A04);
  @Deprecated('Use appBarStart')
  static const Color primaryYellow = appBarStart;
  static const Color green100 = Color(0xFFDCFCE7);
  static const Color green500 = Color(0xFF22C55E);
  static const Color navOrange = Color(0xFFF97316);
  static const Color navBlue = Color(0xFF3B82F6);

  // Bakir Khata Screen Colors (Stitch Design)
  @Deprecated('Use appBarGradient')
  static const Color bakirHeaderStart = appBarStart;
  @Deprecated('Use appBarGradient')
  static const Color bakirHeaderEnd = appBarEnd;
  static const Color bakirReceiveRed = Color(0xFFFEE2E2);         // Red-100
  static const Color bakirReceiveRedBorder = Color(0xFFFECACA);   // Red-200
  static const Color bakirReceiveRedText = Color(0xFFDC2626);     // Red-600
  static const Color bakirReceiveRedDark = Color(0xFF7F1D1D);     // Dark mode
  static const Color bakirGiveGreen = Color(0xFFDCFCE7);          // Green-100
  static const Color bakirGiveGreenBorder = Color(0xFFBBF7D0);    // Green-200
  static const Color bakirGiveGreenText = Color(0xFF16A34A);      // Green-600
  static const Color bakirGiveGreenDark = Color(0xFF14532D);      // Dark mode
  static const Color bakirHelpBlue = Color(0xFF3B82F6);           // Blue-500
  @Deprecated('Use appBarGradient')
  static const Color bakirHeaderStartDark = appBarStart;
  @Deprecated('Use appBarGradient')
  static const Color bakirHeaderEndDark = appBarEnd;
  static const Color bakirButtonBlue = Color(0xFF2563EB);         // CTA button

  // Expense Screen Colors (Stitch Design - Material 3)
  static const Color expensePrimary = Color(0xFF009688);      // #009688
  static const Color expensePrimaryDark = Color(0xFF00796B);  // #00796B
  // Note: expenseBackgroundLight = gray100, expenseBorderLight = gray200,
  //       expenseTextLight = gray800 (already defined above)
}
