// ============================================================
// timetable_service.dart
// Firestore persistence for the user's scanned timetable.
// Saves / loads timetable + raw OCR text so it survives
// across logins.
// ============================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'attendance_service.dart';

class TimetableService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ── Collection ref ───────────────────────────────────────────

  static DocumentReference<Map<String, dynamic>>? _docRef() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    return _db.collection('timetables').doc(user.uid);
  }

  // ── Save ─────────────────────────────────────────────────────

  /// Saves the scanned timetable and raw OCR text to Firestore.
  /// [timetable] format: { 'Monday': [ {'time': '9:00-10:00', 'subject': 'Maths'}, ... ], ... }
  /// Also auto-merges unique subjects into the attendance collection.
  static Future<void> saveTimetable({
    required Map<String, List<Map<String, String>>> timetable,
    String rawText = '',
  }) async {
    final ref = _docRef();
    if (ref == null) return;

    try {
      final Map<String, dynamic> firestoreData = {};
      for (final entry in timetable.entries) {
        firestoreData[entry.key] = entry.value
            .map((slot) => Map<String, dynamic>.from(slot))
            .toList();
      }

      await ref.set({
        'timetable': firestoreData,
        'rawText': rawText,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // Nuke & replace attendance subjects on every timetable save
      final subjects = getUniqueSubjectsFromMap(timetable);
      if (subjects.isNotEmpty) {
        await AttendanceService.replaceAllWithTimetable(subjects);
      }
    } catch (e) {
      debugPrint('TimetableService.save error: $e');
    }
  }

  // ── Unique subjects ───────────────────────────────────────────

  /// Extracts deduplicated, non-noise subject names from a timetable map.
  static List<String> getUniqueSubjectsFromMap(
      Map<String, List<Map<String, String>>> timetable) {
    final _skipSubjects = <String>{
      'lunch break', 'lunch', 'short break', 'break', 'tea break',
      'free period', 'free', 'library', 'sports', 'tbd', 'not detected',
      'ocr extract', 'ocr raw', '', 'time not detected', 'prof',
      'professor', 'building', 'room', 'floor', 'faculty', 'note',
    };

    final seen = <String>{};
    final result = <String>[];

    for (final slots in timetable.values) {
      for (final slot in slots) {
        final raw = (slot['subject'] ?? '').trim();
        if (raw.isEmpty) continue;
        final key = raw.toLowerCase();

        // ── Stricter Filter ──
        if (_skipSubjects.contains(key)) continue;
        if (seen.contains(key)) continue;
        
        // Skip purely numeric or symbolic fragments
        if (RegExp(r'^[\d\W]+$').hasMatch(raw)) continue;
        
        // Skip common OCR ghosts (very short fragments)
        if (raw.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').length < 3) continue;

        seen.add(key);
        result.add(raw);
      }
    }

    return result;
  }

  /// Loads timetable from Firestore and returns unique subjects.
  static Future<List<String>> getUniqueSubjects() async {
    final snap = await loadTimetable();
    if (snap == null) return [];
    return getUniqueSubjectsFromMap(snap.timetable);
  }

  // ── Load ─────────────────────────────────────────────────────

  /// Returns the saved timetable, or null if none exists.
  static Future<TimetableSnapshot?> loadTimetable() async {
    final ref = _docRef();
    if (ref == null) return null;

    try {
      final snap = await ref.get();
      if (!snap.exists || snap.data() == null) return null;

      final data = snap.data()!;
      final rawFirestore = data['timetable'] as Map<String, dynamic>?;
      final rawText = data['rawText'] as String? ?? '';

      if (rawFirestore == null) return null;

      final Map<String, List<Map<String, String>>> timetable = {};
      for (final entry in rawFirestore.entries) {
        final List<dynamic> slots = entry.value as List<dynamic>;
        timetable[entry.key] = slots.map((s) {
          final m = s as Map<String, dynamic>;
          return m.map((k, v) => MapEntry(k, v?.toString() ?? ''));
        }).toList();
      }

      return TimetableSnapshot(timetable: timetable, rawText: rawText);
    } catch (e) {
      debugPrint('TimetableService.load error: $e');
      return null;
    }
  }

  // ── Stream ────────────────────────────────────────────────────

  /// Real-time stream of the timetable document (useful for
  /// keeping CalendarPage / HomePage in sync).
  static Stream<TimetableSnapshot?> watchTimetable() {
    final ref = _docRef();
    if (ref == null) return Stream.value(null);

    return ref.snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;

      final data = snap.data()!;
      final rawFirestore = data['timetable'] as Map<String, dynamic>?;
      final rawText = data['rawText'] as String? ?? '';
      if (rawFirestore == null) return null;

      final Map<String, List<Map<String, String>>> timetable = {};
      for (final entry in rawFirestore.entries) {
        final List<dynamic> slots = entry.value as List<dynamic>;
        timetable[entry.key] = slots.map((s) {
          final m = s as Map<String, dynamic>;
          return m.map((k, v) => MapEntry(k, v?.toString() ?? ''));
        }).toList();
      }

      return TimetableSnapshot(timetable: timetable, rawText: rawText);
    });
  }

  // ── Delete ────────────────────────────────────────────────────

  static Future<void> deleteTimetable() async {
    final ref = _docRef();
    if (ref == null) return;
    try {
      await ref.delete();
    } catch (e) {
      debugPrint('TimetableService.delete error: $e');
    }
  }
}

// ── Data class ────────────────────────────────────────────────

class TimetableSnapshot {
  const TimetableSnapshot({
    required this.timetable,
    required this.rawText,
  });

  final Map<String, List<Map<String, String>>> timetable;
  final String rawText;
}
