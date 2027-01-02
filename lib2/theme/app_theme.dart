import 'package:flutter/material.dart';

/// Obsidian — High-Contrast Dark design system from the supplied Stitch ZIP.
/// The design specification explicitly prohibits light backgrounds, so both
/// ThemeData entry points intentionally resolve to the same dark theme.
class AppTheme {
  AppTheme._();

  static const Color primary = Color(0xFFA78BFA);
  static const Color background = Color(0xFF09090B);
  static const Color surfaceLowest = Color(0xFF0C0C0F);
  static const Color surface = Color(0xFF18181B);
  static const Color surfaceHigh = Color(0xFF202023);
  static const Color outline = Color(0xFF27272A);
  static const Color tertiary = Color(0xFF34D399);
  static const Color error = Color(0xFFEF4444);
  static const Color textPrimary = Color(0xFFFAFAFA);
  static const Color textSecondary = Color(0xFFA1A1AA);

  // Compatibility aliases retained for existing screens.
  static const Color accent = primary;
  static const Color accentDark = primary;

  static ThemeData light() => dark();

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: primary,
      onPrimary: Color(0xFF181025),
      secondary: primary,
      onSecondary: Color(0xFF181025),
      error: error,
      onError: Color(0xFF1F0A0A),
      surface: surface,
      onSurface: textPrimary,
      surfaceContainerLowest: surfaceLowest,
      surfaceContainerLow: Color(0xFF111114),
      surfaceContainer: surface,
      surfaceContainerHigh: surfaceHigh,
      surfaceContainerHighest: Color(0xFF27272A),
      outline: outline,
      outlineVariant: outline,
      tertiary: tertiary,
      onTertiary: Color(0xFF062016),
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      cardColor: surface,
      dividerColor: outline,
      visualDensity: VisualDensity.standard,
      fontFamily: 'Geist',
    );

    final textTheme = base.textTheme
        .apply(
          bodyColor: textPrimary,
          displayColor: textPrimary,
          fontFamily: 'Geist',
        )
        .copyWith(
          displayLarge:
              base.textTheme.displayLarge?.copyWith(letterSpacing: -0.02 * 57),
          displayMedium:
              base.textTheme.displayMedium?.copyWith(letterSpacing: -0.02 * 45),
          displaySmall:
              base.textTheme.displaySmall?.copyWith(letterSpacing: -0.02 * 36),
          headlineLarge:
              base.textTheme.headlineLarge?.copyWith(letterSpacing: -0.02 * 32),
          headlineMedium: base.textTheme.headlineMedium
              ?.copyWith(letterSpacing: -0.02 * 28),
          headlineSmall:
              base.textTheme.headlineSmall?.copyWith(letterSpacing: -0.02 * 24),
          titleLarge:
              base.textTheme.titleLarge?.copyWith(letterSpacing: -0.02 * 22),
          bodyMedium: base.textTheme.bodyMedium?.copyWith(color: textSecondary),
          bodySmall: base.textTheme.bodySmall?.copyWith(color: textSecondary),
          labelMedium:
              base.textTheme.labelMedium?.copyWith(color: textSecondary),
        );

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: outline, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        hintStyle: const TextStyle(color: textSecondary),
        labelStyle: const TextStyle(color: textSecondary),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: _inputBorder(outline, 1),
        enabledBorder: _inputBorder(outline, 1),
        focusedBorder: _inputBorder(primary, 2),
        errorBorder: _inputBorder(error, 1),
        focusedErrorBorder: _inputBorder(error, 2),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: const Color(0xFF181025),
          disabledBackgroundColor: const Color(0xFF3F3F46),
          disabledForegroundColor: textSecondary,
          elevation: 0,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: const BorderSide(color: outline, width: 1),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(fontWeight: FontWeight.w500),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: textSecondary),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: Color(0xFF181025),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
      ),
      dividerTheme:
          const DividerThemeData(color: outline, thickness: 1, space: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: surfaceHigh,
        contentTextStyle:
            const TextStyle(color: textPrimary, fontFamily: 'Geist'),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: outline),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: outline),
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surfaceLowest,
        selectedItemColor: primary,
        unselectedItemColor: textSecondary,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? primary : textSecondary),
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? primary.withValues(alpha: 0.25)
                : surfaceHigh),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: primary),
    );
  }

  static OutlineInputBorder _inputBorder(Color color, double width) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: color, width: width),
      );
}
