// lib/services/rag_service.dart

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class RagService {
  // 🔥 CHANGE BASED ON DEVICE

  // ✅ Emulator
  // static const String baseUrl = "http://10.0.2.2:5000";

  // ✅ Real phone (same WiFi as laptop)
  static String baseUrl = "http://10.10.120.181:5000";

  static const Duration timeout = Duration(seconds: 60);
  static const Duration pingTimeout = Duration(seconds: 5);

  // -------------------------------
  // ✅ CHECK BACKEND STATUS (FIXED)
  // -------------------------------
  static Future<bool> isBackendOnline() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/health')) // 🔥 FIXED
          .timeout(pingTimeout);

      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Backend check failed: $e");
      return false;
    }
  }

  // -------------------------------
  // 📄 UPLOAD PDF
  // -------------------------------
  static Future<String> uploadPDF(String path) async {
    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/upload'),
      );

      request.files.add(
        await http.MultipartFile.fromPath(
          'file', // 🔥 MUST match Flask
          path,
        ),
      );

      var response = await request.send().timeout(timeout);
      var resBody = await response.stream.bytesToString();

      debugPrint("Upload response: $resBody"); // 🔥 debug

      if (response.statusCode == 200) {
        final data = jsonDecode(resBody);
        return data["message"] ?? "✅ PDF uploaded";
      } else {
        return "❌ Upload failed: $resBody";
      }
    } catch (e) {
      return "❌ Upload error: $e";
    }
  }

  // -------------------------------
  // 💬 ASK QUESTION (FIXED)
  // -------------------------------
  static Future<String> askQuestion(String question) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/rag'),
        headers: {
          'Content-Type': 'application/json', // 🔥 REQUIRED
        },
        body: jsonEncode({
          "question": question,
        }),
      ).timeout(timeout);

      debugPrint("RAG response: ${response.body}"); // 🔥 debug

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data["answer"] ?? "No answer found";
      } else {
        return "❌ Backend error (${response.statusCode})";
      }
    } catch (e) {
      return "❌ Cannot connect to backend\n$e";
    }
  }
}