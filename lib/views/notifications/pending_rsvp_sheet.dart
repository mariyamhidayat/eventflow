import 'package:flutter/material.dart';
import '../../models/guest_model.dart';
import '../../models/notification_model.dart';
import '../../services/firestore_service.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';

class PendingRsvpSheet extends StatefulWidget {
  final List<GuestModel> pendingGuests;
  final List<AppNotificationModel> notifications;

  const PendingRsvpSheet({
    super.key,
    required this.pendingGuests,
    required this.notifications,
  });

  static Future<void> show(
    BuildContext context, {
    required List<GuestModel> pendingGuests,
    required List<AppNotificationModel> notifications,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PendingRsvpSheet(
        pendingGuests: pendingGuests,
        notifications: notifications,
      ),
    );
  }

  @override
  State<PendingRsvpSheet> createState() => _PendingRsvpSheetState();
}

class _PendingRsvpSheetState extends State<PendingRsvpSheet> {
  final FirestoreService _firestoreService = FirestoreService();
  final Set<String> _processing = {};
  final Set<String> _removedGuestIds = {};

  String? _notificationIdForGuest(String guestId) {
    for (final n in widget.notifications) {
      if (n.guestId == guestId && n.type == 'rsvp_pending') {
        return n.id;
      }
    }
    return null;
  }

  Future<void> _accept(GuestModel guest) async {
    if (_processing.contains(guest.id)) return;
    setState(() {
      _processing.add(guest.id);
      _removedGuestIds.add(guest.id);
    });
    try {
      final notificationId = _notificationIdForGuest(guest.id);
      if (notificationId != null) {
        await _firestoreService.acceptGuestRsvp(guest.id, notificationId);
      } else {
        await _firestoreService.acceptGuestById(guest.id);
      }
      if (mounted && _visibleGuests.isEmpty) {
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _removedGuestIds.remove(guest.id));
      }
    } finally {
      if (mounted) setState(() => _processing.remove(guest.id));
    }
  }

  Future<void> _decline(GuestModel guest) async {
    if (_processing.contains(guest.id)) return;
    setState(() {
      _processing.add(guest.id);
      _removedGuestIds.add(guest.id);
    });
    try {
      final notificationId = _notificationIdForGuest(guest.id);
      if (notificationId != null) {
        await _firestoreService.declineGuestRsvp(guest.id, notificationId);
      } else {
        await _firestoreService.declineGuestById(guest.id);
      }
      if (mounted && _visibleGuests.isEmpty) {
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _removedGuestIds.remove(guest.id));
      }
    } finally {
      if (mounted) setState(() => _processing.remove(guest.id));
    }
  }

  List<GuestModel> get _visibleGuests => widget.pendingGuests
      .where((guest) => !_removedGuestIds.contains(guest.id))
      .toList();

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.75;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        constraints: BoxConstraints(maxHeight: maxHeight),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: context.subtitleColor.withOpacity(0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${'Waitlist'.tr(context)} (${_visibleGuests.length})',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: context.textColor,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close, color: context.subtitleColor),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: _visibleGuests.length,
                itemBuilder: (context, index) {
                  final guest = _visibleGuests[index];
                  return _PendingGuestCard(
                    guest: guest,
                    isProcessing: _processing.contains(guest.id),
                    onAccept: () => _accept(guest),
                    onDecline: () => _decline(guest),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingGuestCard extends StatelessWidget {
  final GuestModel guest;
  final bool isProcessing;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  const _PendingGuestCard({
    required this.guest,
    required this.isProcessing,
    required this.onAccept,
    required this.onDecline,
  });

  @override
  Widget build(BuildContext context) {
    final plusOne =
        guest.additionalGuests > 0 ? ' +${guest.additionalGuests}' : '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.isDarkMode
            ? const Color(0xFF2D1B4E)
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: context.isDarkMode
              ? const Color(0xFF333333)
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: const Color(0xFFF3E8FF),
                child: Text(
                  guest.initials,
                  style: const TextStyle(
                    color: Color(0xFF9333EA),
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
                      '${guest.name}$plusOne',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: context.textColor,
                      ),
                    ),
                    if (guest.dietaryRequirements != null &&
                        guest.dietaryRequirements!.isNotEmpty)
                      Text(
                        guest.dietaryRequirements!,
                        style: TextStyle(
                          fontSize: 13,
                          color: context.subtitleColor,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: isProcessing ? null : onAccept,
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
                              child: CircularProgressIndicator(strokeWidth: 2),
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
                  onTap: isProcessing ? null : onDecline,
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
    );
  }
}
