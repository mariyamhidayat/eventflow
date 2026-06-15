import 'package:flutter/material.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:eventflow/ utils/responsive_utils.dart';
import 'app_nav_destinations.dart';

class SideNavRail extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  const SideNavRail({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (!ResponsiveUtils.isTablet(context)) {
      return const SizedBox.shrink();
    }

    final extended = ResponsiveUtils.isWideTablet(context);

    return NavigationRail(
      selectedIndex: selectedIndex,
      onDestinationSelected: onDestinationSelected,
      extended: extended,
      minWidth: 72,
      minExtendedWidth: 200,
      labelType: extended
          ? NavigationRailLabelType.none
          : NavigationRailLabelType.all,
      backgroundColor: context.cardColor,
      selectedIconTheme: const IconThemeData(
        color: Color(0xFF7C3AF5),
        size: 28,
      ),
      unselectedIconTheme: const IconThemeData(
        color: Color(0xFFA78BFA),
        size: 24,
      ),
      selectedLabelTextStyle: const TextStyle(
        color: Color(0xFF7C3AF5),
        fontWeight: FontWeight.bold,
        fontSize: 12,
      ),
      unselectedLabelTextStyle: const TextStyle(
        color: Color(0xFFA78BFA),
        fontWeight: FontWeight.w600,
        fontSize: 11,
      ),
      indicatorColor: const Color(0xFF7C3AF5).withValues(alpha: 0.12),
      leading: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Icon(
          Icons.event,
          color: const Color(0xFF7C3AF5),
          size: extended ? 32 : 28,
        ),
      ),
      destinations: [
        for (final destination in kMainNavDestinations)
          NavigationRailDestination(
            icon: Icon(destination.icon),
            selectedIcon: Icon(destination.icon),
            label: Text(destination.labelKey.tr(context)),
          ),
      ],
    );
  }
}
