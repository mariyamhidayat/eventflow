import 'package:flutter/material.dart';

import 'responsive_utils.dart';

/// Root [ScaffoldMessenger] for app-wide snackbars (above bottom nav).
final GlobalKey<ScaffoldMessengerState> rootScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

/// Compact snackbar pinned near the bottom of the screen.
void showAppSnackBar(
  BuildContext context, {
  required String message,
  required Color backgroundColor,
  Duration duration = const Duration(seconds: 3),
}) {
  final bottomInset = context.mounted
      ? _snackBarBottomInset(context)
      : 68.0;

  final snackBar = SnackBar(
    behavior: SnackBarBehavior.floating,
    dismissDirection: DismissDirection.down,
    margin: EdgeInsets.only(
      left: 56,
      right: 56,
      bottom: bottomInset,
    ),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    elevation: 4,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    backgroundColor: backgroundColor,
    duration: duration,
    content: Text(
      message,
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: Colors.white,
        height: 1.25,
      ),
    ),
  );

  final messenger = rootScaffoldMessengerKey.currentState;
  if (messenger == null) return;

  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(snackBar);
}

double _snackBarBottomInset(BuildContext context) {
  final safeBottom = MediaQuery.paddingOf(context).bottom;
  if (ResponsiveUtils.isTablet(context)) {
    return safeBottom + 16;
  }
  // Sit just above the bottom navigation bar on phones.
  return safeBottom + 68;
}
