import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();
  static const Color accent = Color(0xFF13D6C0);
  static const Color accentDark = Color(0xFF087F75);

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(seedColor: accentDark, brightness: Brightness.light, surface: const Color(0xFFF7FAFA));
    return _build(scheme, scaffold: const Color(0xFFF4F8F7), card: Colors.white, appBar: const Color(0xFFF4F8F7), isDark: false);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.dark, surface: const Color(0xFF12232D)).copyWith(
      primary: accent, secondary: const Color(0xFF65B9F2), tertiary: const Color(0xFFB69AF7), surface: const Color(0xFF12232D));
    return _build(scheme, scaffold: const Color(0xFF07141C), card: const Color(0xFF12232D), appBar: const Color(0xFF07141C), isDark: true);
  }

  static ThemeData _build(ColorScheme scheme, {required Color scaffold, required Color card, required Color appBar, required bool isDark}) {
    final border = isDark ? const Color(0xFF263B47) : const Color(0xFFDCE6E3);
    return ThemeData(
      useMaterial3: true, colorScheme: scheme, brightness: scheme.brightness,
      scaffoldBackgroundColor: scaffold, visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(backgroundColor: appBar, foregroundColor: scheme.onSurface, elevation: 0, centerTitle: false, surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(color: scheme.onSurface, fontSize: 21, fontWeight: FontWeight.w700)),
      cardTheme: CardThemeData(color: card, elevation: isDark ? 0 : 1, surfaceTintColor: Colors.transparent, margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: border, width: 0.8))),
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: isDark ? const Color(0xFF0D1C25) : Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: scheme.primary, width: 1.7))),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(0, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), textStyle: const TextStyle(fontWeight: FontWeight.w700))),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), side: BorderSide(color: scheme.outline), textStyle: const TextStyle(fontWeight: FontWeight.w600))),
      floatingActionButtonTheme: FloatingActionButtonThemeData(backgroundColor: scheme.primary, foregroundColor: scheme.onPrimary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
      dividerTheme: DividerThemeData(color: border, thickness: 0.8),
      snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    );
  }
}
