import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../flavor.dart';

class Brand {
  /// Set by the app root before each build; the colour getters below follow it.
  static bool isDark = false;

  // JJ20261023: palette taken from the SellXpert logo (navy hand, sky-blue ring, red arrow).
  static Color get inkLight => Flavor.ink; // logo navy (text on light surfaces)
  static Color get violet =>
      Flavor.primary; // primary: the logo blue, deepened for white text
  static Color get blue => Flavor.secondary; // logo sky blue
  // Dashboard blues, all derived from the flavor's accent / navy.
  static Color get royal => Flavor.accent;
  static Color get royalLight => Color.lerp(Flavor.accent, Colors.white, 0.15)!;
  static Color get royalPale => Color.lerp(Flavor.accent, Colors.white, 0.55)!;
  static Color get royalDark => Color.lerp(Flavor.accent, Colors.black, 0.25)!;
  static Color get navy => Flavor.navy;
  static Color get navyLift => Color.lerp(Flavor.navy, Flavor.accent, 0.2)!;

  /// White washed toward the accent, for soft light-mode backgrounds.
  static Color tint(double t) => Color.lerp(Colors.white, Flavor.accent, t)!;

  static const teal = Color(0xFF14B8A6);
  static const amber = Color(0xFFF59E0B);
  static const rose = Color(0xFFE8231B); // logo red

  // Theme-aware: navy text on light, soft white-blue text on dark.
  static Color get ink => isDark ? const Color(0xFFE6EDF7) : inkLight;
  static Color get surface =>
      isDark ? const Color(0xFF0E1621) : const Color(0xFFF2F6FA);
  static Color get card => isDark ? const Color(0xFF182233) : Colors.white;
  static Color get fill =>
      isDark ? const Color(0xFF131D2B) : const Color(0xFFF7FAFD);
  static Color get line =>
      isDark ? const Color(0xFF2B374A) : const Color(0xFFE1E8F0);

  static LinearGradient get heroGradient => LinearGradient(
    colors: [
      Flavor.ink,
      Color.lerp(Flavor.ink, Flavor.primary, 0.6)!,
      Flavor.secondary,
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static List<Color> get accents => [
    violet,
    blue,
    teal,
    amber,
    rose,
    Color(0xFF22C55E),
  ];
}

OutlineInputBorder _inputBorder(Color color, [double width = 1.2]) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: color, width: width),
    );

/// Status bar + Android navigation bar styling for the active palette: transparent
/// status bar with icons that contrast the page, and a navigation bar that matches the
/// app surface with visible buttons (so they never vanish on a dark/light mismatch).
SystemUiOverlayStyle systemOverlay({required bool dark}) =>
    SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: dark ? const Color(0xFF182233) : Colors.white,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: dark
          ? Brightness.light
          : Brightness.dark,
      systemNavigationBarContrastEnforced: false,
      systemStatusBarContrastEnforced: false,
    );

ThemeData buildTheme({bool dark = false}) {
  Brand.isDark = dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: Brand.violet,
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(surface: Brand.card, onSurface: Brand.ink);
  final base = ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    scaffoldBackgroundColor: Brand.surface,
    canvasColor: Brand.card,
    cardColor: Brand.card,
    dividerColor: Brand.line,
    appBarTheme: AppBarTheme(
      backgroundColor: Brand.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: systemOverlay(dark: dark),
      foregroundColor: Brand.ink,
      centerTitle: false,
      toolbarHeight: 46, // compact header (default 56)
    ),
    dialogTheme: DialogThemeData(backgroundColor: Brand.card),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: Brand.card,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: Brand.ink.withValues(alpha: 0.2),
      dragHandleSize: const Size(44, 5),
      modalBarrierColor: Brand.navy.withValues(alpha: 0.45),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: Brand.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      headerBackgroundColor: Brand.violet,
      headerForegroundColor: Colors.white,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Brand.card,
      elevation: 12,
      surfaceTintColor: Colors.transparent,
      shadowColor: Brand.ink.withValues(alpha: 0.25),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Brand.line),
      ),
    ),
    drawerTheme: DrawerThemeData(backgroundColor: Brand.card),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Brand.fill,
      border: _inputBorder(Brand.line),
      enabledBorder: _inputBorder(Brand.line),
      focusedBorder: _inputBorder(Brand.violet, 1.8),
      errorBorder: _inputBorder(Brand.rose),
      focusedErrorBorder: _inputBorder(Brand.rose, 1.8),
      disabledBorder: _inputBorder(Brand.line.withValues(alpha: 0.6)),
      labelStyle: TextStyle(
        color: Brand.ink.withValues(alpha: 0.55),
        fontSize: 14.5,
      ),
      floatingLabelStyle: TextStyle(
        color: Brand.violet,
        fontWeight: FontWeight.w700,
      ),
      hintStyle: TextStyle(color: Brand.ink.withValues(alpha: 0.35)),
      prefixIconColor: WidgetStateColor.resolveWith(
        (s) => s.contains(WidgetState.focused)
            ? Brand.violet
            : Brand.ink.withValues(alpha: 0.45),
      ),
      suffixIconColor: Brand.ink.withValues(alpha: 0.5),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Brand.violet,
        foregroundColor: Colors.white,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Brand.card,
      indicatorColor: Brand.violet.withValues(alpha: dark ? 0.28 : 0.14),
      labelTextStyle: WidgetStateProperty.all(
        TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Brand.ink),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      dividerColor: Colors.transparent,
      indicatorSize: TabBarIndicatorSize.tab,
      labelColor: Colors.white,
      unselectedLabelColor: Brand.ink,
    ),
  );
  // Inter is used for every text style in the app.
  final body = GoogleFonts.interTextTheme(base.textTheme);
  final heading = GoogleFonts.inter;
  return base.copyWith(
    textTheme: body.copyWith(
      displayLarge: heading(textStyle: body.displayLarge),
      displayMedium: heading(textStyle: body.displayMedium),
      displaySmall: heading(textStyle: body.displaySmall),
      headlineLarge: heading(textStyle: body.headlineLarge),
      headlineMedium: heading(textStyle: body.headlineMedium),
      headlineSmall: heading(textStyle: body.headlineSmall),
      titleLarge: heading(textStyle: body.titleLarge),
    ),
    appBarTheme: base.appBarTheme.copyWith(
      titleTextStyle: GoogleFonts.inter(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: Brand.ink,
      ),
    ),
  );
}
