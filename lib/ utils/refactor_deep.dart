import 'dart:io';

void main() {
  final dir = Directory('lib/views');
  final files = dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'));
  int totalChanged = 0;
  for (final file in files) {
    // Skip already manually handled complex files or splash screen
    if (file.path.contains('splash_screen.dart') ||
        file.path.contains('dashboard_view.dart') ||
        file.path.contains('settings_view.dart')) {
      continue;
    }
    String content = file.readAsStringSync();
    String original = content;
    // 1. Ensure imports
    if (!content.contains('app_translations.dart') &&
        !content.contains('theme_utils.dart')) {
      content = content.replaceFirst(
        "import 'package:flutter/material.dart';",
        "import 'package:flutter/material.dart';\nimport 'package:eventflow/utils/theme_utils.dart';\nimport 'package:eventflow/utils/app_translations.dart';",
      );
      // If the project doesn't use package imports, fallback to relative imports.
      // But 'package:eventflow/utils/theme_utils.dart' works in Flutter.
    }
    // 2. Replace hardcoded text inside Text()
    // Regex matches Text('Some String') or const Text('Some String')
    final textRegex = RegExp(r"(const\s+)?Text\(\s*'([^']*)'\s*(,[^)]*)?\)");
    content = content.replaceAllMapped(textRegex, (match) {
      final isConst = match.group(1) != null;
      final textString = match.group(2);
      final rest = match.group(3) ?? '';

      // Don't translate empty strings or very short technical strings or numbers
      if (textString == null ||
          textString.trim().isEmpty ||
          num.tryParse(textString) != null) {
        return match.group(0)!; // return unchanged
      }

      // If it already has .tr(context), skip
      if (match.group(0)!.contains('.tr(context)')) {
        return match.group(0)!;
      }

      return "Text('$textString'.tr(context)$rest)";
    });
    // 3. Colors mapping
    final colorMap = {
      // Backgrounds
      r'const Color\(0xFFF8F9FE\)': 'context.bgColor',
      r'const Color\(0xFFF7F7F9\)': 'context.bgColor',
      r'const Color\(0xFFF8FAFC\)': 'context.bgColor',
      r'Colors\.white': 'context.cardColor',
      r'const Color\(0xFFFFFFFF\)': 'context.cardColor',

      // Texts (Dark grays/blacks)
      r'const Color\(0xFF1E293B\)': 'context.textColor',
      r'const Color\(0xFF0F172A\)': 'context.textColor',
      r'const Color\(0xFF1F2937\)': 'context.textColor',
      r'const Color\(0xFF334155\)': 'context.textColor',

      // Subtitles/Icons (Lighter grays)
      r'const Color\(0xFF64748B\)': 'context.subtitleColor',
      r'const Color\(0xFF9CA3AF\)': 'context.subtitleColor',
      r'const Color\(0xFF94A3B8\)': 'context.subtitleColor',
      r'const Color\(0xFF6B7280\)': 'context.subtitleColor',
      r'const Color\(0xFF475569\)': 'context.iconColor',
      r'const Color\(0xFF4B5563\)': 'context.iconColor',

      // Specific shadows
      r'Colors\.black\.withOpacity\(0\.02\)':
          'Colors.black.withOpacity(context.isDarkMode ? 0.2 : 0.02)',
      r'Colors\.black\.withOpacity\(0\.05\)':
          'Colors.black.withOpacity(context.isDarkMode ? 0.2 : 0.05)',
      r'Colors\.black\.withOpacity\(0\.1\)':
          'Colors.black.withOpacity(context.isDarkMode ? 0.3 : 0.1)',
    };
    colorMap.forEach((pattern, replacement) {
      final regex = RegExp(pattern);
      content = content.replaceAll(regex, replacement);
    });
    // Clean up any remaining 'const' before context-based properties
    // like `const TextStyle(color: context.textColor)` -> `TextStyle(color: context.textColor)`
    final constTextStyle = RegExp(r"const\s+TextStyle\([^)]*context\.[^)]*\)");
    content = content.replaceAllMapped(constTextStyle, (match) {
      return match.group(0)!.replaceFirst('const ', '');
    });

    // Also clean up `const EdgeInsets` if they were inside a const array that is now non-const, but that's harder.
    // Instead we just do a simple pass: `const Text(` was already handled.
    // Clean up `const BoxDecoration`
    final constBoxDeco = RegExp(
      r"const\s+BoxDecoration\([^)]*context\.[^)]*\)",
    );
    content = content.replaceAllMapped(constBoxDeco, (match) {
      return match.group(0)!.replaceFirst('const ', '');
    });
    if (content != original) {
      file.writeAsStringSync(content);
      print('Updated \${file.path}');
      totalChanged++;
    }
  }
  print('Total files updated: \$totalChanged');
}
