// ============================================================
// chat_models.dart
// Data models for Group Chat feature (v2).
// ============================================================

import 'package:cloud_firestore/cloud_firestore.dart';

// ── Avatar colours (shared) ────────────────────────────────────
const List<String> kAvatarColorHexes = [
  '4F8EF7',
  '9B59B6',
  '1ABC9C',
  'F7824F',
  'E74C3C',
  'F1C40F',
];

int colorIndexFromUid(String uid) =>
    uid.codeUnits.fold(0, (acc, c) => acc + c) % kAvatarColorHexes.length;

// ── ChatMessage ────────────────────────────────────────────────
class ChatMessage {
  final String id;
  final String senderId;
  final String senderName;
  final String senderInitials;
  final String text;
  final DateTime timestamp;
  final int avatarColorIndex;
  final String? attachmentUrl;
  final String? attachmentType;
  // Reply fields
  final String? replyToId;
  final String? replyToSenderName;
  final String? replyToText;

  ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.senderInitials,
    required this.text,
    required this.timestamp,
    required this.avatarColorIndex,
    this.attachmentUrl,
    this.attachmentType,
    this.replyToId,
    this.replyToSenderName,
    this.replyToText,
  });

  bool get isReply => replyToId != null && replyToText != null;

  factory ChatMessage.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final name = (data['senderName'] as String? ?? 'User');
    final initials = name
        .split(' ')
        .take(2)
        .map((w) => w.isEmpty ? '' : w[0].toUpperCase())
        .join();
    return ChatMessage(
      id: doc.id,
      senderId: data['senderId'] as String? ?? '',
      senderName: name,
      senderInitials: initials,
      text: data['text'] as String? ?? '',
      timestamp: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      avatarColorIndex: data['avatarColorIndex'] as int? ?? 0,
      attachmentUrl: data['attachmentUrl'] as String?,
      attachmentType: data['attachmentType'] as String?,
      replyToId: data['replyToId'] as String?,
      replyToSenderName: data['replyToSenderName'] as String?,
      replyToText: data['replyToText'] as String?,
    );
  }

  Map<String, dynamic> toMap(String uid, String name, int colorIndex) => {
    'senderId': uid,
    'senderName': name,
    'text': text,
    'timestamp': FieldValue.serverTimestamp(),
    'avatarColorIndex': colorIndex,
    if (attachmentUrl != null) 'attachmentUrl': attachmentUrl,
    if (attachmentType != null) 'attachmentType': attachmentType,
    if (replyToId != null) 'replyToId': replyToId,
    if (replyToSenderName != null) 'replyToSenderName': replyToSenderName,
    if (replyToText != null) 'replyToText': replyToText,
  };
}

// ── Pre-built general chat rooms ───────────────────────────────
class ChatRoom {
  final String id;
  final String name;
  final String description;
  final String emoji;

  const ChatRoom({
    required this.id,
    required this.name,
    required this.description,
    required this.emoji,
  });
}

const List<ChatRoom> kDefaultChatRooms = [
  ChatRoom(
    id: 'general',
    name: 'General',
    description: 'Class-wide announcements & general talk',
    emoji: '💬',
  ),
  ChatRoom(
    id: 'study_group',
    name: 'Study Group',
    description: 'Doubt discussions & study resources',
    emoji: '📚',
  ),
  ChatRoom(
    id: 'placements',
    name: 'Placements',
    description: 'Internship & placement prep',
    emoji: '💼',
  ),
  ChatRoom(
    id: 'memes_fun',
    name: 'Memes & Fun',
    description: 'Take a break, laugh a little',
    emoji: '😂',
  ),
];

// ── Group member ───────────────────────────────────────────────
class GroupMember {
  final String uid;
  final String name;
  final String initials;
  final int colorIndex;

  const GroupMember({
    required this.uid,
    required this.name,
    required this.initials,
    required this.colorIndex,
  });

