// ============================================================
// stress_service.dart
// Calls the backend /analyze-stress endpoint using the stored
// Google OAuth token to fetch the weekly stress heatmap.
// ============================================================

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'auth_session.dart';

class StressService {
  static const String _baseUrl = 'http://10.10.120.181:5000';

  /// Fetches the stress heatmap from the backend.
  /// Returns null if the token is missing or the call fails.
  static Future<Map<String, dynamic>?> fetchStress() async {
    final token = AuthSession.googleAccessToken;

    if (token == null || token.isEmpty) {
      return null;
    }

    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/analyze-stress'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'access_token': token}),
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
