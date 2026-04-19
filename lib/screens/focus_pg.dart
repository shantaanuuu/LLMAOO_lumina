import 'dart:async';

import 'package:flutter/material.dart';

import '../services/focus_service.dart';

// ============================================================
// focus_pg.dart — Minimal, Subtle Focus Mode
// Theme: white · light-blue · indigo/violet · clean
// ============================================================

class FocusPage extends StatefulWidget {
  const FocusPage({super.key});

  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> {
  final FocusService _focusService = FocusService();

  Timer? _refreshTimer;
  FocusSnapshot? _snapshot;
  Stream<List<FocusSessionRecord>>? _sessionStream;
  bool _isLoading = true;
  bool _sessionRunning = false;
  DateTime? _sessionStartedAt;

  // Live session timer for display
  Timer? _uiTimer;
  int _elapsedSeconds = 0;

  @override
  void initState() {
    super.initState();
    _sessionStream = _focusService.watchSessions();
    _loadSnapshot();
  }

  Future<void> _loadSnapshot() async {
    setState(() => _isLoading = true);
    final snapshot = _sessionRunning && _sessionStartedAt != null
        ? await _focusService.analyzeRange(
            start: _sessionStartedAt!,
            end: DateTime.now(),
          )
        : await _focusService.analyzeLastHour();
    if (!mounted) return;
    setState(() {
      _snapshot = snapshot;
      _isLoading = false;
    });
  }

  Future<void> _grantPermission() async {
    await _focusService.grantPermission();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    await _loadSnapshot();
  }

  Future<void> _toggleSession() async {
    if (_sessionRunning) {
      _refreshTimer?.cancel();
      _uiTimer?.cancel();
      final endedAt = DateTime.now();
      final startedAt = _sessionStartedAt;
      FocusSnapshot? sessionSnapshot;

      if (startedAt != null) {
        sessionSnapshot = await _focusService.analyzeRange(
          start: startedAt,
          end: endedAt,
        );
        await _focusService.saveSession(
          snapshot: sessionSnapshot,
          startedAt: startedAt,
          endedAt: endedAt,
        );
      }

      await _loadSnapshot();
      if (!mounted) return;
      setState(() {
        _sessionRunning = false;
        _sessionStartedAt = null;
        _elapsedSeconds = 0;
        if (sessionSnapshot != null && sessionSnapshot.hasPermission) {
          _snapshot = sessionSnapshot;
        }
      });
      return;
    }

    setState(() {
      _sessionRunning = true;
      _sessionStartedAt = DateTime.now();
      _elapsedSeconds = 0;
    });

    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      _loadSnapshot();
    });

