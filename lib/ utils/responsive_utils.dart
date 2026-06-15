import 'package:flutter/material.dart';

class ResponsiveUtils {
  static const double tabletBreakpoint = 600;
  static const double desktopBreakpoint = 900;
  static const double contentMaxWidth = 1000;

  static bool isTablet(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= tabletBreakpoint;

  static bool isWideTablet(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= desktopBreakpoint;

  static double drawerWidth(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= desktopBreakpoint) {
      return 320;
    }
    if (width >= tabletBreakpoint) {
      return 300;
    }
    return width * 0.82;
  }

  static int quickActionColumns(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= desktopBreakpoint) return 6;
    if (width >= tabletBreakpoint) return 5;
    return 4;
  }

  static Widget constrainContent(
    BuildContext context, {
    required Widget child,
    double? maxWidth,
  }) {
    final limit = maxWidth ?? contentMaxWidth;
    if (!isTablet(context)) return child;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: limit),
        child: child,
      ),
    );
  }
}
