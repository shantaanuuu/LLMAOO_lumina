// ============================================================
// squad_service.dart
// Firestore operations for Study Squads.
// ============================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/squad_models.dart';
import '../services/focus_service.dart';

class SquadService {
  SquadService._();

  static final _db = FirebaseFirestore.instance;
  static CollectionReference get _squads => _db.collection('study_squads');
  static User? get _me => FirebaseAuth.instance.currentUser;

  // ── Create a new squad ──────────────────────────────────────
  static Future<String> createSquad({
    required String name,
    required String emoji,
    required List<SquadMember> members,
  }) async {
    final user = _me;
    if (user == null) throw Exception('Not signed in');

    final displayName =
        user.displayName ?? user.email?.split('@').first ?? 'User';

    // Make sure creator is in member list
    final allUids = {user.uid, ...members.map((m) => m.uid)};
    final allMembers = [
      SquadMember(
        uid: user.uid,
        name: displayName,
        colorIndex: _colorIndex(user.uid),
      ),
      ...members.where((m) => m.uid != user.uid),
    ];

    final ref = await _squads.add({
      'name': name,
      'emoji': emoji,
      'leaderId': user.uid,
      'leaderName': displayName,
      'members': allMembers.map((m) => m.toMap()).toList(),
      'memberUids': allUids.toList(),
      'createdAt': FieldValue.serverTimestamp(),
      'streak': 0,
      'totalFocusMinutes': 0,
    });

    return ref.id;
  }

  // ── Watch squads the current user belongs to ───────────────
  static Stream<List<StudySquad>> watchMySquads() {
    final user = _me;
    if (user == null) return const Stream.empty();

    return _squads
        .where('memberUids', arrayContains: user.uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs.map(StudySquad.fromDoc).toList(),
        );
  }

  // ── Watch member presence for a squad ─────────────────────
  static Stream<List<MemberPresence>> watchPresence(String squadId) {
    return _squads
        .doc(squadId)
        .collection('member_presence')
        .snapshots()
        .map((snap) => snap.docs.map(MemberPresence.fromDoc).toList());
  }

  // ── Push current user's focus state ───────────────────────
  static Future<void> updateMyPresence({
    required String squadId,
    required FocusSnapshot snapshot,
    required DateTime focusStartedAt,
  }) async {
    final user = _me;
    if (user == null) return;

    final name = user.displayName ?? user.email?.split('@').first ?? 'User';

    await _squads
        .doc(squadId)
        .collection('member_presence')
        .doc(user.uid)
        .set({
      'uid': user.uid,
      'name': name,
      'colorIndex': _colorIndex(user.uid),
      'isInFocus': true,
      'focusStartedAt': Timestamp.fromDate(focusStartedAt),
      'cognitiveDebtScore': snapshot.cognitiveDebtScore,
      'status': snapshot.status.name,
      'lastUpdated': FieldValue.serverTimestamp(),
    });
  }

  // ── Clear presence when focus session ends ─────────────────
  static Future<void> clearMyPresence(String squadId) async {
    final user = _me;
    if (user == null) return;

    await _squads
        .doc(squadId)
        .collection('member_presence')
        .doc(user.uid)
        .set({
      'uid': user.uid,
      'isInFocus': false,
      'status': 'offline',
      'lastUpdated': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ── Create a planned session ───────────────────────────────
  static Future<void> createSession({
    required String squadId,
    required String title,
    required String topic,
    required DateTime scheduledAt,
    required int durationMinutes,
  }) async {
    final user = _me;
    if (user == null) return;

    final name = user.displayName ?? user.email?.split('@').first ?? 'User';

    await _squads.doc(squadId).collection('sessions').add({
      'title': title,
      'topic': topic,
      'scheduledAt': Timestamp.fromDate(scheduledAt),
      'durationMinutes': durationMinutes,
      'createdByUid': user.uid,
      'createdByName': name,
      'status': 'scheduled',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ── Watch sessions ─────────────────────────────────────────
  static Stream<List<SquadSession>> watchSessions(String squadId) {
    return _squads
        .doc(squadId)
        .collection('sessions')
        .orderBy('scheduledAt', descending: false)
        .snapshots()
        .map((snap) => snap.docs.map(SquadSession.fromDoc).toList());
  }

  // ── Delete a squad (leader only) ──────────────────────────
  static Future<void> deleteSquad(String squadId) async {
    await _squads.doc(squadId).delete();
  }

  // ── Update total focus minutes (called after session) ─────
  static Future<void> addFocusMinutes(
      String squadId, int minutes) async {
    await _squads.doc(squadId).update({
      'totalFocusMinutes': FieldValue.increment(minutes),
    });
  }

  // ── Send a chat message in squad ──────────────────────────
  static Future<void> sendMessage({
    required String squadId,
    required String text,
  }) async {
    final user = _me;
    if (user == null || text.trim().isEmpty) return;
    final name = user.displayName ?? user.email?.split('@').first ?? 'User';
    await _squads.doc(squadId).collection('messages').add({
      'senderId': user.uid,
      'senderName': name,
      'text': text.trim(),
      'timestamp': FieldValue.serverTimestamp(),
      'colorIndex': _colorIndex(user.uid),
    });
  }

  // ── Watch chat messages ────────────────────────────────────
  static Stream<QuerySnapshot> watchMessages(String squadId) {
    return _squads
        .doc(squadId)
        .collection('messages')
        .orderBy('timestamp', descending: false)
        .limitToLast(80)
        .snapshots();
  }

  static int _colorIndex(String uid) =>
      uid.codeUnits.fold(0, (acc, c) => acc + c) % 6;
}
