import 'dart:convert';
import 'package:http/http.dart' as http;

void main() async {
  final key = 'AIzaSyCbW89vG04VIFsNIIusF5pVi6kXc6xcb-o'; // User's key
  final endpoint = 'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent';

  final prompt = 'hello';
  final sysPrompt = [
    'You are Lumina AI inside a student group chat and your teammates have tagged you.',
    'Answer clearly, concisely, and helpfully without formatting that breaks readibility.',
    '',
    'Message:',
    prompt
  ].join('\n');

  final response = await http.post(
    Uri.parse(endpoint),
    headers: {'Content-Type': 'application/json', 'x-goog-api-key': key},
    body: jsonEncode({
      'contents': [
        {
          'parts': [
            {'text': sysPrompt},
          ],
        },
      ],
      'generationConfig': {'temperature': 0.6},
    }),
  );

  print('Status: \${response.statusCode}');
  print('Body: \${response.body}');
  if (response.statusCode < 400) {
    try {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final candidates = body['candidates'] as List<dynamic>? ?? const [];
      if (candidates.isEmpty) {
        print('Candidates is empty');
        return;
      }
      final content = (candidates.first as Map<String, dynamic>)['content'] as Map<String, dynamic>?;
      final parts = content?['parts'] as List<dynamic>? ?? const [];
      final resultText = parts
          .whereType<Map<String, dynamic>>()
          .map((part) => part['text'] as String? ?? '')
          .join()
          .trim();
      print('Parsed text: "\$resultText"');
    } catch(e) {
      print('JSON Parse error: \$e');
    }
  }
}
