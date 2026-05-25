import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/notification_model.dart';
import '../../models/task_model.dart';
import '../../models/guest_model.dart';
import '../../models/vendor_model.dart';
import '../../services/firestore_service.dart';
import '../../MV/settings_controller.dart';
import '../../navigation/bottom_nav.dart';
import '../../navigation/nav_controller.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';
import 'package:eventflow/ utils/currency_utils.dart';
import 'pending_rsvp_sheet.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final Set<String> _processingRsvp = {};
  final Set<String> _optimisticAcceptedGuestIds = {};
  final Set<String> _optimisticDeclinedGuestIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _firestoreService.syncVendorNotificationsOnly();
      _firestoreService.ensureNotificationRecordsExist();
    });
  }

  String? _vendorIdFromNotification(AppNotificationModel notification) {
    if (!notification.isVendor) return null;
    const prefix = 'vendor_';
    if (notification.guestId.startsWith(prefix)) {
      return notification.guestId.substring(prefix.length);
    }
    return null;
  }

  /// Hides vendor alerts when the live vendor is already booked.
  List<AppNotificationModel> _activeVendorNotifications(
    List<AppNotificationModel> notifications,
    List<VendorModel> vendors,
  ) {
    final vendorsById = {for (final v in vendors) v.id: v};
    return notifications.where((notification) {
      if (!notification.isVendorInquiryOrContacted) return false;
      final vendorId = _vendorIdFromNotification(notification);
      if (vendorId == null) return true;
      final vendor = vendorsById[vendorId];
      if (vendor == null) return false;
      return vendor.isPending;
    }).toList();
  }

  List<GuestModel> _sortedPendingGuests(
    List<GuestModel> guests,
    List<AppNotificationModel> notifications,
  ) {
    final pending = guests
        .where((g) => g.status.toLowerCase() == 'pending')
        .where((g) => !_optimisticAcceptedGuestIds.contains(g.id))
        .where((g) => !_optimisticDeclinedGuestIds.contains(g.id))
        .toList();

    final notificationOrder = <String, DateTime>{};
    for (final notification in notifications) {
      if (notification.type == 'rsvp_pending') {
        notificationOrder[notification.guestId] = notification.createdAt;
      }
    }

    pending.sort((a, b) {
      final aTime =
          notificationOrder[a.id] ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime =
          notificationOrder[b.id] ?? DateTime.fromMillisecondsSinceEpoch(0);
      return aTime.compareTo(bTime);
    });

    return pending;
  }

  List<AppNotificationModel> _visiblePendingRsvpNotifications(
    List<AppNotificationModel> notifications,
    Set<String> featuredGuestIds,
  ) {
    return notifications
        .where((n) => n.type == 'rsvp_pending')
        .where((n) => featuredGuestIds.contains(n.guestId))
        .where((n) => !_optimisticAcceptedGuestIds.contains(n.guestId))
        .where((n) => !_optimisticDeclinedGuestIds.contains(n.guestId))
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  void _navigateToTab(int tabIndex) {
    final navController = context.read<NavController>();
    Navigator.pop(context);
    navController.changeTab(tabIndex);
  }

  Future<void> _handleAccept(AppNotificationModel notification) async {
    if (_processingRsvp.contains(notification.id)) return;

    setState(() {
      _processingRsvp.add(notification.id);
      _optimisticAcceptedGuestIds.add(notification.guestId);
    });

    try {
      await _firestoreService.acceptGuestRsvp(
        notification.guestId,
        notification.id,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${notification.guestName} ${'accepted'.tr(context)}'),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _optimisticAcceptedGuestIds.remove(notification.guestId);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${'Failed to accept'.tr(context)}: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _processingRsvp.remove(notification.id));
      }
    }
  }

  Future<void> _handleDecline(AppNotificationModel notification) async {
    if (_processingRsvp.contains(notification.id)) return;

    setState(() {
      _processingRsvp.add(notification.id);
      _optimisticDeclinedGuestIds.add(notification.guestId);
    });

    try {
      await _firestoreService.declineGuestRsvp(
        notification.guestId,
        notification.id,
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _optimisticDeclinedGuestIds.remove(notification.guestId);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${'Failed to decline'.tr(context)}: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _processingRsvp.remove(notification.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();

    return Scaffold(
      backgroundColor: context.isDarkMode
          ? const Color(0xFF121212)
          : const Color(0xFFF8FAFC),
      body: SafeArea(
        child: StreamBuilder<List<TaskModel>>(
          stream: _firestoreService.getTasksStream(),
          builder: (context, taskSnap) {
            return StreamBuilder<List<AppNotificationModel>>(
              stream: _firestoreService.getNotificationsStream(),
              builder: (context, notifSnap) {
                return StreamBuilder<List<GuestModel>>(
                  stream: _firestoreService.getGuestsStream(),
                  builder: (context, guestSnap) {
                    return StreamBuilder<List<VendorModel>>(
                      stream: _firestoreService.getVendorsStream(),
                      builder: (context, vendorSnap) {
                    final tasks = taskSnap.data ?? [];
                    final notifications = notifSnap.data ?? [];
                    final guests = guestSnap.data ?? [];
                    final vendors = vendorSnap.data ?? [];

                    final pendingTasks = tasks
                        .where((t) => !t.isCompleted)
                        .toList()
                      ..sort((a, b) {
                        final priorityOrder = {
                          'High': 0,
                          'Normal': 1,
                          'Low': 2,
                        };
                        return (priorityOrder[a.priority] ?? 1)
                            .compareTo(priorityOrder[b.priority] ?? 1);
                      });

                    final rsvpNotifications = settings.rsvpAlerts
                        ? notifications
                            .where(
                              (n) =>
                                  n.type == 'rsvp_pending' ||
                                  n.type == 'rsvp_declined',
                            )
                            .toList()
                        : <AppNotificationModel>[];

                    final sortedPendingGuests = _sortedPendingGuests(
                      guests,
                      notifications,
                    );
                    final featuredGuestIds = sortedPendingGuests
                        .take(2)
                        .map((g) => g.id)
                        .toSet();
                    final waitlistGuests = sortedPendingGuests.length > 2
                        ? sortedPendingGuests.skip(2).toList()
                        : <GuestModel>[];

                    final featuredPendingNotifications =
                        _visiblePendingRsvpNotifications(
                      rsvpNotifications,
                      featuredGuestIds,
                    );

                    final declinedRsvpNotifications = rsvpNotifications
                        .where((n) => n.type == 'rsvp_declined')
                        .where(
                          (n) => !_optimisticAcceptedGuestIds.contains(n.guestId),
                        )
                        .toList();

                    final budgetNotifications = notifications
                        .where((n) => n.isBudget)
                        .toList();

                    final venueNotifications = notifications
                        .where((n) => n.isVenue)
                        .toList();

                    final vendorNotifications = _activeVendorNotifications(
                      notifications,
                      vendors,
                    );

                    final unreadCount = notifications
                        .where((n) => !n.isRead && !n.isDismissed)
                        .length;

                    final hasRsvpAlerts = featuredPendingNotifications.isNotEmpty ||
                        declinedRsvpNotifications.isNotEmpty ||
                        waitlistGuests.isNotEmpty;

                    return CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(
                          child: _buildTopBar(unreadCount),
                        ),
                        if (settings.taskReminders &&
                            pendingTasks.isNotEmpty) ...[
                          SliverToBoxAdapter(
                            child: _buildSectionTitle(
                              'PRIORITY TASKS'.tr(context),
                            ),
                          ),
                          SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) => _buildTaskCard(
                                pendingTasks[index],
                              ),
                              childCount: pendingTasks.length,
                            ),
                          ),
                        ],
                        if (settings.rsvpAlerts) ...[
                          SliverToBoxAdapter(
                            child: _buildRsvpHeader(
                              context,
                              showClearAll: hasRsvpAlerts,
                            ),
                          ),
                          if (featuredPendingNotifications.isEmpty &&
                              declinedRsvpNotifications.isEmpty &&
                              sortedPendingGuests.isEmpty)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                  vertical: 12,
                                ),
                                child: Text(
                                  'No RSVP alerts'.tr(context),
                                  style: TextStyle(
                                    color: context.subtitleColor,
                                  ),
                                ),
                              ),
                            ),
                          SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                final notification =
                                    featuredPendingNotifications[index];
                                return _buildPendingRsvpCard(notification);
                              },
                              childCount: featuredPendingNotifications.length,
                            ),
                          ),
                          SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) => _buildDeclinedRsvpCard(
                                declinedRsvpNotifications[index],
                              ),
                              childCount: declinedRsvpNotifications.length,
                            ),
                          ),
                          if (waitlistGuests.isNotEmpty)
                            SliverToBoxAdapter(
                              child: _buildWaitlistCard(
                                waitlistGuests.length,
                                waitlistGuests,
                                rsvpNotifications,
                              ),
                            ),
                        ],
                        if (budgetNotifications.isNotEmpty) ...[
                          SliverToBoxAdapter(
                            child: _buildSectionTitle(
                              'BUDGET ALERTS'.tr(context),
                            ),
                          ),
                          SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) => _buildBudgetCard(
                                budgetNotifications[index],
                              ),
                              childCount: budgetNotifications.length,
                            ),
                          ),
                        ],
                        if (venueNotifications.isNotEmpty) ...[
                          SliverToBoxAdapter(
                            child: _buildSectionTitle(
                              'VENUE REMINDERS'.tr(context),
                            ),
                          ),
                          SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) => _buildVenueCard(
                                venueNotifications[index],
                              ),
                              childCount: venueNotifications.length,
                            ),
                          ),
                        ],
                        if (vendorNotifications.isNotEmpty) ...[
                          SliverToBoxAdapter(
                            child: _buildSectionTitle(
                              'VENDOR REMINDERS'.tr(context),
                            ),
                          ),
                          SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) => _buildVendorCard(
                                vendorNotifications[index],
                              ),
                              childCount: vendorNotifications.length,
                            ),
                          ),
                        ],
                        SliverToBoxAdapter(
                          child: _buildBusyModeBanner(settings),
                        ),
                        SliverToBoxAdapter(
                          child: _buildSectionTitle(
                            'QUICK SETTINGS'.tr(context),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: _buildQuickSettings(settings),
                        ),
                        const SliverToBoxAdapter(child: SizedBox(height: 100)),
                      ],
                    );
                      },
                    );
                  },
                );
              },
            );
          },
        ),
      ),
      bottomNavigationBar: BottomNav(
        currentIndex: null,
        onTap: _navigateToTab,
      ),
    );
  }

  Widget _buildTopBar(int unreadCount) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 24, 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: context.cardColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(
                Icons.arrow_back,
                color: context.textColor,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                colors: [Color(0xFF7C3AF5), Color(0xFFE3319D)],
              ).createShader(bounds),
              child: Text(
                'Notifications'.tr(context),
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          if (unreadCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF7C3AF5), Color(0xFFE3319D)],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$unreadCount ${'NEW'.tr(context)}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
          color: context.subtitleColor,
        ),
      ),
    );
  }

  Widget _buildRsvpHeader(BuildContext context, {required bool showClearAll}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'RSVP ALERTS'.tr(context),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
              color: context.subtitleColor,
            ),
          ),
          if (showClearAll)
            GestureDetector(
              onTap: () => _firestoreService.clearAllRsvpNotifications(),
              child: Text(
                'CLEAR ALL'.tr(context),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF7C3AF5),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTaskCard(TaskModel task) {
    final style = _taskStyle(task);
    final dueLabel = _dueDateLabel(task.dueDate);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
      child: Container(
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border(
            left: BorderSide(color: style.accentColor, width: 4),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(context.isDarkMode ? 0.2 : 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: style.iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(style.icon, color: style.accentColor, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            task.title,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: context.textColor,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (dueLabel.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: style.badgeBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              dueLabel,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: style.accentColor,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.access_time,
                          size: 14,
                          color: context.subtitleColor,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            task.description.isNotEmpty
                                ? task.description
                                : '${'Due by'.tr(context)} ${task.dueDate}',
                            style: TextStyle(
                              fontSize: 13,
                              color: context.subtitleColor,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => _firestoreService.updateTask(task.id, {
                  'isCompleted': true,
                  'status': 'Completed',
                }),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: context.isDarkMode
                        ? const Color(0xFF333333)
                        : const Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check,
                    size: 18,
                    color: context.subtitleColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPendingRsvpCard(AppNotificationModel notification) {
    final plusOne = notification.additionalGuests > 0
        ? ' +${notification.additionalGuests}'
        : '';
    final isProcessing = _processingRsvp.contains(notification.id);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(context.isDarkMode ? 0.2 : 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: const Color(0xFFE0F2FE),
                  child: Text(
                    _initials(notification.guestName),
                    style: const TextStyle(
                      color: Color(0xFF0284C7),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${notification.guestName}$plusOne',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: context.textColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${notification.eventName} • ${_timeAgo(notification.createdAt)}',
                        style: TextStyle(
                          fontSize: 13,
                          color: context.subtitleColor,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!notification.isRead)
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFF10B981),
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: isProcessing
                        ? null
                        : () => _handleAccept(notification),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        gradient: isProcessing
                            ? null
                            : const LinearGradient(
                                colors: [Color(0xFF7C3AF5), Color(0xFFE3319D)],
                              ),
                        color: isProcessing ? const Color(0xFFE2E8F0) : null,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(
                        child: isProcessing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Color(0xFF7C3AF5),
                                ),
                              )
                            : Text(
                                'Accept'.tr(context),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GestureDetector(
                    onTap: isProcessing
                        ? null
                        : () => _handleDecline(notification),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: context.isDarkMode
                            ? const Color(0xFF333333)
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(
                        child: Text(
                          'Decline'.tr(context),
                          style: TextStyle(
                            color: context.textColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeclinedRsvpCard(AppNotificationModel notification) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(context.isDarkMode ? 0.2 : 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.person_remove,
                color: Color(0xFFEF4444),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: TextSpan(
                      style: TextStyle(
                        fontSize: 15,
                        color: context.textColor,
                      ),
                      children: [
                        TextSpan(
                          text: notification.guestName,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        TextSpan(text: ' ${'declined'.tr(context)}'),
                      ],
                    ),
                  ),
                  Text(
                    '${notification.eventName} • ${_timeAgo(notification.createdAt)}',
                    style: TextStyle(
                      fontSize: 13,
                      color: context.subtitleColor,
                    ),
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: () =>
                  _firestoreService.dismissNotification(notification.id),
              child: Icon(Icons.close, color: context.subtitleColor, size: 20),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWaitlistCard(
    int count,
    List<GuestModel> pendingGuests,
    List<AppNotificationModel> notifications,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(context.isDarkMode ? 0.2 : 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF3E8FF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.groups,
                color: Color(0xFF9333EA),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${'Waitlist'.tr(context)}: $count ${'new requests'.tr(context)}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: context.textColor,
                ),
              ),
            ),
            GestureDetector(
              onTap: () => PendingRsvpSheet.show(
                context,
                pendingGuests: pendingGuests,
                notifications: notifications,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3E8FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'VIEW'.tr(context),
                  style: const TextStyle(
                    color: Color(0xFF9333EA),
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String? _reminderStatusLabel(String message) {
    const separator = ' • ';
    final index = message.lastIndexOf(separator);
    if (index == -1) return null;
    return message.substring(index + separator.length).trim();
  }

  Widget _buildReminderTypeHighlight(String status) {
    final normalized = status.toLowerCase();
    late String label;
    late Color bg;
    late Color fg;

    if (normalized == 'pending' || normalized == 'contacted') {
      label = 'PENDING REMINDER';
      bg = const Color(0xFFFFFBEB);
      fg = const Color(0xFFB45309);
    } else if (normalized == 'unpaid' || normalized == 'draft') {
      label = 'UNPAID REMINDER';
      bg = const Color(0xFFFFF7ED);
      fg = const Color(0xFFF97316);
    } else {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: fg.withValues(alpha: 0.35)),
      ),
      child: Text(
        label.tr(context),
        style: TextStyle(
          color: fg,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Color _reminderBorderColor(String? status) {
    if (status == null) return const Color(0xFFF97316);
    final normalized = status.toLowerCase();
    if (normalized == 'pending' || normalized == 'contacted') {
      return const Color(0xFFFBBF24);
    }
    return const Color(0xFFF97316);
  }

  Widget _buildReminderStatusChip(String status) {
    final normalized = status.toLowerCase();
    late Color bg;
    late Color fg;

    if (normalized == 'paid' || normalized == 'confirmed') {
      bg = const Color(0xFFECFDF5);
      fg = const Color(0xFF10B981);
    } else if (normalized == 'pending' || normalized == 'contacted') {
      bg = const Color(0xFFFFFBEB);
      fg = const Color(0xFFB45309);
    } else {
      bg = const Color(0xFFFFF7ED);
      fg = const Color(0xFFF97316);
    }

    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status.tr(context),
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildVenueCard(AppNotificationModel notification) {
    final venueId = notification.guestId.replaceFirst('venue_', '');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: const Border(
            left: BorderSide(color: Color(0xFF4F46E5), width: 4),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(context.isDarkMode ? 0.2 : 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFE0E7FF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.domain,
                color: Color(0xFF4F46E5),
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notification.displayTitle,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: context.textColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    notification.displaySubtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: context.subtitleColor,
                    ),
                  ),
                  if (_reminderStatusLabel(notification.message) != null)
                    _buildReminderStatusChip(
                      _reminderStatusLabel(notification.message)!,
                    ),
                ],
              ),
            ),
            GestureDetector(
              onTap: venueId.isEmpty
                  ? null
                  : () => _firestoreService.confirmVenueItem(venueId),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF7C3AF5), Color(0xFFE3319D)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Confirm'.tr(context),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _vendorStatusBorderColor(String? status) {
    switch (status) {
      case 'contacted':
        return const Color(0xFF3B82F6);
      case 'inquiry':
        return const Color(0xFFFBBF24);
      default:
        return const Color(0xFFF59E0B);
    }
  }

  Widget _buildVendorStatusHighlight(String? status) {
    if (status != 'inquiry' && status != 'contacted') {
      return const SizedBox.shrink();
    }

    final isInquiry = status == 'inquiry';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isInquiry ? const Color(0xFFFFFBEB) : const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isInquiry
              ? const Color(0xFFF59E0B).withValues(alpha: 0.35)
              : const Color(0xFF3B82F6).withValues(alpha: 0.35),
        ),
      ),
      child: Text(
        (isInquiry ? 'Inquiry' : 'Contacted').tr(context).toUpperCase(),
        style: TextStyle(
          color: isInquiry ? const Color(0xFFB45309) : const Color(0xFF2563EB),
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Widget _buildVendorStatusChip(String? status) {
    if (status != 'inquiry' && status != 'contacted') {
      return const SizedBox.shrink();
    }

    final isInquiry = status == 'inquiry';
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isInquiry ? const Color(0xFFFFFBEB) : const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        (isInquiry ? 'Inquiry' : 'Contacted').tr(context),
        style: TextStyle(
          color: isInquiry ? const Color(0xFFB45309) : const Color(0xFF2563EB),
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildVendorCard(AppNotificationModel notification) {
    final status = notification.resolvedVendorStatus;
    final borderColor = _vendorStatusBorderColor(status);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border(left: BorderSide(color: borderColor, width: 4)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(context.isDarkMode ? 0.2 : 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: status == 'contacted'
                    ? const Color(0xFFEFF6FF)
                    : const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.storefront_outlined,
                color: status == 'contacted'
                    ? const Color(0xFF3B82F6)
                    : const Color(0xFFF59E0B),
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildVendorStatusHighlight(status),
                  Text(
                    notification.displayTitle,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: context.textColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    notification.displaySubtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: context.subtitleColor,
                    ),
                  ),
                  _buildVendorStatusChip(status),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBudgetCard(AppNotificationModel notification) {
    final isExceeded = notification.type == 'budget_exceeded';
    final statusLabel =
        isExceeded ? null : _reminderStatusLabel(notification.message);
    final accentColor = isExceeded
        ? const Color(0xFFEF4444)
        : _reminderBorderColor(statusLabel);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border(left: BorderSide(color: accentColor, width: 4)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(context.isDarkMode ? 0.2 : 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: accentColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isExceeded
                    ? Icons.warning_amber_rounded
                    : Icons.account_balance_wallet_outlined,
                color: accentColor,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (statusLabel != null)
                    _buildReminderTypeHighlight(statusLabel),
                  Text(
                    notification.displayTitle,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: context.textColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    notification.displaySubtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: context.subtitleColor,
                    ),
                  ),
                  if (statusLabel != null) _buildReminderStatusChip(statusLabel),
                  if (notification.amount > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      formatMoney(context, notification.amount),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: accentColor,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (isExceeded)
              GestureDetector(
                onTap: () => _navigateToTab(3),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'VIEW'.tr(context),
                    style: const TextStyle(
                      color: Color(0xFFEF4444),
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBusyModeBanner(SettingsController settings) {
    if (!settings.busyMode) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBEB),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFEF3C7)),
        ),
        child: Row(
          children: [
            const Icon(Icons.do_not_disturb_on, color: Color(0xFFD97706)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Busy mode is on. Alerts are saved silently without sound.'
                    .tr(context),
                style: const TextStyle(
                  color: Color(0xFF92400E),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickSettings(SettingsController settings) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(context.isDarkMode ? 0.2 : 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            _buildSettingToggle(
              icon: Icons.do_not_disturb_alt_outlined,
              iconColor: const Color(0xFFD97706),
              iconBg: const Color(0xFFFFFBEB),
              title: 'Busy Mode'.tr(context),
              subtitle: 'Silently save alerts while busy'.tr(context),
              value: settings.busyMode,
              onChanged: settings.toggleBusyMode,
            ),
            Divider(height: 1, color: context.isDarkMode ? Colors.white12 : Colors.black12),
            _buildSettingToggle(
              icon: Icons.notifications_active_outlined,
              iconColor: const Color(0xFF7C3AF5),
              iconBg: const Color(0xFFF3E8FF),
              title: 'Push Notifications'.tr(context),
              subtitle: 'Alerts on lock screen'.tr(context),
              value: settings.pushNotifications,
              onChanged: settings.togglePushNotifications,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingToggle({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String subtitle,
    required bool value,
    required Future<void> Function(bool) onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: context.textColor,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    color: context.subtitleColor,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: (val) => onChanged(val),
            activeColor: Colors.white,
            activeTrackColor: const Color(0xFF7C3AF5),
          ),
        ],
      ),
    );
  }

  String _initials(String name) {
    if (name.trim().isEmpty) return '?';
    final parts = name.trim().split(' ');
    if (parts.length > 1) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return name[0].toUpperCase();
  }

  String _timeAgo(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);
    if (diff.inMinutes < 1) return 'Just now'.tr(context);
    if (diff.inHours < 1) return '${diff.inMinutes}m ${'ago'.tr(context)}';
    if (diff.inHours < 24) return '${diff.inHours}h ${'ago'.tr(context)}';
    if (diff.inDays < 7) return '${diff.inDays}d ${'ago'.tr(context)}';
    return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
  }

  String _dueDateLabel(String dueDate) {
    if (dueDate.isEmpty) return '';
    final now = DateTime.now();
    final parsed = _parseDueDate(dueDate, now.year);
    if (parsed == null) return dueDate.toUpperCase();

    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(parsed.year, parsed.month, parsed.day);
    final diff = due.difference(today).inDays;

    if (diff == 0) return 'TODAY'.tr(context);
    if (diff == 1) return 'TOMORROW'.tr(context);
    if (diff > 1 && diff < 7) {
      const days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
      return days[parsed.weekday - 1];
    }
    return dueDate.toUpperCase();
  }

  DateTime? _parseDueDate(String dueDate, int year) {
    const months = {
      'Jan': 1, 'Feb': 2, 'Mar': 3, 'Apr': 4, 'May': 5, 'Jun': 6,
      'Jul': 7, 'Aug': 8, 'Sep': 9, 'Oct': 10, 'Nov': 11, 'Dec': 12,
    };
    final parts = dueDate.trim().split(' ');
    if (parts.length != 2) return null;
    final month = months[parts[0]];
    final day = int.tryParse(parts[1]);
    if (month == null || day == null) return null;
    return DateTime(year, month, day);
  }

  _TaskStyle _taskStyle(TaskModel task) {
    final category = task.category.toLowerCase();
    if (task.priority == 'High' || category.contains('payment') || category.contains('budget')) {
      return _TaskStyle(
        accentColor: const Color(0xFFEF4444),
        iconBg: const Color(0xFFFEE2E2),
        badgeBg: const Color(0xFFFEE2E2),
        icon: Icons.assignment,
      );
    }
    if (category.contains('security') || category.contains('vendor')) {
      return _TaskStyle(
        accentColor: const Color(0xFFF59E0B),
        iconBg: const Color(0xFFFFFBEB),
        badgeBg: const Color(0xFFFFFBEB),
        icon: Icons.shield_outlined,
      );
    }
    return _TaskStyle(
      accentColor: const Color(0xFF3B82F6),
      iconBg: const Color(0xFFEFF6FF),
      badgeBg: const Color(0xFFEFF6FF),
      icon: Icons.campaign_outlined,
    );
  }
}

class _TaskStyle {
  final Color accentColor;
  final Color iconBg;
  final Color badgeBg;
  final IconData icon;

  _TaskStyle({
    required this.accentColor,
    required this.iconBg,
    required this.badgeBg,
    required this.icon,
  });
}
