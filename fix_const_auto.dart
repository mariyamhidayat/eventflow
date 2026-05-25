import 'dart:io';

void main() {
  final analyzeFile = File('analyze_output.txt');
  if (!analyzeFile.existsSync()) return;

  final lines = analyzeFile.readAsLinesSync();
  
  for (final line in lines) {
    if (!line.startsWith('ERROR') && !line.startsWith('WARNING') && !line.startsWith('INFO')) continue;
    
    final parts = line.split('|');
    if (parts.length < 8) continue;
    
    final errorCode = parts[2];
    final filePath = parts[3];
    final lineNumStr = parts[4];
    final lineNum = int.tryParse(lineNumStr) ?? -1;
    if (lineNum == -1) continue;
    
    final file = File(filePath);
    if (!file.existsSync()) continue;
    final fileLines = file.readAsLinesSync();
    final lineIdx = lineNum - 1;
    if (lineIdx < 0 || lineIdx >= fileLines.length) continue;

    bool modified = false;

    // Fix invalid constants
    if (errorCode == 'INVALID_CONSTANT' || errorCode == 'CONST_EVAL_METHOD_INVOCATION' || errorCode == 'NON_CONSTANT_DEFAULT_VALUE' || errorCode == 'CONST_WITH_NON_CONSTANT_ARGUMENT') {
      if (fileLines[lineIdx].contains('const ')) {
        fileLines[lineIdx] = fileLines[lineIdx].replaceAll('const ', '');
        modified = true;
      } else if (lineIdx > 0 && fileLines[lineIdx - 1].contains('const ')) {
        fileLines[lineIdx - 1] = fileLines[lineIdx - 1].replaceAll('const ', '');
        modified = true;
      }
    }

    if (modified) {
      file.writeAsStringSync(fileLines.join('\n'));
      print('Fixed \$errorCode in \$filePath at line \$lineNum');
    }
  }
}
