import 'package:flutter/material.dart';

/// EventFlow brand palette — purple gradient family.
/// Use these instead of hardcoded blue/black across the app.
abstract final class AppColors {
  // ── Brand gradient ────────────────────────────────────────────────────────
  static const primary = Color(0xFF7C3AF5);
  static const primaryDark = Color(0xFF5B21B6);
  static const primaryDeep = Color(0xFF4C1D95);
  static const accent = Color(0xFFE3319D);
  static const secondary = Color(0xFF9333EA);
  static const secondaryLight = Color(0xFFA855F7);

  static const gradientColors = [primary, accent];

  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: gradientColors,
  );

  static const gradientVertical = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: gradientColors,
  );

  // ── Text (replaces slate/black) ───────────────────────────────────────────
  static const textPrimary = Color(0xFF3B0764);
  static const textSecondary = Color(0xFF4C1D95);
  static const textMuted = Color(0xFF6D28D9);
  static const subtitle = Color(0xFF7C3AED);

  // ── Surfaces ──────────────────────────────────────────────────────────────
  static const lightBg = Color(0xFFF8FAFC);
  static const lightCard = Colors.white;
  static const lightDivider = Color(0xFFE9D5FF);

  static const darkBg = Color(0xFF1A0B2E);
  static const darkCard = Color(0xFF2D1B4E);
  static const darkDivider = Color(0xFF3D2963);
  static const darkSurface = Color(0xFF3D2963);

  // ── Tint backgrounds (replaces light blue fills) ──────────────────────────
  static const tintPurple50 = Color(0xFFFAF5FF);
  static const tintPurple100 = Color(0xFFF3E8FF);
  static const tintPurple200 = Color(0xFFE9D5FF);

  /// Shadow tint derived from brand purple (replaces black shadows).
  static Color shadow([double alpha = 0.15]) =>
      primary.withValues(alpha: alpha);

  static Color overlay([double alpha = 0.65]) =>
      primaryDeep.withValues(alpha: alpha);
}