    _uiTimer?.cancel();
    _uiTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });

    _loadSnapshot();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _uiTimer?.cancel();
    super.dispose();
  }

  String get _elapsedLabel {
    final h = _elapsedSeconds ~/ 3600;
    final m = (_elapsedSeconds % 3600) ~/ 60;
    final s = _elapsedSeconds % 60;
    if (h > 0) {
      return '${h}h ${m.toString().padLeft(2, '0')}m';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAF4),
      body: SafeArea(
        child: _isLoading
            ? _buildLoading()
            : Column(
                children: [
                  _buildAppBar(),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _loadSnapshot,
                      color: const Color(0xFF8EB7A2),
                      child: ListView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                        children: [
                          if (snapshot == null || !snapshot.isSupported)
                            _buildUnsupportedState()
                          else if (!snapshot.hasPermission)
                            _buildPermissionState()
                          else ...[
                            if (_sessionRunning) _buildLiveSessionBanner(),
                            const SizedBox(height: 14),
                            _buildDebtCard(snapshot),
                            const SizedBox(height: 14),
                            _buildCurrentActivity(snapshot),
                            const SizedBox(height: 14),
                            _buildSessionStats(),
                            const SizedBox(height: 14),
                            _buildTimeline(snapshot),
                            if (snapshot.insightMessage != null) ...[
                              const SizedBox(height: 14),
                              _buildInsightCard(snapshot.insightMessage!),
                            ],
                            const SizedBox(height: 14),
                            _buildSessionHistory(),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (snapshot != null && snapshot.isSupported)
                    _buildBottomAction(snapshot),
                ],
              ),
      ),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: CircularProgressIndicator(
        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF8EB7A2)),
        strokeWidth: 2,
      ),
    );
  }

  Widget _buildAppBar() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFA3D2CA), width: 1)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFFFAFAF4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: Color(0xFF2E2E2E),
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF8EB7A2), Color(0xFFA3D2CA)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.psychology_alt_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Focus Mode',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2E2E2E),
                  ),
                ),
                Text(
                  'Context-switch intelligence',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFFA3D2CA),
                  ),
                ),
              ],
            ),
          ),
          if (_sessionRunning)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFA3D2CA).withAlpha(40),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0xFF8EB7A2)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Color(0xFF8EB7A2),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  const Text(
                    'Live',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF6B9E88),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLiveSessionBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF8EB7A2), Color(0xFFA3D2CA)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: Color(0xFFA7F3D0),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          const Text(
            'Session running',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const Spacer(),
          Text(
            _elapsedLabel,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDebtCard(FocusSnapshot snapshot) {
    final color = _statusColor(snapshot.status);
    final label = _statusLabel(snapshot.status);
    final scoreValue = snapshot.cognitiveDebtScore.clamp(0, 100) / 100;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFA3D2CA).withAlpha(60), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(6),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Text(
                'Cognitive Load',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2E2E2E),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: color.withAlpha(24),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          TweenAnimationBuilder<double>(
            duration: const Duration(milliseconds: 800),
            tween: Tween<double>(begin: 0, end: scoreValue),
            builder: (context, value, child) {
              final score = (value * 100).round();
              return Row(
                children: [
                  SizedBox(
                    width: 120,
                    height: 120,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CircularProgressIndicator(
                          value: value,
                          strokeWidth: 10,
                          backgroundColor: const Color(0xFFFAFAF4),
                          valueColor: AlwaysStoppedAnimation<Color>(color),
                          strokeCap: StrokeCap.round,
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$score',
                              style: const TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF2E2E2E),
                                height: 1,
                              ),
                            ),
                            const Text(
                              'score',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFA3D2CA),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _metricRow(
                          'App switches',
                          '${snapshot.switchCount}',
                          Icons.swap_horiz_rounded,
                        ),
                        const SizedBox(height: 12),
                        _metricRow(
                          'Session time',
                          _sessionStartedAt == null
                              ? 'Idle'
                              : '${DateTime.now().difference(_sessionStartedAt!).inMinutes}m',
                          Icons.timer_outlined,
                        ),
                        const SizedBox(height: 12),
                        _metricRow(
                          'Status',
                          label,
                          Icons.circle,
                          valueColor: color,
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _metricRow(
    String label,
    String value,
    IconData icon, {
    Color? valueColor,
  }) {
    return Row(
      children: [
        Icon(icon, size: 14, color: const Color(0xFFA3D2CA)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: valueColor ?? const Color(0xFF2E2E2E),
                ),
              ),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  color: Color(0xFFA3D2CA),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCurrentActivity(FocusSnapshot snapshot) {
    return _card(
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFA3D2CA).withAlpha(40),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.phone_android_rounded,
              color: Color(0xFF8EB7A2),
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Current App',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFA3D2CA),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _friendlyAppName(snapshot.currentApp),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2E2E2E),
                  ),
                ),
                Text(
                  '${snapshot.currentAppDuration.inMinutes} min on screen',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFA3D2CA),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeline(FocusSnapshot snapshot) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'App Timeline',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Color(0xFF2E2E2E),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Recent foreground apps',
            style: TextStyle(
              fontSize: 11,
              color: Color(0xFFA3D2CA),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 90,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: snapshot.events.length,
              separatorBuilder: (_, index) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final event = snapshot.events[index];
                final distraction = _isDistractionApp(event.app);
                final study = _isStudyApp(event.app);
                final accent = distraction
                    ? const Color(0xFFEF4444)
                    : study
                    ? const Color(0xFF8EB7A2)
                    : const Color(0xFF8EB7A2);

                return Container(
                  width: 110,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: accent.withAlpha(14),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: accent.withAlpha(30)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(Icons.apps_rounded, color: accent, size: 16),
                      ),
                      const Spacer(),
                      Text(
                        _friendlyAppName(event.app),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF2E2E2E),
                        ),
                      ),
                      Text(
                        '${event.duration.inMinutes}m',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionStats() {
    return StreamBuilder<List<FocusSessionRecord>>(
      stream: _sessionStream,
      builder: (context, snapshot) {
        final sessions = snapshot.data ?? const <FocusSessionRecord>[];
        final stats = FocusStats.fromSessions(sessions);

        return _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Focus Stats',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2E2E2E),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _statTile(
                      'Sessions',
                      '${stats.totalSessions}',
                      const Color(0xFF8EB7A2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _statTile(
                      'Avg Time',
                      '${stats.averageSessionMinutes.round()}m',
                      const Color(0xFF8EB7A2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _statTile(
                      'Focus',
                      '${stats.totalFocusMinutes}m',
                      const Color(0xFFA3D2CA),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSessionHistory() {
    return StreamBuilder<List<FocusSessionRecord>>(
      stream: _sessionStream,
      builder: (context, snapshot) {
        final sessions = snapshot.data ?? const <FocusSessionRecord>[];

        return _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Previous Sessions',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2E2E2E),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Saved when you stop Focus Mode',
                style: TextStyle(
                  fontSize: 11,
                  color: Color(0xFFA3D2CA),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 14),
              if (sessions.isEmpty)
                const Text(
                  'No completed focus sessions yet.',
                  style: TextStyle(
                    fontSize: 13,
                    color: Color(0xFFA3D2CA),
                    fontWeight: FontWeight.w500,
                  ),
                )
              else
                ...sessions.take(5).map((session) {
                  final color = _statusColor(session.status);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFAF4),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFA3D2CA).withAlpha(60)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${session.durationMinutes} min session',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF2E2E2E),
                                ),
                              ),
                              Text(
                                '${_formatSessionDate(session.startedAt)}  ·  ${_statusLabel(session.status)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFFA3D2CA),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              session.cognitiveDebtScore.toStringAsFixed(0),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: color,
                              ),
                            ),
                            const Text(
                              'sw',
                              style: TextStyle(
                                fontSize: 10,
                                color: Color(0xFFA3D2CA),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInsightCard(String message) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF6D186).withAlpha(50),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF6D186)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFF6D186).withAlpha(20),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.lightbulb_outline_rounded,
              color: Color(0xFFF6D186),
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Smart Insight',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2E2E2E),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: Color(0xFF2E2E2E),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionState() {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFA3D2CA).withAlpha(60)),
      ),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF8EB7A2), Color(0xFFA3D2CA)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Icon(
              Icons.lock_open_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Grant Usage Access',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Color(0xFF2E2E2E),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Focus Mode needs Android Usage Access to measure context switching.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.6,
              color: Color(0xFF2E2E2E),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _grantPermission,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF8EB7A2),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text(
                'Grant Permission',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnsupportedState() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFA3D2CA).withAlpha(60)),
      ),
      child: const Text(
        'Focus Mode currently supports Android usage access only.',
        style: TextStyle(
          fontSize: 13,
          color: Color(0xFF2E2E2E),
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildBottomAction(FocusSnapshot snapshot) {
    final permissionReady = snapshot.hasPermission;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFA3D2CA), width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: permissionReady ? _toggleSession : _grantPermission,
            style: FilledButton.styleFrom(
              backgroundColor: _sessionRunning
                  ? const Color(0xFFEF4444)
                  : const Color(0xFF8EB7A2),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _sessionRunning
                      ? Icons.stop_circle_outlined
                      : Icons.play_circle_outline_rounded,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  _sessionRunning ? 'Stop Session' : 'Start Focus Session',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── Shared UI Components ──────────────────────────────────

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFA3D2CA).withAlpha(60), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(5),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _statTile(String label, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withAlpha(12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: const Color(0xFFA3D2CA),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Helpers ────────────────────────────────────────────────

  String _friendlyAppName(String? packageName) {
    if (packageName == null || packageName.isEmpty) return 'No recent app';
    final parts = packageName.split('.');
    return parts.isEmpty ? packageName : parts.last.replaceAll('_', ' ');
  }

  String _formatSessionDate(DateTime value) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '${value.day} ${months[value.month - 1]} $hour:$minute';
  }

  String _statusLabel(FocusStatus status) {
    switch (status) {
      case FocusStatus.deepFocus:
        return 'Deep Focus';
      case FocusStatus.distracted:
        return 'Distracted';
      case FocusStatus.highSwitching:
        return 'High Switching';
    }
  }

  Color _statusColor(FocusStatus status) {
    switch (status) {
      case FocusStatus.deepFocus:
        return const Color(0xFF8EB7A2);
      case FocusStatus.distracted:
        return const Color(0xFFF6D186);
      case FocusStatus.highSwitching:
        return const Color(0xFFEF4444);
    }
  }

  bool _isStudyApp(String packageName) => _focusService.isStudyApp(packageName);
  bool _isDistractionApp(String packageName) =>
      _focusService.isDistractionApp(packageName);
}


