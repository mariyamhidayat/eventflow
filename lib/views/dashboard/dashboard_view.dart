import 'package:flutter/material.dart';
import '../../services/firestore_service.dart';
import '../../models/event_model.dart';
import '../../models/guest_model.dart';
import '../../models/budget_item_model.dart';
import '../../models/task_model.dart';
import '../../models/timeline_item_model.dart';
import '../events/create_event_view.dart';
import '../../widgets/location_display_text.dart';
import '../timeline/timeline_screen.dart';
import '../venue/venue_screen.dart';
import '../invitations/invitation_screen.dart';
import '../auth/profile_view.dart';
import '../notifications/notification_bell_button.dart';
import '../notifications/notification_screen.dart';
import '../settings/settings_view.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:eventflow/ utils/currency_utils.dart';
import 'package:provider/provider.dart';
import '../../navigation/nav_controller.dart';
import '../../services/preferences_service.dart';
import '../../ utils/event_selection_utils.dart';
import '../../ utils/event_navigation.dart';
import '../../ utils/create_form_feedback.dart';
import '../../ utils/responsive_utils.dart';
import '../../ utils/app_colors.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  bool _moreOptionsExpanded = false;

  static const double _quickActionAspectRatio = 0.72;

  void _toggleMoreOptions() {
    setState(() => _moreOptionsExpanded = !_moreOptionsExpanded);
  }

  void _openFromMore(Widget screen) {
    setState(() => _moreOptionsExpanded = false);
    Navigator.push(context, MaterialPageRoute(builder: (context) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      drawer: _buildDrawer(context),
      body: StreamBuilder<List<EventModel>>(
        stream: _firestoreService.getEventsStream(),
        builder: (context, eventSnapshot) {
          final showLoading =
              eventSnapshot.connectionState == ConnectionState.waiting &&
              !eventSnapshot.hasData;
          if (showLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (eventSnapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  '${'Error'.tr(context)}: ${eventSnapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final events = eventSnapshot.data ?? [];
          final prefs = PreferencesService.instance;
          final activeEvent = resolveActiveEvent(events, prefs);
          if (activeEvent != null) {
            syncSelectedEventId(activeEvent, prefs);
          }

          return ResponsiveUtils.constrainContent(
            context,
            child: Column(
              children: [
                _buildDashboardHeader(context, activeEvent),
                Expanded(
                  child: ListView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.zero,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (activeEvent != null) ...[
                              // Guest List Card (Real Data)
                              StreamBuilder<List<GuestModel>>(
                                stream: _firestoreService.getGuestsStream(),
                                builder: (context, guestSnap) {
                                  final guests = guestSnap.data ?? [];
                                  final currentGuests = guests.length;
                                  final maxCapacity =
                                      activeEvent.totalGuests > 0
                                      ? activeEvent.totalGuests
                                      : 1;
                                  final progress = (currentGuests / maxCapacity)
                                      .clamp(0.0, 1.0);

                                  return _buildGuestCard(
                                    currentGuests,
                                    maxCapacity,
                                    progress,
                                  );
                                },
                              ),
                              const SizedBox(height: 20),

                              // Budget & Tasks Row
                              Row(
                                children: [
                                  // Budget Card (Real Data)
                                  Expanded(
                                    child: StreamBuilder<List<BudgetItemModel>>(
                                      stream: _firestoreService
                                          .getBudgetItemsStream(),
                                      builder: (context, budgetSnap) {
                                        final items = budgetSnap.data ?? [];
                                        final totalSpent = items
                                            .where((item) => item.isPaid)
                                            .fold(
                                              0.0,
                                              (sum, item) => sum + item.amount,
                                            );
                                        final remaining =
                                            activeEvent.budget - totalSpent;
                                        final budgetProgress =
                                            activeEvent.budget > 0
                                            ? (totalSpent / activeEvent.budget)
                                                  .clamp(0.0, 1.0)
                                            : 0.0;

                                        return _buildBudgetCard(
                                          remaining,
                                          budgetProgress,
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 16),

                                  // Tasks Card (Real Data)
                                  Expanded(
                                    child: StreamBuilder<List<TaskModel>>(
                                      stream: _firestoreService
                                          .getTasksStream(),
                                      builder: (context, taskSnap) {
                                        final tasks = taskSnap.data ?? [];
                                        final pendingCount = tasks
                                            .where((t) => !t.isCompleted)
                                            .length;
                                        return _buildTasksCard(pendingCount);
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 32),

                            // Quick Actions Header
                            Row(
                              children: [
                                Container(
                                  width: 4,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE3319D),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Quick Actions'.tr(context),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: context.textColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),

                            // Quick Actions Grid
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _quickActionsGrid(
                                  children: [
                                    _buildActionItem(
                                      Icons.people,
                                      'Guests'.tr(context),
                                      const Color(0xFFF3E8FF),
                                      const Color(0xFF9333EA),
                                      onTap: () => context
                                          .read<NavController>()
                                          .changeTab(1),
                                    ),
                                    _buildActionItem(
                                      Icons.storefront,
                                      'Vendors'.tr(context),
                                      const Color(0xFFF3E8FF),
                                      const Color(0xFF9333EA),
                                      onTap: () => context
                                          .read<NavController>()
                                          .changeTab(2),
                                    ),
                                    _buildActionItem(
                                      Icons.attach_money,
                                      'Budget'.tr(context),
                                      const Color(0xFFDCFCE7),
                                      const Color(0xFF16A34A),
                                      onTap: () => context
                                          .read<NavController>()
                                          .changeTab(3),
                                    ),
                                    _buildActionItem(
                                      Icons.check_circle_outline,
                                      'Tasks'.tr(context),
                                      const Color(0xFFFFEDD5),
                                      const Color(0xFFEA580C),
                                      onTap: () => context
                                          .read<NavController>()
                                          .changeTab(4),
                                    ),
                                    _buildActionItem(
                                      Icons.access_time,
                                      'Timeline'.tr(context),
                                      const Color(0xFFFCE7F3),
                                      const Color(0xFFDB2777),
                                      onTap: () => openEventScreen(
                                        context,
                                        const TimelineScreen(),
                                      ),
                                    ),
                                    _buildActionItem(
                                      Icons.domain,
                                      'Venue'.tr(context),
                                      const Color(0xFFE0E7FF),
                                      const Color(0xFF7C3AF5),
                                      onTap: () => openEventScreen(
                                        context,
                                        const VenueScreen(),
                                      ),
                                    ),
                                    _buildActionItem(
                                      Icons.mail_outline,
                                      'Invite'.tr(context),
                                      const Color(0xFFF3E8FF),
                                      const Color(0xFF9333EA),
                                      onTap: () => openEventScreen(
                                        context,
                                        const InvitationScreen(),
                                      ),
                                    ),
                                    _buildActionItem(
                                      _moreOptionsExpanded
                                          ? Icons.close
                                          : Icons.more_horiz,
                                      _moreOptionsExpanded
                                          ? 'Close'.tr(context)
                                          : 'More'.tr(context),
                                      const Color(0xFFF3F4F6),
                                      const Color(0xFF4B5563),
                                      onTap: _toggleMoreOptions,
                                    ),
                                  ],
                                ),
                                if (_moreOptionsExpanded)
                                  _quickActionsGrid(
                                    children: [
                                      _buildActionItem(
                                        Icons.settings_outlined,
                                        'settings'.tr(context),
                                        const Color(0xFFF3F4F6),
                                        const Color(0xFF4B5563),
                                        onTap: () => _openFromMore(
                                          const SettingsScreen(),
                                        ),
                                      ),
                                      _buildActionItem(
                                        Icons.notifications_none,
                                        'Notifications'.tr(context),
                                        const Color(0xFFFFFBEB),
                                        const Color(0xFFF59E0B),
                                        onTap: () => _openFromMore(
                                          const NotificationScreen(),
                                        ),
                                      ),
                                      _buildActionItem(
                                        Icons.event,
                                        'Create Event'.tr(context),
                                        const Color(0xFFF3E8FF),
                                        const Color(0xFF9333EA),
                                        onTap: () =>
                                            openCreateFormAndShowSuccess(
                                              context,
                                              const CreateEventScreen(),
                                            ),
                                      ),
                                      _buildQuickActionGridSpacer(),
                                    ],
                                  ),
                              ],
                            ),
                            const SizedBox(height: 32),

                            // Timeline Header
                            Row(
                              children: [
                                Container(
                                  width: 4,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF7C3AF5),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Timeline'.tr(context),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: context.textColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),

                            // Timeline Card (Real Data)
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: context.cardColor,
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: [
                                  BoxShadow(
                                    color: Color(0xFF7C3AF5).withOpacity(
                                      context.isDarkMode ? 0.2 : 0.05,
                                    ),
                                    blurRadius: 20,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: StreamBuilder<List<TimelineItemModel>>(
                                stream: _firestoreService.getTimelineStream(),
                                builder: (context, timelineSnap) {
                                  if (!timelineSnap.hasData ||
                                      timelineSnap.data!.isEmpty) {
                                    return Center(
                                      child: Padding(
                                        padding: const EdgeInsets.all(16.0),
                                        child: Text(
                                          'No upcoming timeline items'.tr(
                                            context,
                                          ),
                                          style: TextStyle(
                                            color: context.subtitleColor,
                                          ),
                                        ),
                                      ),
                                    );
                                  }

                                  final items = timelineSnap.data!
                                      .take(3)
                                      .toList(); // Show next 3

                                  return Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ...items.asMap().entries.map((entry) {
                                        final index = entry.key;
                                        final item = entry.value;
                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 24.0,
                                          ),
                                          child: _buildTimelineItem(
                                            time: item.time,
                                            title: item.title,
                                            subtitle: item.location,
                                            isActive: index == 0,
                                          ),
                                        );
                                      }),
                                      const SizedBox(height: 12),
                                      SizedBox(
                                        width: double.infinity,
                                        child: TextButton(
                                          onPressed: () => openEventScreen(
                                            context,
                                            const TimelineScreen(),
                                          ),
                                          style: TextButton.styleFrom(
                                            backgroundColor: context.isDarkMode
                                                ? const Color(0xFF5B21B6)
                                                : const Color(0xFFF3E8FF),
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 16,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                          ),
                                          child: Text(
                                            'View Full Schedule'.tr(context),
                                            style: const TextStyle(
                                              color: Color(0xFF7C3AF5),
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 40),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDashboardHeader(BuildContext context, EventModel? activeEvent) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: AppColors.gradient,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(40),
          bottomRight: Radius.circular(40),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Builder(
                    builder: (context) => GestureDetector(
                      onTap: () => Scaffold.of(context).openDrawer(),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.menu, color: Colors.white),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      const NotificationBellButton(),
                      const SizedBox(width: 12),
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const ProfileScreen(),
                            ),
                          );
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.orange, width: 2),
                          ),
                          child: const Icon(Icons.person, color: Colors.orange),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 32),
              if (activeEvent == null)
                _buildEmptyEventState(context)
              else ...[
                Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.sizeOf(context).width - 48,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Colors.greenAccent,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Active Event'.tr(context).toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: Text(
                    activeEvent.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _eventInfoPill(
                      icon: Icons.calendar_today,
                      child: Text(
                        activeEvent.date,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    _eventInfoPill(
                      icon: Icons.location_on,
                      child: LocationDisplayText(
                        location: activeEvent.location,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyEventState(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Color(
              0xFF7C3AF5,
            ).withOpacity(context.isDarkMode ? 0.2 : 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(
            Icons.event_note,
            size: 64,
            color: const Color(0xFF7C3AF5).withOpacity(0.5),
          ),
          const SizedBox(height: 16),
          Text(
            'No Active Events'.tr(context),
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: context.textColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Create your first event to get started managing guests, tasks, and budget.'
                .tr(context),
            textAlign: TextAlign.center,
            style: TextStyle(color: context.subtitleColor),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => openCreateFormAndShowSuccess(
              context,
              const CreateEventScreen(),
            ),
            icon: const Icon(Icons.add, color: Colors.white),
            label: Text(
              'Create Event'.tr(context),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF7C3AF5),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuestCard(int currentGuests, int maxCapacity, double progress) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Color(
              0xFF7C3AF5,
            ).withOpacity(context.isDarkMode ? 0.2 : 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GUEST LIST'.tr(context),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF9CA3AF),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$currentGuests',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: context.textColor,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6, left: 4),
                      child: Text(
                        '/ $maxCapacity',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF9CA3AF),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 80,
            height: 80,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 8,
                  backgroundColor: context.isDarkMode
                      ? const Color(0xFF333333)
                      : const Color(0xFFE5E7EB),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFF9333EA),
                  ),
                ),
                const Center(
                  child: Icon(
                    Icons.people_alt,
                    color: Color(0xFF9333EA),
                    size: 28,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetCard(double remaining, double progress) {
    return GestureDetector(
      onTap: () => context.read<NavController>().changeTab(3),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: AppColors.gradientColors,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF7C3AF5).withOpacity(0.3),
              blurRadius: 15,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.account_balance_wallet,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'BUDGET'.tr(context),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              formatMoney(context, remaining),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Remaining'.tr(context),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withOpacity(0.8),
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              height: 6,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Color(0xFF7C3AF5).withOpacity(0.2),
                borderRadius: BorderRadius.circular(3),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: progress,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTasksCard(int pendingCount) {
    return GestureDetector(
      onTap: () => context.read<NavController>().changeTab(4),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Color(
                0xFF7C3AF5,
              ).withOpacity(context.isDarkMode ? 0.2 : 0.05),
              blurRadius: 15,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: context.isDarkMode
                        ? const Color(0xFF431407)
                        : const Color(0xFFFFF7ED),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.assignment,
                    color: Color(0xFFF97316),
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              '$pendingCount',
              style: TextStyle(
                color: context.textColor,
                fontSize: 32,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Pending Tasks'.tr(context),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.subtitleColor,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickActionsGrid({required List<Widget> children}) {
    return GridView.count(
      crossAxisCount: ResponsiveUtils.quickActionColumns(context),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 4,
      crossAxisSpacing: 10,
      childAspectRatio: _quickActionAspectRatio,
      children: children,
    );
  }

  Widget _buildQuickActionGridSpacer() {
    return Opacity(
      opacity: 0,
      child: IgnorePointer(
        child: _buildActionItem(
          Icons.more_horiz,
          ' ',
          const Color(0xFFF3F4F6),
          const Color(0xFF4B5563),
        ),
      ),
    );
  }

  Widget _eventInfoPill({required IconData icon, required Widget child}) {
    final maxW = MediaQuery.sizeOf(context).width - 48;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxW * 0.48),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Color(0xFF7C3AF5).withOpacity(0.15),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 14),
            const SizedBox(width: 6),
            Flexible(child: child),
          ],
        ),
      ),
    );
  }

  Widget _buildActionItem(
    IconData icon,
    String label,
    Color bgColor,
    Color iconColor, {
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.isDarkMode ? iconColor.withOpacity(0.2) : bgColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                height: 1.15,
                fontWeight: FontWeight.w600,
                color: context.iconColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineItem({
    required String time,
    required String title,
    required String subtitle,
    bool isActive = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 4),
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: isActive
                ? (context.isDarkMode
                      ? const Color(0xFF5B21B6)
                      : const Color(0xFFF3E8FF))
                : (context.isDarkMode
                      ? const Color(0xFF333333)
                      : const Color(0xFFF3F4F6)),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: isActive
                    ? const Color(0xFF7C3AF5)
                    : const Color(0xFFD1D5DB),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: context.textColor,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              LocationDisplayText(
                location: subtitle,
                style: TextStyle(color: context.subtitleColor, fontSize: 13),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: context.isDarkMode
                ? const Color(0xFF333333)
                : const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            time,
            style: TextStyle(
              color: context.subtitleColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  void _openDrawerScreen(
    Widget screen, {
    bool requiresEvent = false,
    String? onSuccess,
  }) {
    Navigator.pop(context);
    if (requiresEvent) {
      openEventScreen(context, screen);
      return;
    }
    if (onSuccess != null) {
      openCreateFormAndShowSuccess(context, screen);
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (context) => screen));
  }

  Widget _buildDrawer(BuildContext context) {
    return Drawer(
      width: ResponsiveUtils.drawerWidth(context),
      backgroundColor: context.bgColor,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Text(
                'Quick options'.tr(context),
                style: TextStyle(
                  fontSize: ResponsiveUtils.isTablet(context) ? 26 : 24,
                  fontWeight: FontWeight.bold,
                  color: context.textColor,
                ),
              ),
            ),
            // Padding(
            //   padding: const EdgeInsets.symmetric(horizontal: 24),
            //   child: Text(
            //     'More'.tr(context),
            //     style: TextStyle(
            //       fontSize: 12,
            //       fontWeight: FontWeight.w700,
            //       letterSpacing: 0.6,
            //       color: context.subtitleColor,
            //     ),
            //   ),
            // ),
            // const SizedBox(height: 8),
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _buildDrawerItem(
                    Icons.access_time,
                    'Timeline'.tr(context),
                    const Color(0xFFDB2777),
                    onTap: () => _openDrawerScreen(
                      const TimelineScreen(),
                      requiresEvent: true,
                    ),
                  ),
                  _buildDrawerItem(
                    Icons.domain,
                    'Venue'.tr(context),
                    const Color(0xFF7C3AF5),
                    onTap: () => _openDrawerScreen(
                      const VenueScreen(),
                      requiresEvent: true,
                    ),
                  ),
                  _buildDrawerItem(
                    Icons.mail_outline,
                    'Invite'.tr(context),
                    const Color(0xFF9333EA),
                    onTap: () => _openDrawerScreen(
                      const InvitationScreen(),
                      requiresEvent: true,
                    ),
                  ),
                  _buildDrawerItem(
                    Icons.notifications_none,
                    'Notifications'.tr(context),
                    const Color(0xFFF59E0B),
                    onTap: () => _openDrawerScreen(const NotificationScreen()),
                  ),
                  _buildDrawerItem(
                    Icons.person_outline,
                    'Profile'.tr(context),
                    const Color(0xFF7C3AF5),
                    onTap: () => _openDrawerScreen(const ProfileScreen()),
                  ),
                  _buildDrawerItem(
                    Icons.settings_outlined,
                    'settings'.tr(context),
                    const Color(0xFF4B5563),
                    onTap: () => _openDrawerScreen(const SettingsScreen()),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerItem(
    IconData icon,
    String title,
    Color iconColor, {
    VoidCallback? onTap,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: iconColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: context.iconColor,
        ),
      ),
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }
}
