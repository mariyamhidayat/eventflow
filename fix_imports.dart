import 'dart:io';

void main() {
  final dir = Directory('lib/views');
  final files = dir.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));

  for (final file in files) {
    String content = file.readAsStringSync();
    bool changed = false;

    // 1. Fix broken relative imports
    if (content.contains('../../utils/theme_utils.dart') || content.contains('../../utils/app_translations.dart')) {
      content = content.replaceAll('../../utils/theme_utils.dart', 'package:eventflow/utils/theme_utils.dart');
      content = content.replaceAll('../../utils/app_translations.dart', 'package:eventflow/utils/app_translations.dart');
      changed = true;
    }

    // 2. Ensure every file that uses .tr(context) or context.bgColor has the right imports
    if ((content.contains('.tr(context)') || content.contains('context.bgColor') || content.contains('context.cardColor') || content.contains('context.textColor') || content.contains('context.subtitleColor') || content.contains('context.iconColor')) && !content.contains('app_translations.dart')) {
      content = content.replaceFirst(
        "import 'package:flutter/material.dart';",
        "import 'package:flutter/material.dart';\nimport 'package:eventflow/utils/theme_utils.dart';\nimport 'package:eventflow/utils/app_translations.dart';"
      );
      changed = true;
    }

    if (changed) {
      file.writeAsStringSync(content);
      print('Fixed imports in \${file.path}');
    }
  }
}