  factory GroupMember.fromMap(Map<String, dynamic> m) {
    final name = m['name'] as String? ?? 'User';
    final initials = name
        .split(' ')
        .take(2)
        .map((w) => w.isEmpty ? '' : w[0].toUpperCase())
        .join();
    return GroupMember(
      uid: m['uid'] as String? ?? '',
      name: name,
      initials: initials,
      colorIndex: m['colorIndex'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
    'uid': uid,
    'name': name,
    'initials': initials,
    'colorIndex': colorIndex,
  };
}

// ── Custom group ───────────────────────────────────────────────
class CustomGroup {
  final String id;
  final String name;
  final String emoji;
  final String leaderId;
  final String leaderName;
  final List<GroupMember> members;
  final List<String> memberUids; // for Firestore array-contains queries
  final DateTime createdAt;

  CustomGroup({
    required this.id,
    required this.name,
    required this.emoji,
    required this.leaderId,
    required this.leaderName,
    required this.members,
    required this.memberUids,
    required this.createdAt,
  });

  factory CustomGroup.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final rawMembers = (data['members'] as List<dynamic>? ?? []);
    final members = rawMembers
        .map((m) => GroupMember.fromMap(m as Map<String, dynamic>))
        .toList();
    final memberUids = (data['memberUids'] as List<dynamic>? ?? [])
        .map((e) => e as String)
        .toList();
    return CustomGroup(
      id: doc.id,
      name: data['name'] as String? ?? 'Unnamed Group',
      emoji: data['emoji'] as String? ?? '👥',
      leaderId: data['leaderId'] as String? ?? '',
      leaderName: data['leaderName'] as String? ?? '',
      members: members,
      memberUids: memberUids,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

// ── Task status ────────────────────────────────────────────────
enum TaskStatus { pending, inProgress, done }

extension TaskStatusX on TaskStatus {
  String get label {
    switch (this) {
      case TaskStatus.pending:
        return 'Pending';
      case TaskStatus.inProgress:
        return 'In Progress';
      case TaskStatus.done:
        return 'Done';
    }
  }

  String get firestoreKey {
    switch (this) {
      case TaskStatus.pending:
        return 'pending';
      case TaskStatus.inProgress:
        return 'in_progress';
      case TaskStatus.done:
        return 'done';
    }
  }

  static TaskStatus fromKey(String key) {
    switch (key) {
      case 'in_progress':
        return TaskStatus.inProgress;
      case 'done':
        return TaskStatus.done;
      default:
        return TaskStatus.pending;
    }
  }
}

// ── Group task ─────────────────────────────────────────────────
class GroupTask {
  final String id;
  final String title;
  final String description;
  final String assignedToUid;
  final String assignedToName;
  final TaskStatus status;
  final String createdByUid;
  final DateTime createdAt;

  GroupTask({
    required this.id,
    required this.title,
    required this.description,
    required this.assignedToUid,
    required this.assignedToName,
    required this.status,
    required this.createdByUid,
    required this.createdAt,
  });

  factory GroupTask.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return GroupTask(
      id: doc.id,
      title: data['title'] as String? ?? '',
      description: data['description'] as String? ?? '',
      assignedToUid: data['assignedToUid'] as String? ?? '',
      assignedToName: data['assignedToName'] as String? ?? '',
      status: TaskStatusX.fromKey(data['status'] as String? ?? 'pending'),
      createdByUid: data['createdByUid'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

// ── Task progress update ───────────────────────────────────────
class TaskUpdate {
  final String id;
  final String uid;
  final String userName;
  final String text;
  final DateTime timestamp;

  TaskUpdate({
    required this.id,
    required this.uid,
    required this.userName,
    required this.text,
    required this.timestamp,
  });

  factory TaskUpdate.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TaskUpdate(
      id: doc.id,
      uid: data['uid'] as String? ?? '',
      userName: data['userName'] as String? ?? 'User',
      text: data['text'] as String? ?? '',
      timestamp: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
