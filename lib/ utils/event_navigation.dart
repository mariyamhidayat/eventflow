import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../exceptions/event_required_exception.dart';
import '../widgets/event_required_gate.dart';
import '../ utils/app_translations.dart';

/// Opens an event-dependent screen, gated when no event exists.
void openEventScreen(BuildContext context, Widget screen) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => EventRequiredGate(
        showBackButton: true,
        child: screen,
      ),
    ),
  );
}

/// User-facing message for save failures, including missing event.
String eventSaveErrorMessage(BuildContext context, Object error) {
  if (error is EventRequiredException) {
    return 'Please create an event first.'.tr(context);
  }
  if (error is StateError) {
    return error.message;
  }
  if (error is FirebaseException) {
    switch (error.code) {
      case 'unavailable':
        return 'Could not reach Firebase. Check your internet connection and try again.'
            .tr(context);
      case 'permission-denied':
        return 'You do not have permission to save. Please sign in again.'
            .tr(context);
      default:
        return error.message ??
            'Firebase save failed. Please try again.'.tr(context);
    }
  }
  final text = error.toString();
  if (text.startsWith('Exception: ')) {
    return text.replaceFirst('Exception: ', '');
  }
  return text;
}
