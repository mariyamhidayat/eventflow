import 'package:flutter/material.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:eventflow/ utils/responsive_utils.dart';
import 'app_nav_destinations.dart';

class BottomNav extends StatelessWidget {
  final int? currentIndex;
  final Function(int) onTap;

  const BottomNav({super.key, this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    if (ResponsiveUtils.isTablet(context)) {
      return const SizedBox.shrink();
    }

    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        border: Border(
          top: BorderSide(color: context.dividerColor, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF7C3AF5).withValues(
              alpha: context.isDarkMode ? 0.25 : 0.05,
            ),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (var i = 0; i < kMainNavDestinations.length; i++)
                _buildNavItem(
                  context,
                  kMainNavDestinations[i].icon,
                  kMainNavDestinations[i].labelKey.tr(context),
                  i,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(
    BuildContext context,
    IconData icon,
    String label,
    int index,
  ) {
    final bool isActive = currentIndex != null && currentIndex == index;
    return GestureDetector(
      onTap: () => onTap(index),
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isActive)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              width: 32,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFF7C3AF5),
                borderRadius: BorderRadius.circular(2),
              ),
            )
          else
            const SizedBox(height: 12),
          Icon(
            icon,
            color: isActive ? const Color(0xFF7C3AF5) : const Color(0xFFA78BFA),
            size: 24,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: isActive
                  ? const Color(0xFF7C3AF5)
                  : const Color(0xFFA78BFA),
              fontSize: 10,
              fontWeight: isActive ? FontWeight.bold : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
