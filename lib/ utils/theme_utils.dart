import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../MV/settings_controller.dart';

extension ThemeExtensions on BuildContext {
  bool get isDarkMode => Provider.of<SettingsController>(this).isDarkMode;

  Color get bgColor =>
      isDarkMode ? const Color(0xFF121212) : const Color(0xFFF8FAFC);
  Color get cardColor => isDarkMode ? const Color(0xFF1E1E1E) : Colors.white;
  Color get textColor => isDarkMode ? Colors.white : const Color(0xFF0F172A);
  Color get subtitleColor =>
      isDarkMode ? const Color(0xFFA0AAB0) : const Color(0xFF64748B);
  Color get iconColor => isDarkMode ? Colors.white70 : const Color(0xFF4B5563);
  Color get dividerColor =>
      isDarkMode ? const Color(0xFF2C2C2C) : const Color(0xFFE2E8F0);
}
