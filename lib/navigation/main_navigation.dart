import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../views/dashboard/dashboard_view.dart';
import '../views/guests/guest_list_view.dart';
import '../views/vendors/vendor_screen.dart';
import '../views/budget/budget_screen.dart';
import '../views/tasks/task_screen.dart';
import 'bottom_nav.dart';
import 'side_nav_rail.dart';
import 'nav_controller.dart';
import '../ utils/responsive_utils.dart';
import '../widgets/event_required_gate.dart';
import '../views/notifications/in_app_notification_listener.dart';
import '../../services/firestore_service.dart';
import '../../models/event_model.dart';
import '../../models/budget_item_model.dart';
import '../../models/guest_model.dart';
import 'package:eventflow/ utils/app_translations.dart';
import '../MV/settings_controller.dart';
import '../ utils/event_selection_utils.dart';
import '../services/preferences_service.dart';

class MainNavigation extends StatelessWidget {
  const MainNavigation({super.key});

  @override
  Widget build(BuildContext context) {
    return const _MainNavigationContent();
  }
}

class _MainNavigationContent extends StatefulWidget {
  const _MainNavigationContent();

  @override
  State<_MainNavigationContent> createState() => _MainNavigationContentState();
}

class _MainNavigationContentState extends State<_MainNavigationContent> {
  final FirestoreService _firestoreService = FirestoreService();

  static const List<Widget> _tabScreens = [
    DashboardScreen(),
    EventRequiredGate(child: GuestScreen()),
    EventRequiredGate(child: VendorScreen()),
    EventRequiredGate(child: BudgetScreen()),
    EventRequiredGate(child: TaskScreen()),
  ];

