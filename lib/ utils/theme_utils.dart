import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../MV/settings_controller.dart';
import 'app_colors.dart';

extension ThemeExtensions on BuildContext {
  bool get isDarkMode => Provider.of<SettingsController>(this).isDarkMode;

  Color get bgColor =>
      isDarkMode ? AppColors.darkBg : AppColors.lightBg;
  Color get cardColor =>
      isDarkMode ? AppColors.darkCard : AppColors.lightCard;
  Color get textColor =>
      isDarkMode ? Colors.white : AppColors.textPrimary;
  Color get subtitleColor =>
      isDarkMode ? const Color(0xFFC4B5FD) : AppColors.subtitle;
  Color get iconColor =>
      isDarkMode ? const Color(0xFFDDD6FE) : AppColors.textMuted;
  Color get dividerColor =>
      isDarkMode ? AppColors.darkDivider : AppColors.lightDivider;

  /// Brand purple gradient for headers, buttons, accents.
  LinearGradient get brandGradient => AppColors.gradient;
}
