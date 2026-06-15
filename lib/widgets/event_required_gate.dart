import 'package:flutter/material.dart';
import '../models/event_model.dart';
import '../services/firestore_service.dart';
import '../services/preferences_service.dart';
import '../ utils/app_colors.dart';
import '../ utils/create_form_feedback.dart';
import '../ utils/app_translations.dart';
import '../ utils/event_selection_utils.dart';
import '../ utils/theme_utils.dart';
import '../views/events/create_event_view.dart';

/// Blocks [child] until the user has at least one active event.
class EventRequiredGate extends StatelessWidget {
  final Widget child;
  final bool showBackButton;

  const EventRequiredGate({
    super.key,
    required this.child,
    this.showBackButton = false,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<EventModel>>(
      stream: FirestoreService().getEventsStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return Scaffold(
            backgroundColor: context.bgColor,
            body: const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          );
        }

        final events = snapshot.data ?? [];
        final activeEvent = resolveActiveEvent(
          events,
          PreferencesService.instance,
        );

        if (activeEvent == null) {
          return EventRequiredEmptyScreen(showBackButton: showBackButton);
        }

        return child;
      },
    );
  }
}

/// Full-screen prompt shown when event-related features are blocked.
class EventRequiredEmptyScreen extends StatelessWidget {
  final bool showBackButton;

  const EventRequiredEmptyScreen({
    super.key,
    this.showBackButton = false,
  });

  Future<void> _openCreateEvent(BuildContext context) async {
    await openCreateFormAndShowSuccess(context, const CreateEventScreen());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: showBackButton
          ? AppBar(
              backgroundColor: context.bgColor,
              elevation: 0,
              leading: IconButton(
                icon: Icon(Icons.arrow_back, color: context.textColor),
                onPressed: () => Navigator.maybePop(context),
              ),
            )
          : null,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  gradient: AppColors.gradient,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.25),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.event_note,
                  color: Colors.white,
                  size: 40,
                ),
              ),
              const SizedBox(height: 28),
              Text(
                'Please create an event first.'.tr(context),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: context.textColor,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Create your first event to manage guests, vendors, budget, and more.'
                    .tr(context),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  color: context.subtitleColor,
                ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _openCreateEvent(context),
                  icon: const Icon(Icons.add, color: Colors.white),
                  label: Text(
                    'Create Event'.tr(context),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
