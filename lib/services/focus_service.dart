import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:usage_stats/usage_stats.dart';

class AppEvent {
  const AppEvent({required this.app, required this.start, required this.end});

  final String app;
  final DateTime start;
  final DateTime end;

  Duration get duration => end.difference(start);
}

enum FocusStatus { deepFocus, distracted, highSwitching }

class FocusSnapshot {
  const FocusSnapshot({
    required this.isSupported,
    required this.hasPermission,
    required this.events,
    required this.currentApp,
    required this.currentAppDuration,
    required this.cognitiveDebtScore,
    required this.switchCount,
    required this.studyMinutes,
    required this.distractionMinutes,
    required this.status,
    required this.insightMessage,
  });

  final bool isSupported;
  final bool hasPermission;
  final List<AppEvent> events;
  final String? currentApp;
  final Duration currentAppDuration;
  final double cognitiveDebtScore;
  final int switchCount;
  final int studyMinutes;
  final int distractionMinutes;
  final FocusStatus status;
  final String? insightMessage;

  factory FocusSnapshot.unsupported() {
    return const FocusSnapshot(
      isSupported: false,
      hasPermission: false,
      events: [],
      currentApp: null,
      currentAppDuration: Duration.zero,
      cognitiveDebtScore: 0,
      switchCount: 0,
      studyMinutes: 0,
      distractionMinutes: 0,
      status: FocusStatus.distracted,
      insightMessage: null,
    );
  }

  factory FocusSnapshot.permissionRequired() {
    return const FocusSnapshot(
      isSupported: true,
      hasPermission: false,
      events: [],
      currentApp: null,
      currentAppDuration: Duration.zero,
      cognitiveDebtScore: 0,
      switchCount: 0,
      studyMinutes: 0,
      distractionMinutes: 0,
      status: FocusStatus.distracted,
      insightMessage: null,
    );
  }
}

class FocusSessionRecord {
  const FocusSessionRecord({
    required this.id,
    required this.startedAt,
    required this.endedAt,
    required this.durationMinutes,
    required this.cognitiveDebtScore,
    required this.switchCount,
    required this.studyMinutes,
    required this.distractionMinutes,
    required this.status,
  });

  final String id;
  final DateTime startedAt;
  final DateTime endedAt;
  final int durationMinutes;
  final double cognitiveDebtScore;
  final int switchCount;
  final int studyMinutes;
  final int distractionMinutes;
  final FocusStatus status;

  factory FocusSessionRecord.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return FocusSessionRecord(
      id: doc.id,
      startedAt: (data['startedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      endedAt: (data['endedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      durationMinutes: data['durationMinutes'] as int? ?? 0,
      cognitiveDebtScore: (data['cognitiveDebtScore'] as num?)?.toDouble() ?? 0,
      switchCount: data['switchCount'] as int? ?? 0,
      studyMinutes: data['studyMinutes'] as int? ?? 0,
      distractionMinutes: data['distractionMinutes'] as int? ?? 0,
      status: _focusStatusFromString(data['status'] as String?),
    );
  }
}

class FocusStats {
  const FocusStats({
    required this.totalSessions,
    required this.averageSessionMinutes,
    required this.averageDebtScore,
    required this.totalFocusMinutes,
  });

  final int totalSessions;
  final double averageSessionMinutes;
  final double averageDebtScore;
  final int totalFocusMinutes;

  factory FocusStats.fromSessions(List<FocusSessionRecord> sessions) {
    if (sessions.isEmpty) {
      return const FocusStats(
        totalSessions: 0,
        averageSessionMinutes: 0,
        averageDebtScore: 0,
        totalFocusMinutes: 0,
      );
    }

    final totalMinutes = sessions.fold<int>(
      0,
      (accumulator, session) => accumulator + session.durationMinutes,
    );
    final avgMinutes = totalMinutes / sessions.length;
    final avgDebt =
        sessions.fold<double>(
          0,
          (accumulator, session) => accumulator + session.cognitiveDebtScore,
        ) /
        sessions.length;

    return FocusStats(
      totalSessions: sessions.length,
      averageSessionMinutes: avgMinutes,
      averageDebtScore: avgDebt,
      totalFocusMinutes: totalMinutes,
    );
  }
}

class FocusService {
  FocusService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  Future<bool> hasUsagePermission() async {
    if (!Platform.isAndroid) return false;
    return (await UsageStats.checkUsagePermission()) ?? false;
  }

  Future<void> grantPermission() async {
    if (!Platform.isAndroid) return;
    UsageStats.grantUsagePermission();
  }

  Future<FocusSnapshot> analyzeLastHour({DateTime? anchor}) async {
    final end = anchor ?? DateTime.now();
    final start = end.subtract(const Duration(hours: 1));
    return analyzeRange(start: start, end: end);
  }

