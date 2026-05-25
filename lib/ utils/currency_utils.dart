import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../MV/settings_controller.dart';

/// Formats amounts using the currency chosen in Settings.
String formatMoney(
  BuildContext context,
  num amount, {
  int fractionDigits = 0,
  bool useGrouping = true,
}) {
  final settings = Provider.of<SettingsController>(context);
  final symbol = settings.currencySymbol;
  final raw = amount.toStringAsFixed(fractionDigits);
  if (!useGrouping) return '$symbol$raw';

  final parts = raw.split('.');
  final groupedInt = parts[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (match) => '${match[1]},',
  );
  final grouped = parts.length > 1 ? '$groupedInt.${parts[1]}' : groupedInt;
  return '$symbol$grouped';
}

/// True when text looks like a prefixed money value.
bool looksLikeMoney(String text) {
  final t = text.trim();
  return t.startsWith(r'$') ||
      t.startsWith('€') ||
      t.startsWith('£') ||
      t.startsWith('₨');
}
