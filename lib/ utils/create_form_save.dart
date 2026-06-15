import 'package:flutter/material.dart';

import 'create_form_feedback.dart';

/// Runs [save], closes the form on success, shows error otherwise.
///
/// When [popResult] is set, its return value is passed to [Navigator.pop] instead
/// of [successMessage] (e.g. return a model when the caller needs the saved item).
Future<void> completeCreateFormSave(
  BuildContext context, {
  required Future<void> Function() save,
  required String successMessage,
  required ValueChanged<bool> setLoading,
  Object? Function()? popResult,
}) async {
  setLoading(true);

  try {
    await save();
  } catch (e) {
    if (!context.mounted) return;
    showCreateFormErrorSnackBar(context, e);
    setLoading(false);
    return;
  }

  if (!context.mounted) return;
  setLoading(false);
  if (!context.mounted) return;
  final result = popResult != null ? popResult() : successMessage;
  Navigator.of(context).pop(result);
}