  Future<FocusSnapshot> analyzeRange({
    required DateTime start,
    required DateTime end,
  }) async {
    if (!Platform.isAndroid) {
      return FocusSnapshot.unsupported();
    }

    final permissionGranted = await hasUsagePermission();
    if (!permissionGranted) {
      return FocusSnapshot.permissionRequired();
    }

    final rawEvents = await UsageStats.queryEvents(start, end);

    final foregroundEvents =
        rawEvents
            .where(
              (event) =>
                  _isForegroundEvent(event.eventType) &&
                  (event.packageName?.trim().isNotEmpty ?? false),
            )
            .map(
              (event) => (
                package: event.packageName!.trim(),
                time: _parseTimestamp(event.timeStamp),
              ),
            )
            .where((event) => event.time != null)
            .map((event) => (package: event.package, time: event.time!))
            .where((event) => !_isIgnoredPackage(event.package))
            .toList()
          ..sort((a, b) => a.time.compareTo(b.time));

    final cleanedEvents = <({String package, DateTime time})>[];
    for (final event in foregroundEvents) {
      if (cleanedEvents.isEmpty ||
          cleanedEvents.last.package != event.package) {
        cleanedEvents.add(event);
      }
    }

    final appEvents = <AppEvent>[];
    for (var i = 0; i < cleanedEvents.length; i++) {
      final current = cleanedEvents[i];
      final nextTime = i + 1 < cleanedEvents.length
          ? cleanedEvents[i + 1].time
          : end;
      final safeEnd = nextTime.isAfter(current.time) ? nextTime : current.time;
      final entry = AppEvent(
        app: current.package,
        start: current.time,
        end: safeEnd,
      );
      if (entry.duration.inSeconds > 8) {
        appEvents.add(entry);
      }
    }

    final switchCount = appEvents.length > 1 ? appEvents.length - 1 : 0;
    var debt = 0.0;
    var studyMinutes = 0;
    var distractionMinutes = 0;

    for (final event in appEvents) {
      final minutes = event.duration.inSeconds / 60;
      debt += 10 / (minutes + 1);

      if (isStudyApp(event.app)) {
        studyMinutes += event.duration.inMinutes;
      }
      if (isDistractionApp(event.app)) {
        distractionMinutes += event.duration.inMinutes;
      }
    }

    final normalizedScore =
        (debt * 5.5) +
        (switchCount * 6.5) +
        (distractionMinutes * 1.4) -
        (studyMinutes * 0.55);
    final score = normalizedScore.clamp(0, 100).toDouble();

    final status = score < 35
        ? FocusStatus.deepFocus
        : score < 65
        ? FocusStatus.distracted
        : FocusStatus.highSwitching;

    final insight =
        (status == FocusStatus.highSwitching ||
            distractionMinutes > studyMinutes)
        ? 'You said you were studying. Your phone disagrees.'
        : null;

    final currentApp = appEvents.isEmpty ? null : appEvents.last.app;
    final currentDuration = appEvents.isEmpty
        ? Duration.zero
        : appEvents.last.duration;

    return FocusSnapshot(
      isSupported: true,
      hasPermission: true,
      events: appEvents.reversed.take(8).toList(),
      currentApp: currentApp,
      currentAppDuration: currentDuration,
      cognitiveDebtScore: score,
      switchCount: switchCount,
      studyMinutes: studyMinutes,
      distractionMinutes: distractionMinutes,
      status: status,
      insightMessage: insight,
    );
  }

  Future<void> saveSession({
    required FocusSnapshot snapshot,
    required DateTime startedAt,
    required DateTime endedAt,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return;

    await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('focus_sessions')
        .add({
          'startedAt': Timestamp.fromDate(startedAt),
          'endedAt': Timestamp.fromDate(endedAt),
          'durationMinutes': endedAt.difference(startedAt).inMinutes,
          'cognitiveDebtScore': snapshot.cognitiveDebtScore,
          'switchCount': snapshot.switchCount,
          'studyMinutes': snapshot.studyMinutes,
          'distractionMinutes': snapshot.distractionMinutes,
          'status': snapshot.status.name,
          'createdAt': FieldValue.serverTimestamp(),
        });
  }

  Stream<List<FocusSessionRecord>> watchSessions() {
    final user = _auth.currentUser;
    if (user == null) {
      return Stream.value(const []);
    }

    return _firestore
        .collection('users')
        .doc(user.uid)
        .collection('focus_sessions')
        .orderBy('startedAt', descending: true)
        .limit(12)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map(FocusSessionRecord.fromDocument).toList(),
        );
  }

  bool _isForegroundEvent(String? eventType) {
    final normalized = (eventType ?? '').toUpperCase();
    return normalized.contains('MOVE_TO_FOREGROUND') ||
        normalized.contains('ACTIVITY_RESUMED') ||
        normalized == '1';
  }

  DateTime? _parseTimestamp(String? value) {
    final millis = int.tryParse(value ?? '');
    if (millis == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }

  bool _isIgnoredPackage(String packageName) {
    final value = packageName.toLowerCase();
    return value.contains('com.example.lumina') ||
        value.contains('systemui') ||
        value.contains('launcher') ||
        value.contains('inputmethod') ||
        value.contains('keyboard');
  }

  bool isStudyApp(String packageName) {
    final value = packageName.toLowerCase();
    const studyKeywords = [
      'docs',
      'drive',
      'keep',
      'notes',
      'notion',
      'pdf',
      'classroom',
      'word',
      'slides',
      'onenote',
      'evernote',
      'leetcode',
      'coursera',
      'udemy',
    ];
    return studyKeywords.any(value.contains);
  }

  bool isDistractionApp(String packageName) {
    final value = packageName.toLowerCase();
    const distractionKeywords = [
      'youtube',
      'instagram',
      'facebook',
      'netflix',
      'snapchat',
      'x.',
      'twitter',
      'reels',
      'game',
      'pubg',
      'freefire',
      'discord',
    ];
    return distractionKeywords.any(value.contains);
  }
}

FocusStatus _focusStatusFromString(String? value) {
  switch (value) {
    case 'deepFocus':
      return FocusStatus.deepFocus;
    case 'highSwitching':
      return FocusStatus.highSwitching;
    case 'distracted':
    default:
      return FocusStatus.distracted;
  }
}
