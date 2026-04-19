import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/gemini_api_key.dart';
import '../models/chat_models.dart';

class GroupAiService {
  GroupAiService._();

  static final http.Client _client = http.Client();

  static const String _endpoint =
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent';

  static String _formatChatHistory(List<ChatMessage> messages) {
    return messages
        .map(
          (message) =>
              '${message.senderName}: ${message.text.isEmpty ? '[attachment]' : message.text}',
        )
        .join('\n');
  }

  static Future<String> summarizeChat(List<ChatMessage> messages) async {
    if (messages.isEmpty) {
      return 'No messages to summarize yet.';
    }

    final prompt = [
      'You are Lumina AI inside a student group chat.',
      'Summarize the conversation into short bullet points.',
      'Finish with an Action Items section only if tasks or deadlines appear.',
      '',
      'Chat:',
      _formatChatHistory(messages),
    ].join('\n');

    final response = await _generateText(prompt);
    return response.isEmpty ? 'Could not generate a summary.' : response;
  }

  static Future<String> detectMood(List<ChatMessage> messages) async {
    if (messages.isEmpty) {
      return 'Neutral';
    }

    final prompt = [
      'Analyze the tone of this student group chat.',
      'Respond with exactly one label: Positive, Neutral, or Heated.',
      '',
      'Chat:',
      _formatChatHistory(messages),
    ].join('\n');

    final response = (await _generateText(prompt)).toLowerCase();
    if (response.contains('heated')) {
      return 'Heated';
    }
    if (response.contains('positive')) {
      return 'Positive';
    }
    return 'Neutral';
  }

  static Future<List<String>> suggestReplies(List<ChatMessage> messages) async {
    if (messages.isEmpty) {
      return const ['Hello!', 'What are we working on?', 'Let us plan it.'];
    }

    final recent = messages.length > 8
        ? messages.sublist(messages.length - 8)
        : messages;
    final prompt = [
      'You are Lumina AI in a student group chat.',
      'Suggest 3 short natural reply options.',
      'Return plain text with each suggestion on its own line.',
      'No numbering.',
      '',
      'Chat:',
      _formatChatHistory(recent),
    ].join('\n');

    final response = await _generateText(prompt);
    final suggestions = response
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .take(3)
        .toList();

    if (suggestions.isEmpty) {
      return const ['Sounds good.', 'I can help.', 'When is the deadline?'];
    }
    return suggestions;
  }

  static Future<List<String>> extractReminders(
    List<ChatMessage> messages,
  ) async {
    if (messages.isEmpty) {
      return const [];
    }

    final prompt = [
      'Extract dates, deadlines, and reminders from this chat.',
      'Return each reminder on a new line.',
      'If none exist, return NONE.',
      '',
      'Chat:',
      _formatChatHistory(messages),
    ].join('\n');

    final response = await _generateText(prompt);
    if (response.trim().toUpperCase() == 'NONE') {
      return const [];
    }

    return response
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
  }

  static Future<String> answerPrompt(String prompt) async {
    if (prompt.isEmpty) return "How can I help?";
    final sysPrompt = [
      'You are Lumina AI inside a student group chat and your teammates have tagged you.',
      'Answer clearly, concisely, and helpfully without formatting that breaks readibility.',
      '',
      'Message:',
      prompt
    ].join('\n');
    final response = await _generateText(sysPrompt);
    return response.isEmpty ? 'I am having trouble connecting to my servers right now.' : response;
  }

  static Future<String> _generateText(String prompt) async {
    final key = geminiApiKey.trim();
    if (key.isEmpty || key == 'PASTE_YOUR_GEMINI_API_KEY_HERE') {
      return '';
    }

    try {
      final response = await _client.post(
        Uri.parse(_endpoint),
        headers: {'Content-Type': 'application/json', 'x-goog-api-key': key},
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': prompt},
              ],
            },
          ],
          'generationConfig': {'temperature': 0.6},
        }),
      );

      if (response.statusCode >= 400) {
        return 'Server Error ' + response.statusCode.toString() + ': ' + response.body;
      }

      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final candidates = body['candidates'] as List<dynamic>? ?? const [];
      if (candidates.isEmpty) {
        return 'API Error: No candidates returned. Body: ' + response.body;
      }

      final content =
          (candidates.first as Map)['content'] as Map?;
      final parts = content?['parts'] as List<dynamic>? ?? const [];

      final result = parts.map((part) {
        if (part is Map && part['text'] != null) {
          return part['text'].toString();
        }
        return '';
      }).join().trim();

      if (result.isEmpty) {
        return 'API Error: Extracted text was empty from parts.';
      }
      return result;
    } catch (e) {
      return 'Exception: ' + e.toString();
    }
  }
}
