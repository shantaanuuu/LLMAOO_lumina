// ============================================================
// api_service.dart
// Backend API communication – timetable processing,
// Google Calendar event creation, and calendar event fetching.
// ============================================================

import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  // ✅ Update this to your backend IP / deployed URL
  static const String baseUrl = 'http://10.10.120.181:5000';

  // ── Timetable Processing ──────────────────────────────────

  /// Send raw OCR text to the backend AI parser.
  /// Returns a structured timetable map on success.
  Future<Map<String, dynamic>> processTimetable(
    String text, {
    bool useAi = true,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/process-timetable'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'text': text, 'use_ai': useAi}),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        throw ApiException(
          'Failed to process timetable: ${response.statusCode}',
        );
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error: $e');
    }
  }

  // ── Google Calendar ───────────────────────────────────────

  /// Create recurring Google Calendar events from a timetable.
  /// Returns a result map with `created` and `skipped` counts.
  Future<Map<String, dynamic>> createCalendarEvents(
    Map<String, dynamic> timetable,
    String accessToken,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/create-calendar-events'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode({
          'timetable': timetable,
          'access_token': accessToken,
        }),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        throw ApiException(
          'Failed to create events: ${response.statusCode}',
        );
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error: $e');
    }
  }

  /// Fetch upcoming events from the user's Google Calendar.
  Future<Map<String, dynamic>> getGoogleCalendarEvents(
    String accessToken,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/get-calendar-events'),
        headers: {'Authorization': 'Bearer $accessToken'},
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        throw ApiException(
          'Failed to fetch events: ${response.statusCode}',
        );
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Network error: $e');
    }
  }

  // ── Stress Analysis ───────────────────────────────────────

  /// Analyse Gmail/Calendar data and return a heatmap + summary.
  Future<Map<String, dynamic>?> analyzeStress(String accessToken) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/analyze-stress'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'access_token': accessToken}),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}

// ── Custom exception ──────────────────────────────────────────
class ApiException implements Exception {
  final String message;
  const ApiException(this.message);

  @override
  String toString() => message;
}
