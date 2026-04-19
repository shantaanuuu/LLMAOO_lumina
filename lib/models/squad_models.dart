// ============================================================
// squad_models.dart
// Data models for the Study Squads feature.
// ============================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'chat_models.dart';

// ── SquadMember ───────────────────────────────────────────────
class SquadMember {
  final String uid;
  final String name;
  final int colorIndex;

  const SquadMember({
    required this.uid,
    required this.name,
    required this.colorIndex,
  });

  String get initials {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  factory SquadMember.fromMap(Map<String, dynamic> m) => SquadMember(
        uid: m['uid'] as String? ?? '',
        name: m['name'] as String? ?? 'User',
        colorIndex: m['colorIndex'] as int? ?? 0,
      );

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'name': name,
        'colorIndex': colorIndex,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is SquadMember && other.uid == uid);

  @override
  int get hashCode => uid.hashCode;
}

// ── StudySquad ────────────────────────────────────────────────
class StudySquad {
  final String id;
  final String name;
  final String emoji;
  final String leaderId;
  final String leaderName;
  final List<SquadMember> members;
  final List<String> memberUids;
  final DateTime createdAt;
  final int streak;
  final int totalFocusMinutes;

  const StudySquad({
    required this.id,
    required this.name,
    required this.emoji,
    required this.leaderId,
    required this.leaderName,
    required this.members,
    required this.memberUids,
    required this.createdAt,
    this.streak = 0,
    this.totalFocusMinutes = 0,
  });

  factory StudySquad.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final rawMembers = (data['members'] as List<dynamic>? ?? []);
    final members = rawMembers
        .map((m) => SquadMember.fromMap(m as Map<String, dynamic>))
        .toList();
    final memberUids = (data['memberUids'] as List<dynamic>? ?? [])
        .map((e) => e as String)
        .toList();
    return StudySquad(
      id: doc.id,
      name: data['name'] as String? ?? 'Unnamed Squad',
      emoji: data['emoji'] as String? ?? '🎯',
      leaderId: data['leaderId'] as String? ?? '',
      leaderName: data['leaderName'] as String? ?? '',
      members: members,
      memberUids: memberUids,
      createdAt:
          (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      streak: data['streak'] as int? ?? 0,
      totalFocusMinutes: data['totalFocusMinutes'] as int? ?? 0,
    );
  }
}

// ── SquadSession ──────────────────────────────────────────────
enum SessionStatus { scheduled, live, completed, cancelled }

class SquadSession {
  final String id;
  final String title;
  final String topic;
  final DateTime scheduledAt;
  final int durationMinutes;
  final String createdByUid;
  final String createdByName;
  final SessionStatus status;

  const SquadSession({
    required this.id,
    required this.title,
    required this.topic,
    required this.scheduledAt,
    required this.durationMinutes,
    required this.createdByUid,
    required this.createdByName,
    required this.status,
  });

  factory SquadSession.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return SquadSession(
      id: doc.id,
      title: data['title'] as String? ?? 'Study Session',
      topic: data['topic'] as String? ?? '',
      scheduledAt:
          (data['scheduledAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      durationMinutes: data['durationMinutes'] as int? ?? 60,
      createdByUid: data['createdByUid'] as String? ?? '',
      createdByName: data['createdByName'] as String? ?? 'User',
      status: _sessionStatusFromString(data['status'] as String?),
    );
  }

  bool get isUpcoming => scheduledAt.isAfter(DateTime.now());
  bool get isHappeningNow {
    final now = DateTime.now();
    final end = scheduledAt.add(Duration(minutes: durationMinutes));
    return now.isAfter(scheduledAt) && now.isBefore(end);
  }
}

SessionStatus _sessionStatusFromString(String? value) {
  switch (value) {
    case 'live':
      return SessionStatus.live;
    case 'completed':
      return SessionStatus.completed;
    case 'cancelled':
      return SessionStatus.cancelled;
    default:
      return SessionStatus.scheduled;
  }
}

// ── MemberPresence ────────────────────────────────────────────
enum PresenceStatus { deepFocus, distracted, highSwitching, offline }

class MemberPresence {
  final String uid;
  final String name;
  final int colorIndex;
  final bool isInFocus;
  final DateTime? focusStartedAt;
  final double cognitiveDebtScore;
  final PresenceStatus status;
  final DateTime? lastUpdated;

  const MemberPresence({
    required this.uid,
    required this.name,
    required this.colorIndex,
    required this.isInFocus,
    this.focusStartedAt,
    required this.cognitiveDebtScore,
    required this.status,
    this.lastUpdated,
  });

  String get initials {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  Duration get focusDuration {
    if (!isInFocus || focusStartedAt == null) return Duration.zero;
    return DateTime.now().difference(focusStartedAt!);
  }

  factory MemberPresence.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return MemberPresence(
      uid: doc.id,
      name: data['name'] as String? ?? 'User',
      colorIndex: data['colorIndex'] as int? ?? 0,
      isInFocus: data['isInFocus'] as bool? ?? false,
      focusStartedAt:
          (data['focusStartedAt'] as Timestamp?)?.toDate(),
      cognitiveDebtScore:
          (data['cognitiveDebtScore'] as num?)?.toDouble() ?? 0,
      status: _presenceStatusFromString(data['status'] as String?),
      lastUpdated: (data['lastUpdated'] as Timestamp?)?.toDate(),
    );
  }

  static MemberPresence offline(SquadMember m) => MemberPresence(
        uid: m.uid,
        name: m.name,
        colorIndex: m.colorIndex,
        isInFocus: false,
        cognitiveDebtScore: 0,
        status: PresenceStatus.offline,
      );
}

PresenceStatus _presenceStatusFromString(String? value) {
  switch (value) {
    case 'deepFocus':
      return PresenceStatus.deepFocus;
    case 'distracted':
      return PresenceStatus.distracted;
    case 'highSwitching':
      return PresenceStatus.highSwitching;
    default:
      return PresenceStatus.offline;
  }
}

// ── Shared color lookup (reused from chat_models) ─────────────
extension SquadMemberColor on SquadMember {
  String get hexColor =>
      kAvatarColorHexes[colorIndex % kAvatarColorHexes.length];
}

extension MemberPresenceColor on MemberPresence {
  String get hexColor =>
      kAvatarColorHexes[colorIndex % kAvatarColorHexes.length];
}
