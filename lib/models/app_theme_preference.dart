import 'package:flutter/material.dart';

/// Local theme preference stored in SharedPreferences.
enum AppThemePreference {
  light,
  dark,
  system;

  /// Parses a stored string; falls back to [system] when unknown.
  static AppThemePreference fromStorage(String? value) {
    switch (value) {
      case 'light':
        return AppThemePreference.light;
      case 'dark':
        return AppThemePreference.dark;
      case 'system':
        return AppThemePreference.system;
      default:
        return AppThemePreference.system;
    }
  }

  /// Converts legacy `isDarkMode` bool to a theme preference.
  static AppThemePreference fromLegacyDarkFlag(bool isDark) {
    return isDark ? AppThemePreference.dark : AppThemePreference.light;
  }

  String get storageValue => name;

  ThemeMode get materialThemeMode {
    switch (this) {
      case AppThemePreference.light:
        return ThemeMode.light;
      case AppThemePreference.dark:
        return ThemeMode.dark;
      case AppThemePreference.system:
        return ThemeMode.system;
    }
  }

  bool get isDarkWhenResolved {
    switch (this) {
      case AppThemePreference.light:
        return false;
      case AppThemePreference.dark:
        return true;
      case AppThemePreference.system:
        return WidgetsBinding.instance.platformDispatcher.platformBrightness ==
            Brightness.dark;
    }
  }
}
