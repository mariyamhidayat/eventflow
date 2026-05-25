import 'package:flutter/material.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';

class BottomNav extends StatelessWidget {
  final int? currentIndex;
  final Function(int) onTap;

  const BottomNav({super.key, this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        border: Border(
          top: BorderSide(color: context.dividerColor, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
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
              _buildNavItem(context, Icons.home_filled, 'Home'.tr(context), 0),
              _buildNavItem(context, Icons.people, 'Guests'.tr(context), 1),
              _buildNavItem(
                context,
                Icons.storefront,
                'Vendors'.tr(context),
                2,
              ),
              _buildNavItem(
                context,
                Icons.account_balance_wallet,
                'Budget'.tr(context),
                3,
              ),
              _buildNavItem(
                context,
                Icons.check_circle_outline,
                'Tasks'.tr(context),
                4,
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
            color: isActive ? const Color(0xFF7C3AF5) : const Color(0xFF94A3B8),
            size: 24,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: isActive
                  ? const Color(0xFF7C3AF5)
                  : const Color(0xFF94A3B8),
              fontSize: 10,
              fontWeight: isActive ? FontWeight.bold : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
