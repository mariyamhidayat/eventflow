import 'dart:io';

void main() {
  final dir = Directory('lib/views');
  final files = dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'));
  for (final file in files) {
    String content = file.readAsStringSync();
    bool changed = false;
    // Skip settings_view.dart as it has its own complex local translations we'll refactor manually later
    // Skip dashboard_view.dart as we already did it
    if (file.path.contains('settings_view.dart')) continue;
    // Add imports if needed
    if (!content.contains('theme_utils.dart') &&
        (content.contains('const Color(0xFFF7F7F9)') ||
            content.contains('Colors.white') ||
            content.contains('0xFF1F2937'))) {
      content = content.replaceFirst(
        "import 'package:flutter/material.dart';",
        "import 'package:flutter/material.dart';\nimport '../../utils/theme_utils.dart';\nimport '../../utils/app_translations.dart';",
      );
      changed = true;
    }
    // Replace typical colors
    final replacements = {
      'const Color(0xFFF7F7F9)': 'context.bgColor',
      'const Color(0xFFF8FAFC)': 'context.bgColor',
      'const Color(0xFF1F2937)': 'context.textColor',
      'const Color(0xFF0F172A)': 'context.textColor',
      'const Color(0xFF6B7280)': 'context.subtitleColor',
      'const Color(0xFF4B5563)': 'context.iconColor',
      'backgroundColor: Colors.white': 'backgroundColor: context.cardColor',
      'color: Colors.white, // card': 'color: context.cardColor,',
    };
    replacements.forEach((key, value) {
      if (content.contains(key)) {
        content = content.replaceAll(key, value);
        changed = true;
      }
    });
    // Replace 'Guests', 'Tasks', etc. with tr(context)
    final textReplacements = [
      'Guests',
      'Tasks',
      'Timeline',
      'Budget',
      'Vendors',
      'Venue',
      'Settings',
      'New Event',
      'Profile',
      'Edit Profile',
      'Change Password',
      'Save Changes',
      'Delete',
      'Cancel',
      'Submit',
      'Yes',
      'No',
    ];
    for (final text in textReplacements) {
      // Very basic regex to replace exact strings inside Text()
      // Text('Timeline') -> Text('Timeline'.tr(context))
      final pattern = "Text('$text'";
      final pattern2 = "Text(\n      '$text'";
      final pattern3 = "Text(\n        '$text'";

      if (content.contains(pattern)) {
        content = content.replaceAll(pattern, "Text('$text'.tr(context)");
        changed = true;
      }
      if (content.contains(pattern2)) {
        content = content.replaceAll(
          pattern2,
          "Text(\n      '$text'.tr(context)",
        );
        changed = true;
      }
      if (content.contains(pattern3)) {
        content = content.replaceAll(
          pattern3,
          "Text(\n        '$text'.tr(context)",
        );
        changed = true;
      }
    }
    if (changed) {
      file.writeAsStringSync(content);
      print('Updated \${file.path}');
    }
  }
}