  void _showEditBudgetDialog(
    BuildContext context,
    String eventId,
    double currentBudget,
  ) {
    final controller = TextEditingController(
      text: currentBudget.toStringAsFixed(0),
    );
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            'Adjust Event Budget'.tr(context),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Increase your total allocated budget to unlock your application dashboard.'
                    .tr(context),
                style: const TextStyle(color: Color(0xFF7C3AED), fontSize: 13),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: false,
                ),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                decoration: InputDecoration(
                  labelText:
                      '${'New Budget'.tr(context)} (${context.read<SettingsController>().currencySymbol})',
                  labelStyle: const TextStyle(color: Color(0xFF7C3AF5)),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(
                      color: Color(0xFF7C3AF5),
                      width: 2,
                    ),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF7C3AED),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                final newBudget = double.tryParse(controller.text.trim());
                if (newBudget != null) {
                  await _firestoreService.updateEvent(eventId, {
                    'budget': newBudget,
                  });
                  if (context.mounted) {
                    Navigator.pop(context);
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7C3AF5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
              child: Text(
                'Save'.tr(context),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showEditGuestsDialog(
    BuildContext context,
    String eventId,
    int currentCapacity,
  ) {
    final controller = TextEditingController(text: currentCapacity.toString());
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            'Adjust Guest Capacity'.tr(context),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Increase your maximum guest limit to unlock your application dashboard.'
                    .tr(context),
                style: const TextStyle(color: Color(0xFF7C3AED), fontSize: 13),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                decoration: InputDecoration(
                  labelText: 'New Guest Limit'.tr(context),
                  labelStyle: const TextStyle(color: Color(0xFF7C3AF5)),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(
                      color: Color(0xFF7C3AF5),
                      width: 2,
                    ),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF7C3AED),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                final newLimit = int.tryParse(controller.text.trim());
                if (newLimit != null) {
                  await _firestoreService.updateEvent(eventId, {
                    'totalGuests': newLimit,
                  });
                  if (context.mounted) {
                    Navigator.pop(context);
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7C3AF5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
              child: Text(
                'Save'.tr(context),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final navController = Provider.of<NavController>(context);
    // Rebuild main tabs when theme / language / currency change (stay on current screen).
    context.watch<SettingsController>();

    return StreamBuilder<List<EventModel>>(
      stream: _firestoreService.getEventsStream(),
      builder: (context, eventSnapshot) {
        final events = eventSnapshot.data ?? [];
        final prefs = PreferencesService.instance;
        final activeEvent = resolveActiveEvent(events, prefs);
        if (activeEvent != null) {
          syncSelectedEventId(activeEvent, prefs);
        }

        return StreamBuilder<List<BudgetItemModel>>(
          stream: _firestoreService.getBudgetItemsStream(),
          builder: (context, budgetSnapshot) {
            final budgetItems = budgetSnapshot.data ?? [];

            return StreamBuilder<List<GuestModel>>(
              stream: _firestoreService.getGuestsStream(),
              builder: (context, guestSnapshot) {
                final guests = guestSnapshot.data ?? [];

                bool isBudgetExceeded = false;
                bool isGuestLimitExceeded = false;
                double totalExpenses = 0.0;
                int totalGuestsCount = 0;
                double allowedBudget = 0.0;
                int allowedGuestLimit = 0;

                if (activeEvent != null) {
                  allowedBudget = activeEvent.budget;
                  allowedGuestLimit = activeEvent.totalGuests;

                  // Calculate total budget items sum
                  totalExpenses = budgetItems.fold(
                    0.0,
                    (sum, item) => sum + item.amount,
                  );
                  isBudgetExceeded = totalExpenses > allowedBudget;

                  // Calculate total guests list size
                  totalGuestsCount = guests.length;
                  isGuestLimitExceeded = totalGuestsCount > allowedGuestLimit;
                }

                final isTablet = ResponsiveUtils.isTablet(context);

                return InAppNotificationListener(
                  child: Scaffold(
                  body: Row(
                    children: [
                      if (isTablet)
                        SideNavRail(
                          selectedIndex: navController.selectedIndex,
                          onDestinationSelected: navController.changeTab,
                        ),
                      if (isTablet)
                        VerticalDivider(
                          width: 1,
                          thickness: 1,
                          color: Theme.of(context).dividerColor,
                        ),
                      Expanded(
                        child: Stack(
                          children: [
                            IndexedStack(
                              index: navController.selectedIndex,
                              sizing: StackFit.expand,
                              children: _tabScreens,
                            ),
                            if (isBudgetExceeded && activeEvent != null)
                              _buildBlockingOverlay(
                                icon: Icons.warning_amber_rounded,
                                accentColor: const Color(0xFFEF4444),
                                gradientColors: [
                                  const Color(0xFFFEF2F2),
                                  const Color(0xFFFEE2E2),
                                ],
                                title: 'Budget Limit Exceeded! ⚠️'.tr(context),
                                description:
                                    'Your total expenses ($totalExpenses) have exceeded your allocated budget ($allowedBudget).\n\nPlease increase your total budget in order to unlock EventFlow.'
                                        .tr(context),
                                buttonLabel: 'Adjust Budget Limit'.tr(context),
                                onButtonPress: () => _showEditBudgetDialog(
                                  context,
                                  activeEvent.id,
                                  allowedBudget,
                                ),
                              )
                            else if (isGuestLimitExceeded && activeEvent != null)
                              _buildBlockingOverlay(
                                icon: Icons.people_alt,
                                accentColor: const Color(0xFFF59E0B),
                                gradientColors: [
                                  const Color(0xFFFFFBEB),
                                  const Color(0xFFFEF3C7),
                                ],
                                title: 'Guest Limit Exceeded! 👥'.tr(context),
                                description:
                                    'Your guest list size ($totalGuestsCount guests) has exceeded your target event capacity ($allowedGuestLimit capacity).\n\nPlease increase your target guest limit in order to unlock EventFlow.'
                                        .tr(context),
                                buttonLabel: 'Adjust Guest Limit'.tr(context),
                                onButtonPress: () => _showEditGuestsDialog(
                                  context,
                                  activeEvent.id,
                                  allowedGuestLimit,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  bottomNavigationBar: BottomNav(
                    currentIndex: navController.selectedIndex,
                    onTap: (index) {
                      // Block navigating to other screens if locked, except dashboard
                      if (isBudgetExceeded || isGuestLimitExceeded) {
                        // Allow switching to tab 0 or 3/1 to edit, but overlay covers it.
                        // Strictly speaking, blocking is handled by overlay covering the whole screen.
                      }
                      navController.changeTab(index);
                    },
                  ),
                ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildBlockingOverlay({
    required IconData icon,
    required Color accentColor,
    required List<Color> gradientColors,
    required String title,
    required String description,
    required String buttonLabel,
    required VoidCallback onButtonPress,
  }) {
    return Positioned.fill(
      child: Container(
        color: Color(0xFF7C3AF5).withOpacity(0.65), // Dark overlay backdrop
        child: Center(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 28),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: gradientColors,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: Color(0xFF7C3AF5).withOpacity(0.3),
                  blurRadius: 30,
                  offset: const Offset(0, 15),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Warning Icon Circle
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: accentColor.withOpacity(0.2),
                        blurRadius: 15,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Icon(icon, color: accentColor, size: 36),
                ),
                const SizedBox(height: 24),

                // Exceeded Title
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF4C1D95),
                    letterSpacing: -0.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),

                // Detailed Block Explanation
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF475569),
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 28),

                // Clickable unblocking action button
                Container(
                  width: double.infinity,
                  height: 52,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      colors: [accentColor, accentColor.withOpacity(0.8)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accentColor.withOpacity(0.25),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ElevatedButton(
                    onPressed: onButtonPress,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      buttonLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
