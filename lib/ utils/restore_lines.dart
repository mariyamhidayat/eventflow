import 'dart:io';

void main() {
  final errors = [
    'lib/views/tasks/add_task_view.dart',
    'lib/views/tasks/task_screen.dart',
    'lib/views/timeline/add_timeline_item_view.dart',
    'lib/views/timeline/timeline_screen.dart',
    'lib/views/vendors/add_vendor_view.dart',
    'lib/views/vendors/vendor_screen.dart',
    'lib/views/venue/venue_screen.dart',
  ];
  for (final fileName in errors) {
    final file = File(fileName);
    if (!file.existsSync()) continue;
    String content = file.readAsStringSync();
    if (content.contains('\\n')) {
      // Fix the literal '\n' mistake
      content = content.replaceAll('\\n', '\n');
      file.writeAsStringSync(content);
      print('Restored line breaks in $fileName');
    }
  }
}
