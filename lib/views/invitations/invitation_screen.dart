import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/event_model.dart';
import '../../services/firestore_service.dart';
import 'package:eventflow/ utils/theme_utils.dart';
import 'package:eventflow/ utils/app_translations.dart';

class InvitationScreen extends StatefulWidget {
  const InvitationScreen({super.key});

  @override
  State<InvitationScreen> createState() => _InvitationScreenState();
}

class _InvitationScreenState extends State<InvitationScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final TextEditingController _messageController = TextEditingController();
  final FocusNode _messageFocus = FocusNode();

  StreamSubscription<List<EventModel>>? _eventSub;
  Timer? _saveDebounce;

  String? _loadedEventId;
  EventModel? _currentEvent;
  bool _isInitialLoading = true;
  bool _isSaving = false;
  bool _hasSaved = false;
  bool _sharingWhatsApp = false;
  bool _sharingEmail = false;

  @override
  void initState() {
    super.initState();
    _eventSub = _firestoreService.getEventsStream().listen(
      _onEventsUpdated,
      onError: (_) {
        if (mounted) setState(() => _isInitialLoading = false);
      },
    );
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    _saveDebounce?.cancel();
    _messageController.dispose();
    _messageFocus.dispose();
    super.dispose();
  }

  void _onEventsUpdated(List<EventModel> events) {
    if (!mounted) return;

    if (events.isEmpty) {
      setState(() {
        _currentEvent = null;
        _isInitialLoading = false;
      });
      return;
    }

    final event = events.first;

    if (_loadedEventId != event.id) {
      _loadedEventId = event.id;
      _currentEvent = event;
      _hydrateMessageFromEvent(event);
      setState(() => _isInitialLoading = false);
      return;
    }

    _currentEvent = event;

    // Ignore Firestore echo while user is typing — prevents blink/reset.
    if (_messageFocus.hasFocus) {
      if (_isInitialLoading) {
        setState(() => _isInitialLoading = false);
      }
      return;
    }

    final remoteMessage = event.invitationMessage.trim();
    if (remoteMessage.isNotEmpty &&
        remoteMessage != _messageController.text.trim()) {
      _messageController.text = remoteMessage;
    }

    if (_isInitialLoading) {
      setState(() => _isInitialLoading = false);
    }
  }

  String _buildDefaultMessage(EventModel event) {
    final locationPart = event.location.isNotEmpty && event.location != 'TBD'
        ? ' at ${event.location}'
        : '';
    return 'Join us for ${event.title}! We are excited to celebrate with you$locationPart on ${event.date}. Please RSVP at your earliest convenience.';
  }

  void _hydrateMessageFromEvent(EventModel event) {
    final message = event.invitationMessage.trim().isNotEmpty
        ? event.invitationMessage
        : _buildDefaultMessage(event);

    _messageController.text = message;
    _messageController.selection = TextSelection.collapsed(
      offset: message.length,
    );

    if (event.invitationMessage.trim().isEmpty) {
      unawaited(_saveMessage(event.id, message, showFeedback: false));
    }
  }

  void _scheduleSave(String eventId) {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 800), () {
      _saveMessage(eventId, _messageController.text, showFeedback: true);
    });
  }

  Future<void> _saveMessage(
    String eventId,
    String message, {
    required bool showFeedback,
  }) async {
    if (showFeedback && mounted) {
      setState(() {
        _isSaving = true;
        _hasSaved = false;
      });
    }

    try {
      await _firestoreService.saveInvitationMessage(eventId, message);
      if (showFeedback && mounted) {
        setState(() {
          _isSaving = false;
          _hasSaved = true;
        });
      }
    } catch (_) {
      if (showFeedback && mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save invitation'.tr(context))),
        );
      }
    }
  }

  void _insertEmoji(String emoji) {
    final text = _messageController.text;
    final selection = _messageController.selection;
    final start = selection.start >= 0 ? selection.start : text.length;
    final end = selection.end >= 0 ? selection.end : text.length;
    final updated = text.replaceRange(start, end, emoji);
    _messageController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
    if (_currentEvent != null) {
      _scheduleSave(_currentEvent!.id);
    }
  }

  void _applyEventTemplate() {
    final event = _currentEvent;
    if (event == null) return;
    final message = _buildDefaultMessage(event);
    _messageController.text = message;
    _scheduleSave(event.id);
  }

  Future<bool> _tryLaunch(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  Future<void> _shareViaWhatsApp(String eventId, String message) async {
    if (_sharingWhatsApp || message.isEmpty) return;
    setState(() => _sharingWhatsApp = true);

    try {
      unawaited(_saveMessage(eventId, message, showFeedback: false));

      final encoded = Uri.encodeComponent(message);
      final candidates = [
        Uri.parse('whatsapp://send?text=$encoded'),
        Uri.parse('https://api.whatsapp.com/send?text=$encoded'),
        Uri.parse('https://wa.me/?text=$encoded'),
      ];

      for (final uri in candidates) {
        if (await canLaunchUrl(uri) && await _tryLaunch(uri)) {
          unawaited(_firestoreService.logInvitationShare(eventId, 'whatsapp'));
          return;
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open WhatsApp'.tr(context))),
        );
      }
    } finally {
      if (mounted) setState(() => _sharingWhatsApp = false);
    }
  }

  Future<void> _shareViaEmail(
    String eventId,
    String message,
    String title,
  ) async {
    if (_sharingEmail || message.isEmpty) return;
    setState(() => _sharingEmail = true);

    try {
      unawaited(_saveMessage(eventId, message, showFeedback: false));

      final subject = 'Invitation: $title';
      final gmailUri = Uri.parse(
        'googlegmail://co?subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(message)}',
      );
      final mailtoUri = Uri(
        scheme: 'mailto',
        queryParameters: {
          'subject': subject,
          'body': message,
        },
      );

      if (await canLaunchUrl(gmailUri) && await _tryLaunch(gmailUri)) {
        unawaited(_firestoreService.logInvitationShare(eventId, 'email'));
        return;
      }

      if (await canLaunchUrl(mailtoUri) && await _tryLaunch(mailtoUri)) {
        unawaited(_firestoreService.logInvitationShare(eventId, 'email'));
        return;
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open email'.tr(context))),
        );
      }
    } finally {
      if (mounted) setState(() => _sharingEmail = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isInitialLoading) {
      return Scaffold(
        backgroundColor: context.bgColor,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_currentEvent == null) {
      return Scaffold(
        backgroundColor: context.bgColor,
        body: SafeArea(child: _buildNoEventState()),
      );
    }

    final event = _currentEvent!;

    return Scaffold(
      backgroundColor: context.isDarkMode
          ? const Color(0xFF1A0B2E)
          : const Color(0xFFF8FAFC),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              const SizedBox(height: 28),
              _buildSectionLabel('INVITATION MESSAGE'.tr(context)),
              const SizedBox(height: 12),
              _buildMessageCard(event.id),
              const SizedBox(height: 28),
              _buildSectionLabel('SHARE OPTIONS'.tr(context)),
              const SizedBox(height: 12),
              _buildWhatsAppButton(event),
              const SizedBox(height: 14),
              _buildEmailButton(event),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNoEventState() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          _buildHeader(showBackOnly: true),
          const Spacer(),
          Icon(Icons.event_busy, size: 64, color: context.subtitleColor),
          const SizedBox(height: 16),
          Text(
            'No Active Events'.tr(context),
            style: TextStyle(
              fontSize: 18,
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
          const Spacer(),
        ],
      ),
    );
  }

  Widget _buildHeader({bool showBackOnly = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: context.cardColor,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Color(0xFF7C3AF5).withValues(alpha: 0.06),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(Icons.arrow_back, color: context.textColor, size: 20),
          ),
        ),
        if (!showBackOnly) ...[
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${'Manage'.tr(context)} ',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        height: 1.1,
                        color: context.textColor,
                      ),
                    ),
                    ShaderMask(
                      shaderCallback: (bounds) => const LinearGradient(
                        colors: [Color(0xFF7C3AF5), Color(0xFFE3319D)],
                      ).createShader(bounds),
                      child: Text(
                        'Invitations'.tr(context),
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          height: 1.1,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Draft your message and share with guests.'.tr(context),
                  style: TextStyle(
                    fontSize: 15,
                    color: context.subtitleColor,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSectionLabel(String label) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
        color: context.subtitleColor,
      ),
    );
  }

  Widget _buildMessageCard(String eventId) {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF7C3AF5).withValues(
              alpha: context.isDarkMode ? 0.2 : 0.04,
            ),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          TextField(
            controller: _messageController,
            focusNode: _messageFocus,
            maxLines: 6,
            minLines: 6,
            onChanged: (_) => _scheduleSave(eventId),
            style: TextStyle(
              fontSize: 16,
              height: 1.5,
              color: context.textColor,
            ),
            decoration: InputDecoration(
              hintText: 'Write your invitation message...'.tr(context),
              hintStyle: TextStyle(
                color: context.subtitleColor.withValues(alpha: 0.7),
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 20, 16),
            child: Row(
              children: [
                _buildMessageToolButton(
                  icon: Icons.emoji_emotions_outlined,
                  onTap: () => _insertEmoji('🎉'),
                ),
                const SizedBox(width: 8),
                _buildMessageToolButton(
                  icon: Icons.auto_awesome,
                  onTap: _applyEventTemplate,
                ),
                const Spacer(),
                if (_saveStatusLabel().isNotEmpty) ...[
                  Text(
                    _saveStatusLabel(),
                    style: TextStyle(
                      fontSize: 12,
                      color: _hasSaved
                          ? const Color(0xFF10B981)
                          : context.subtitleColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                ListenableBuilder(
                  listenable: _messageController,
                  builder: (context, _) {
                    return Text(
                      '${_messageController.text.characters.length} ${'chars'.tr(context)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.subtitleColor,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _saveStatusLabel() {
    if (_isSaving) return 'Saving...'.tr(context);
    if (_hasSaved) return 'Saved'.tr(context);
    return '';
  }

  Widget _buildMessageToolButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: context.isDarkMode
              ? const Color(0xFF3D2963)
              : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 18, color: context.subtitleColor),
      ),
    );
  }

  Widget _buildWhatsAppButton(EventModel event) {
    return _ShareOptionButton(
      gradient: const LinearGradient(
        colors: [Color(0xFF22C55E), Color(0xFF16A34A)],
      ),
      icon: Icons.chat_bubble_outline,
      title: 'Send via WhatsApp'.tr(context),
      subtitle: 'Fastest response'.tr(context),
      isLoading: _sharingWhatsApp,
      onTap: () => _shareViaWhatsApp(event.id, _messageController.text.trim()),
    );
  }

  Widget _buildEmailButton(EventModel event) {
    return _ShareOptionButton(
      gradient: const LinearGradient(
        colors: [Color(0xFF7C3AF5), Color(0xFFE3319D)],
      ),
      icon: Icons.mail_outline,
      title: 'Send via Email'.tr(context),
      subtitle: 'Best for formal invites'.tr(context),
      isLoading: _sharingEmail,
      onTap: () => _shareViaEmail(
        event.id,
        _messageController.text.trim(),
        event.title,
      ),
    );
  }
}

class _ShareOptionButton extends StatelessWidget {
  final LinearGradient gradient;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool isLoading;

  const _ShareOptionButton({
    required this.gradient,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isLoading ? null : onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: gradient.colors.first.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              if (isLoading)
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              else
                Icon(
                  Icons.arrow_forward,
                  color: Colors.white.withValues(alpha: 0.9),
                  size: 22,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
