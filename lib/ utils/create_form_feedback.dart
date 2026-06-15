import 'package:flutter/material.dart';
import '../exceptions/event_required_exception.dart';
import 'app_messenger.dart';
import 'app_translations.dart';
import 'event_navigation.dart';

/// Translation keys returned from create forms on successful save.
abstract final class CreateFormMessages {
  static const eventCreated = 'Event Created Successfully!';
  static const eventUpdated = 'Event updated successfully';
  static const eventDeleted = 'Event deleted successfully';
  static const guestAdded = 'Guest added successfully';
  static const vendorAdded = 'Vendor added successfully';
  static const vendorUpdated = 'Vendor updated successfully';
  static const budgetEntryAdded = 'Budget entry added successfully';
  static const taskAdded = 'Task added successfully';
  static const timelineItemAdded = 'Timeline item added successfully';
  static const venueAdded = 'Venue added successfully';
  static const venueUpdated = 'Venue updated successfully';
}

/// Shows a save error on the create form screen.
void showCreateFormErrorSnackBar(BuildContext context, Object error) {
  _showSnackBar(
    context: context,
    message: eventSaveErrorMessage(context, error),
    backgroundColor:
        error is EventRequiredException ? Colors.orange : Colors.red,
    duration: const Duration(seconds: 4),
  );
}

/// Shows a one-time success message on the list screen after pop.
void showCreateFormSuccessSnackBar(BuildContext context, String messageKey) {
  _showSnackBar(
    context: context,
    message: messageKey.tr(context),
    backgroundColor: Colors.green,
  );
}

void _showSnackBar({
  required BuildContext context,
  required String message,
  required Color backgroundColor,
  Duration duration = const Duration(seconds: 3),
}) {
  showAppSnackBar(
    context,
    message: message,
    backgroundColor: backgroundColor,
    duration: duration,
  );
}

/// Opens a create form and shows success feedback on the caller screen.
Future<void> openCreateFormAndShowSuccess(
  BuildContext context,
  Widget screen,
) async {
  final result = await Navigator.push<String>(
    context,
    MaterialPageRoute(builder: (_) => screen),
  );
  if (!context.mounted || result == null || result.isEmpty) return;

  // Wait until the add screen route is fully popped before showing feedback.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) return;
    showCreateFormSuccessSnackBar(context, result);
  });
}
