import 'dart:io';

void main() {
  final dir = Directory('lib');
  final files = dir.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
  
  int count = 0;
  for (final file in files) {
    final lines = file.readAsLinesSync();
    bool modified = false;
    
    for (int i = 0; i < lines.length; i++) {
      if (lines[i].contains('Color(0xFFA3D2CA)')) {
        // Checking for words closely indicating text styling.
        if (lines[i].contains('TextStyle') || 
            lines[i].contains('fontSize') || 
            lines[i].contains('style:') ||
            lines[i].contains('hintStyle') ||
            // also look 1 line above if the previous line had TextStyle
            (i > 0 && lines[i-1].contains('TextStyle')) ||
            (i > 0 && lines[i-1].contains('style:'))) {
          
          lines[i] = lines[i].replaceAll('Color(0xFFA3D2CA)', 'Color(0xFF9FCB98)');
          modified = true;
        }
      }

      // Also handle cases where _mint is distinctly used for text style color.
      // Usually looks like: color: _mint inside a TextStyle block
      if (lines[i].contains('_mint')) {
        // if the line has TextStyle and color: _mint
        final reg = RegExp(r'color:\s*_mint');
        if (reg.hasMatch(lines[i])) {
          if (lines[i].contains('TextStyle') || 
              lines[i].contains('fontSize') || 
              (i > 0 && lines[i-1].contains('TextStyle'))) {
            lines[i] = lines[i].replaceAll(reg, 'color: const Color(0xFF9FCB98)');
            modified = true;
          }
        }
      }
    }
    
    if (modified) {
      file.writeAsStringSync(lines.join('\n') + '\n');
      print('Updated \${file.path}');
      count++;
    }
  }
  print('Total files updated: $count');
}
