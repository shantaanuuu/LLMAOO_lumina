import 'dart:convert';
import 'package:http/http.dart' as http;

void main() async {
  final key = 'AIzaSyCbW89vG04VIFsNIIusF5pVi6kXc6xcb-o'; // User's key
  final endpoint = 'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent';

  final response = await http.post(
    Uri.parse(endpoint),
    headers: {'Content-Type': 'application/json', 'x-goog-api-key': key},
    body: jsonEncode({
      'contents': [
        {
          'parts': [
            {'text': "Hello"},
          ],
        },
      ],
      'generationConfig': {'temperature': 0.6},
    }),
  );

  print(response.statusCode);
  print(response.body);
}
