// ============================================================
// attendance_service.dart
// ============================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class AttendanceService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>>? _col() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    return _db.collection('attendance').doc(user.uid).collection('subjects');
  }

  // ── Real-time stream ──────────────────────────────────────────

  static Stream<List<AttendanceRecord>> watchAll() {
    final col = _col();
    if (col == null) return Stream.value([]);
    // No orderBy to avoid index requirement — sort client side
    return col.snapshots().handleError((_) {}).map((snap) {
      final records = snap.docs
          .map((d) => AttendanceRecord.fromMap(d.id, d.data()))
          .toList();
      records.sort((a, b) => a.order.compareTo(b.order));
      return records;
    });
  }

  // ── Save one subject ─────────────────────────────────────────

  static Future<void> upsertSubject(AttendanceRecord record) async {
    final col = _col();
    if (col == null) return;
    try {
      await col.doc(record.id).set(record.toMap(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('AttendanceService.upsert error: $e');
    }
  }

  // ── Mark a single day ─────────────────────────────────────────

  static Future<void> markDay(
      String subjectId, String date, bool present) async {
    final col = _col();
    if (col == null) return;
    try {
      await col.doc(subjectId).update({'dailyLog.$date': present});
    } catch (e) {
      debugPrint('AttendanceService.markDay error: $e');
    }
  }

  // ── Load all subjects (one-shot) ─────────────────────────────

  static Future<List<AttendanceRecord>> loadAll() async {
    final col = _col();
    if (col == null) return [];
    try {
      final snap = await col.get();
      final records = snap.docs
          .map((d) => AttendanceRecord.fromMap(d.id, d.data()))
          .toList();
      records.sort((a, b) => a.order.compareTo(b.order));
      return records;
    } catch (_) {
      return [];
    }
  }

  // ── Delete one subject ────────────────────────────────────────

  static Future<void> deleteSubject(String id) async {
    final col = _col();
    if (col == null) return;
    try {
      await col.doc(id).delete();
    } catch (e) {
      debugPrint('AttendanceService.delete error: $e');
    }
  }

  // ── NUCLEAR CLEAR: delete every single doc ────────────────────

  static Future<void> clearAllSubjects() async {
    final col = _col();
    if (col == null) return;
    try {
      // get() without orderBy to fetch ALL docs regardless of fields
      final snap = await col.get();
      if (snap.docs.isEmpty) return;

      // Firestore batch limit is 500 – chunk if needed
      const chunkSize = 400;
      for (int i = 0; i < snap.docs.length; i += chunkSize) {
        final batch = _db.batch();
        final chunk = snap.docs.skip(i).take(chunkSize);
        for (final doc in chunk) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    } catch (e) {
      debugPrint('AttendanceService.clearAll error: $e');
    }
  }

  // ── Replace ALL subjects with exactly the timetable list ─────
  //
  // Step 1: DELETE EVERY doc in the collection (no exceptions).
  // Step 2: Write exactly the subjects provided.
  // This guarantees: count in attendance == count in timetable.

  static Future<void> replaceAllWithTimetable(
      List<String> subjectNames) async {
    // Step 1: Wipe everything
    await clearAllSubjects();

    final col = _col();
    if (col == null) return;
    if (subjectNames.isEmpty) return;

    try {
      final batch = _db.batch();
      for (int i = 0; i < subjectNames.length; i++) {
        final name = subjectNames[i];
        final id = _subjectId(name);
        batch.set(col.doc(id), {
          'name': name,
          'attended': 0,
          'total': 0,
          'order': i,
          'fromTimetable': true,
          'dailyLog': <String, dynamic>{},
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    } catch (e) {
      debugPrint('AttendanceService.replaceAll error: $e');
    }
  }

  // ── Stable document ID ────────────────────────────────────────

  static String _subjectId(String name) =>
      name.toLowerCase().trim().replaceAll(RegExp(r'[^a-z0-9]'), '_');
}

// ── Data class ────────────────────────────────────────────────

class AttendanceRecord {
  final String id;
  final String name;
  final int attended;
  final int total;
  final int order;
  final bool fromTimetable;
  final Map<String, bool> dailyLog;

  const AttendanceRecord({
    required this.id,
    required this.name,
    this.attended = 0,
    this.total = 0,
    this.order = 0,
    this.fromTimetable = false,
    this.dailyLog = const {},
  });

  double get percentage => total == 0 ? 0 : (attended / total) * 100;
  bool get isSafe => total > 0 && percentage >= 75;

  int get canSkip {
    if (total == 0 || attended == 0) return 0;
    return ((attended / 0.75).floor() - total).clamp(0, 999);
  }

  int get needToAttend {
    if (isSafe) return 0;
    return ((0.75 * total - attended) / 0.25).ceil().clamp(0, 999);
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'attended': attended,
        'total': total,
        'order': order,
        'fromTimetable': fromTimetable,
        'dailyLog': dailyLog,
      };

  factory AttendanceRecord.fromMap(String id, Map<String, dynamic> m) {
    final rawLog = m['dailyLog'];
    final Map<String, bool> log = {};
    if (rawLog is Map) {
      rawLog.forEach((k, v) {
        if (v is bool) log[k.toString()] = v;
      });
    }
    return AttendanceRecord(
      id: id,
      name: m['name'] as String? ?? id,
      attended: (m['attended'] as num?)?.toInt() ?? 0,
      total: (m['total'] as num?)?.toInt() ?? 0,
      order: (m['order'] as num?)?.toInt() ?? 0,
      fromTimetable: m['fromTimetable'] as bool? ?? false,
      dailyLog: log,
    );
  }

  AttendanceRecord copyWith({
    int? attended,
    int? total,
    Map<String, bool>? dailyLog,
  }) =>
      AttendanceRecord(
        id: id,
        name: name,
        attended: attended ?? this.attended,
        total: total ?? this.total,
        order: order,
        fromTimetable: fromTimetable,
        dailyLog: dailyLog ?? this.dailyLog,
      );
}
