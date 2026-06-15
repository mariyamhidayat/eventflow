import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../MV/settings_controller.dart';
import '../../services/firestore_service.dart';
import '../../services/notification_sound_service.dart';
import '../../models/notification_model.dart';

/// Plays sound only when a brand-new alert arrives in Firestore — not when
/// opening the notifications screen or re-syncing existing records.
class InAppNotificationListener extends StatefulWidget {
  final Widget child;

  const InAppNotificationListener({super.key, required this.child});

  @override
  State<InAppNotificationListener> createState() =>
      _InAppNotificationListenerState();
}

class _InAppNotificationListenerState extends State<InAppNotificationListener> {
  final FirestoreService _firestoreService = FirestoreService();
  final Set<String> _knownNotificationIds = {};
  late final DateTime _listenerStartedAt;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _listenerStartedAt = DateTime.now();
  }

  void _handleNotifications(List<AppNotificationModel> notifications) {
    if (!mounted) return;

    final settings = context.read<SettingsController>();
    final active = notifications.where((n) => !n.isDismissed).toList();
    final activeIds = active.map((n) => n.id).toSet();

    if (!_initialized) {
      _knownNotificationIds.addAll(activeIds);
      _initialized = true;
      return;
    }

    // Only alerts created after the app session started (e.g. RSVP just now,
    // vendor inquiry sync, budget alert) — not old records on screen open.
    final freshlyArrived = active.where((n) {
      if (n.isVenue) return false;
      if (_knownNotificationIds.contains(n.id)) return false;
      if (n.isRead) return false;
      return n.createdAt.isAfter(
        _listenerStartedAt.subtract(const Duration(seconds: 3)),
      );
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    if (freshlyArrived.isNotEmpty &&
        settings.pushNotifications &&
        !settings.busyMode) {
      final latest = freshlyArrived.first;

      NotificationSoundService.playRandomAlert(
        enabled: settings.pushNotifications,
        busyMode: settings.busyMode,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          backgroundColor: const Color(0xFF7C3AF5),
          duration: const Duration(seconds: 4),
          content: Row(
            children: [
              const Icon(
                Icons.notifications_active,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _alertMessage(latest),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      );
    }

    _knownNotificationIds
      ..clear()
      ..addAll(activeIds);
  }

  String _alertMessage(AppNotificationModel latest) {
    if (latest.isVenue) return 'Venue: ${latest.displayTitle}';
    if (latest.isVendor) return 'Vendor: ${latest.displayTitle}';
    if (latest.isBudget) {
      return '${latest.displayTitle}: ${latest.displaySubtitle}';
    }
    if (latest.type == 'rsvp_pending') {
      return 'New RSVP: ${latest.displayTitle}';
    }
    return latest.displayTitle;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<AppNotificationModel>>(
      stream: _firestoreService.getNotificationsStream(),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _handleNotifications(snapshot.data!);
          });
        }
        return widget.child;
      },
    );
  }
}
