import 'package:flutter/material.dart';

class AppNavDestination {
  final IconData icon;
  final String labelKey;

  const AppNavDestination({
    required this.icon,
    required this.labelKey,
  });
}

const List<AppNavDestination> kMainNavDestinations = [
  AppNavDestination(icon: Icons.home_filled, labelKey: 'Home'),
  AppNavDestination(icon: Icons.people, labelKey: 'Guests'),
  AppNavDestination(icon: Icons.storefront, labelKey: 'Vendors'),
  AppNavDestination(icon: Icons.account_balance_wallet, labelKey: 'Budget'),
  AppNavDestination(icon: Icons.check_circle_outline, labelKey: 'Tasks'),
];
