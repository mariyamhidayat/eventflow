import 'dart:io';

void main() {
  final errors = [
    {'file': 'lib/views/tasks/task_screen.dart', 'line': 531},
    {'file': 'lib/views/timeline/timeline_screen.dart', 'line': 112},
    {'file': 'lib/views/vendors/add_vendor_view.dart', 'line': 330},
    {'file': 'lib/views/vendors/vendor_screen.dart', 'line': 126},
    {'file': 'lib/views/vendors/vendor_screen.dart', 'line': 134},
  ];
  for (final err in errors) {
    final fileName = err['file'] as String;
    final lineNum = err['line'] as int;
    final file = File(fileName);
    if (!file.existsSync()) continue;
    final lines = file.readAsLinesSync();
    final lineIdx = lineNum - 1;
    if (lineIdx < lines.length) {
      lines[lineIdx] = lines[lineIdx].replaceAll('const ', '');
      if (!lines[lineIdx].contains('const') && lineIdx > 0) {
        lines[lineIdx - 1] = lines[lineIdx - 1].replaceAll('const ', '');
      }
      file.writeAsStringSync(lines.join('\n'));
      print('Fixed \${fileName} at line \${lineNum}');
    }
  }
}
