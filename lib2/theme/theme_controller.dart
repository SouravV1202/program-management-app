import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController {
  ThemeController._();
  static const _preferenceKey = 'program_manager_theme_mode';
  static final ValueNotifier<ThemeMode> mode = ValueNotifier<ThemeMode>(ThemeMode.dark);

  static Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();
    mode.value = preferences.getString(_preferenceKey) == 'light' ? ThemeMode.light : ThemeMode.dark;
  }

  static Future<void> setMode(ThemeMode newMode) async {
    mode.value = newMode;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_preferenceKey, newMode == ThemeMode.light ? 'light' : 'dark');
  }

  static Future<void> toggle() async => setMode(mode.value == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);
}
