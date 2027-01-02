import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();
  static const Color maroon = Color(0xFF6E0D18);
  static const Color teal = Color(0xFF0E7490);
  static const Color gold = Color(0xFFD98A1C);
  static const Color lightCanvas = Color(0xFFFAF8F5);
  static const Color darkCanvas = Color(0xFF09090B);

  static ThemeData light() => _build(
        brightness: Brightness.light,
        canvas: lightCanvas,
        card: const Color(0xFFFFFFFF),
        elevated: const Color(0xFFF3EFEA),
        text: const Color(0xFF1A1817),
        secondaryText: const Color(0xFF5C5552),
        border: const Color(0xFFE6DFD5),
        primary: maroon,
        tealAccent: teal,
        goldAccent: gold,
      );

  static ThemeData dark() => _build(
        brightness: Brightness.dark,
        canvas: darkCanvas,
        card: const Color(0xFF18181F),
        elevated: const Color(0xFF22222C),
        text: const Color(0xFFF4F4F5),
        secondaryText: const Color(0xFFA1A1AA),
        border: const Color(0xFF272732),
        primary: const Color(0xFFA78BFA),
        tealAccent: const Color(0xFF2DD4BF),
        goldAccent: const Color(0xFFF59E0B),
      );

  static ThemeData _build(
      {required Brightness brightness,
      required Color canvas,
      required Color card,
      required Color elevated,
      required Color text,
      required Color secondaryText,
      required Color border,
      required Color primary,
      required Color tealAccent,
      required Color goldAccent}) {
    final scheme = ColorScheme.fromSeed(
            seedColor: primary,
            brightness: brightness,
            surface: card,
            onSurface: text)
        .copyWith(
            primary: primary,
            secondary: tealAccent,
            tertiary: goldAccent,
            surface: card,
            onSurface: text,
            outline: border,
            surfaceContainerHighest: elevated);
    final radius = BorderRadius.circular(14);
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      colorScheme: scheme,
      scaffoldBackgroundColor: canvas,
      appBarTheme: AppBarTheme(
          backgroundColor: canvas,
          foregroundColor: text,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
          titleTextStyle: TextStyle(
              fontFamily: 'Inter',
              color: text,
              fontSize: 18,
              fontWeight: FontWeight.w700)),
      cardTheme: CardThemeData(
          color: card,
          elevation: 0,
          margin: EdgeInsets.zero,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
              borderRadius: radius, side: BorderSide(color: border))),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: TextStyle(color: secondaryText),
        labelStyle: TextStyle(color: secondaryText),
        border: OutlineInputBorder(
            borderRadius: radius, borderSide: BorderSide(color: border)),
        enabledBorder: OutlineInputBorder(
            borderRadius: radius, borderSide: BorderSide(color: border)),
        focusedBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(color: primary, width: 1.6)),
      ),
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              backgroundColor: primary,
              foregroundColor:
                  brightness == Brightness.dark ? darkCanvas : Colors.white,
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24)),
              textStyle: const TextStyle(
                  fontFamily: 'Inter', fontWeight: FontWeight.w700))),
      outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 44),
              shape: RoundedRectangleBorder(borderRadius: radius),
              side: BorderSide(color: border),
              foregroundColor: text)),
      dividerTheme: DividerThemeData(color: border),
      chipTheme: ChipThemeData(
          backgroundColor: elevated,
          side: BorderSide(color: border),
          labelStyle: TextStyle(color: text, fontFamily: 'Inter')),
    );
  }
}
