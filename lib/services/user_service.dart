// ============================================================
// user_service.dart
// Upserts the current Firebase user into /users/{uid}
// so other users can discover them for group creation.
// ============================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/chat_models.dart';

class UserService {
  UserService._();

  static final _db = FirebaseFirestore.instance;

  /// Call once after sign-in / on auth state change.
  static Future<void> upsertCurrentUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final name = user.displayName ?? user.email?.split('@').first ?? 'User';
    final colorIndex = colorIndexFromUid(user.uid);

    await _db.collection('users').doc(user.uid).set({
      'uid': user.uid,
      'name': name,
      'email': user.email ?? '',
      'colorIndex': colorIndex,
      'lastSeen': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Stream of all registered users except the current one.
  static Stream<QuerySnapshot> otherUsersStream() {
    return _db.collection('users').orderBy('name').snapshots();
    // We filter out self in the UI to avoid index requirements.
  }
}
