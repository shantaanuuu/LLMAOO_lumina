import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../config/gemini_api_key.dart';
import '../models/ai_models.dart';

class AiServiceException implements Exception {
  const AiServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AiService {
  AiService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    http.Client? client,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance,
       _client = client ?? http.Client();

  static const _endpoint =
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent';

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final http.Client _client;

  Future<AiTaskDraft> generateTaskDraft(String description) async {
    final prompt = [
      'You are Lumina AI inside a student productivity app.',
      'Turn the user description into exactly one actionable task.',
      'Return valid JSON only.',
      'The JSON shape must be: '
          '{"title":"", "category":"", "notes":"", "priority":"low|medium|high", '
          '"suggestedDueDate":"YYYY-MM-DD or null", '
          '"subtasks":[{"title":""}]}',
      'Create 3 to 7 useful subtasks when possible.',
      'Keep category short. Keep notes practical.',
      '',
      'User description:',
      description,
    ].join('\n');

    final payload = await _generateJson(prompt);
    return AiTaskDraft.fromMap(payload);
  }

  Future<StudyAssistantResponse> askStudyAssistant({
    required String message,
    required List<Map<String, String>> schedule,
  }) async {
    final taskSummary = await _loadTaskSummary();
    final scheduleSummary = schedule.isEmpty
        ? 'No schedule provided.'
        : schedule
              .map(
                (item) =>
                    '${item['subject']} from ${item['startTime']} to ${item['endTime']}'
                    '${item['teacher'] == null ? '' : ' with ${item['teacher']}'}',
              )
              .join('\n');

    final prompt = [
      'You are Lumina AI, a helpful study assistant.',
      'You help with studies, planning, prioritizing tasks, explaining concepts, and motivation.',
      'Use the user tasks and schedule as context.',
      'If the user says hi/hello, greet them warmly and offer help.',
      'Return valid JSON only.',
      'The JSON shape must be: {"reply":"", "followUps":["", "", ""]}',
      'Keep followUps short and clickable.',
      '',
      'Current tasks:',
      taskSummary,
      '',
      'Current schedule:',
      scheduleSummary,
      '',
      'User message:',
      message,
    ].join('\n');

    final payload = await _generateJson(prompt);
    return StudyAssistantResponse.fromMap(payload);
  }

  Future<Map<String, dynamic>> _generateJson(String prompt) async {
    if (geminiApiKey.trim().isEmpty ||
        geminiApiKey == 'PASTE_YOUR_GEMINI_API_KEY_HERE') {
      throw const AiServiceException(
        'Gemini API key is missing in lib/config/gemini_api_key.dart',
      );
    }

    final response = await _client.post(
      Uri.parse(_endpoint),
      headers: {
        'Content-Type': 'application/json',
        'x-goog-api-key': geminiApiKey,
      },
      body: jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': prompt},
            ],
          },
        ],
        'generationConfig': {
          'responseMimeType': 'application/json',
          'temperature': 0.7,
        },
      }),
    );

    if (response.statusCode >= 400) {
      throw AiServiceException(
        'Gemini request failed (${response.statusCode}). ${response.body}',
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final candidates = decoded['candidates'] as List<dynamic>? ?? const [];
    if (candidates.isEmpty) {
      throw const AiServiceException('Gemini returned no response.');
    }

    final content =
        (candidates.first as Map<String, dynamic>)['content']
            as Map<String, dynamic>?;
    final parts = content?['parts'] as List<dynamic>? ?? const [];
    final text = parts
        .whereType<Map<String, dynamic>>()
        .map((item) => item['text'] as String? ?? '')
        .join()
        .trim();

    if (text.isEmpty) {
      throw const AiServiceException('Gemini returned empty text.');
    }

    try {
      return Map<String, dynamic>.from(jsonDecode(text) as Map);
    } catch (_) {
      throw AiServiceException('Gemini returned invalid JSON: $text');
    }
  }

  Future<String> _loadTaskSummary() async {
    final user = _auth.currentUser;
    if (user == null) {
      return 'User is not signed in.';
    }

    final snapshot = await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('tasks')
        .orderBy('createdAt', descending: true)
        .limit(15)
        .get();

    if (snapshot.docs.isEmpty) {
      return 'No tasks found.';
    }

    return snapshot.docs
        .map((doc) {
          final data = doc.data();
          final due = (data['dueDate'] as Timestamp?)?.toDate();
          final subtasks = (data['subtasks'] as List<dynamic>? ?? const [])
              .whereType<Map>()
              .map((item) => item['title']?.toString() ?? '')
              .where((title) => title.trim().isNotEmpty)
              .join(', ');

          return [
            'Title: ${data['title'] ?? 'Untitled'}',
            'Category: ${data['category'] ?? 'Personal'}',
            'Status: ${data['status'] ?? 'todo'}',
            'Priority: ${data['priority'] ?? 'medium'}',
            'Due: ${due?.toIso8601String() ?? 'none'}',
            'Notes: ${data['notes'] ?? ''}',
            'Subtasks: ${subtasks.isEmpty ? 'none' : subtasks}',
          ].join(' | ');
        })
        .join('\n');
  }
}
