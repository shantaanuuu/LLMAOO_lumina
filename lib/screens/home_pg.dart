// ============================================================
// home_pg.dart  –  Lumina Dashboard  (Redesigned v5)
//
// Color palette:
//   #FAFAF4  Soft Cream      → background
//   #8EB7A2  Sage Green      → primary accent
//   #A3D2CA  Mint Mist       → secondary / soft fills
//   #2E2E2E  Charcoal Gray   → primary text
//   #F6D186  Muted Sunlight  → warm highlights
//
// Layout (top → bottom):
//   1. Minimal top bar  (Lumina wordmark · AI button · avatar)
//   2. Greeting
//   3. 4-block grid:
//        [Attendance%]  [2nd Brain / RAG]
//        [Focus Mode]   [Group Chat]
//   4. Study Squads strip
//   5. Calendar shortcut card
//   6. Today's Schedule  ← from timetable
//   7. Upcoming Tasks    ← from Firebase
// ============================================================

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'calendar_pg.dart';
import '../models/squad_models.dart';
import '../models/task_item.dart';
import '../services/squad_service.dart';
import '../services/timetable_service.dart';
import '../services/attendance_service.dart';
import '../services/task_service.dart';
import '../services/auth_session.dart';
import '../widgets/app_bottom_nav.dart';
import '../utils/app_routes.dart';

// ── Palette constants ─────────────────────────────────────────

const _cream   = Color(0xFFFAFAF4);
const _sage    = Color(0xFF8EB7A2);
const _mint    = Color(0xFFA3D2CA);
const _charcoal = Color(0xFF2E2E2E);
const _sun     = Color(0xFFF6D186);
const _white   = Colors.white;

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _navIndex = 0;

  // ── User ──────────────────────────────────────────────────────
  String _displayName = 'Student';
  String _avatarUrl   = '';
  String get _firstName => _displayName.split(' ').first;

  // ── Timetable – real-time stream ─────────────────────────────
  Map<String, List<Map<String, String>>> _timetable = {};
  Map<String, dynamic>? _stressData;
  bool _calendarLoading = true;
  StreamSubscription<TimetableSnapshot?>? _timetableSub;

  // ── Attendance – real-time stream ────────────────────────────
  double _overallAttendance = 0;
  bool _attendanceLoaded = false;
  StreamSubscription<List<AttendanceRecord>>? _attendanceSub;

  // ── Tasks – real-time stream ──────────────────────────────────
  final _taskService = TaskService();
  List<TaskItem> _pendingTasks = [];
  StreamSubscription<List<TaskItem>>? _taskSub;

  @override
  void initState() {
    super.initState();
    _initUser();
    _subscribeTimetable();
    _subscribeAttendance();
    _subscribeTasks();
    _loadStress();
  }

  @override
  void dispose() {
    _timetableSub?.cancel();
    _attendanceSub?.cancel();
    _taskSub?.cancel();
    super.dispose();
  }

  // ── Init user ─────────────────────────────────────────────────

  void _initUser() {
    final u = FirebaseAuth.instance.currentUser;
    if (u != null) {
      setState(() {
        _displayName = u.displayName ?? u.email?.split('@').first ?? 'Student';
        _avatarUrl   = u.photoURL ?? '';
      });
    }
  }

  // ── Subscribe: timetable (real-time) ─────────────────────────

  void _subscribeTimetable() {
    _timetableSub = TimetableService.watchTimetable().listen(
      (snap) {
        if (!mounted) return;
        setState(() {
          _timetable = snap?.timetable ?? {};
          _calendarLoading = false;
        });
      },
      onError: (_) {
        if (mounted) setState(() => _calendarLoading = false);
      },
    );
  }

  // ── Load stress (one-shot, optional) ─────────────────────────

  Future<void> _loadStress() async {
    final token = AuthSession.googleAccessToken;
    if (token == null || token.isEmpty) return;
    try {
      final res = await http.post(
        Uri.parse('http://10.10.120.181:5000/analyze-stress'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'access_token': token}),
      ).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200 && mounted) {
        setState(() =>
            _stressData = jsonDecode(res.body) as Map<String, dynamic>);
      }
    } catch (_) {}
  }

  // ── Subscribe: attendance (real-time) ────────────────────────

  void _subscribeAttendance() {
    _attendanceSub = AttendanceService.watchAll().listen(
      (records) {
        if (!mounted) return;
        final total    = records.fold(0, (s, r) => s + r.total);
        final attended = records.fold(0, (s, r) => s + r.attended);
        setState(() {
          _overallAttendance =
              total == 0 ? 0 : (attended / total) * 100;
          _attendanceLoaded = true;
        });
      },
      onError: (_) {
        if (mounted) setState(() => _attendanceLoaded = true);
      },
    );
  }

  // ── Subscribe: tasks (real-time) ─────────────────────────────

  void _subscribeTasks() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    _taskSub = _taskService.watchTasks(uid).listen(
      (tasks) {
        if (!mounted) return;
        setState(() {
          _pendingTasks = tasks
              .where((t) =>
                  t.status == TaskStatus.todo ||
                  t.status == TaskStatus.doing)
              .take(3)
              .toList();
        });
      },
    );
  }

  // ── Calendar helper ───────────────────────────────────────────

  void _openCalendar() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CalendarPage(
          timetable: Map<String, dynamic>.from(_timetable),
          stressData: _stressData,
        ),
      ),
    );
  }

  // ── Today's timetable slots ───────────────────────────────────

  List<Map<String, String>> get _todaySlots {
    final day = [
      'Monday', 'Tuesday', 'Wednesday', 'Thursday',
      'Friday', 'Saturday', 'Sunday'
    ][DateTime.now().weekday - 1];
    for (final e in _timetable.entries) {
      if (e.key.toLowerCase().startsWith(day.toLowerCase())) return e.value;
    }
    return [];
  }

  // ── Navigation ────────────────────────────────────────────────

  void _onNavTap(int index) {
    if (index == _navIndex) return;
    final routes = [
      AppRoutes.dashboard,
      AppRoutes.timetable,
      AppRoutes.attendance,
      AppRoutes.tasks,
      AppRoutes.expenses,
    ];
    if (index == 0) {
      setState(() => _navIndex = 0);
    } else {
      Navigator.pushNamed(context, routes[index])
          .then((_) => setState(() => _navIndex = 0));
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      bottomNavigationBar:
          AppBottomNav(currentIndex: _navIndex, onTap: _onNavTap),
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _buildTopBar()),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 100),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _buildGreeting(),
                  const SizedBox(height: 20),
                  _buildGrid(),
                  const SizedBox(height: 24),
                  _buildStudySquads(),
                  const SizedBox(height: 24),
                  _buildCalendarCard(),

                  _buildSectionLabel('Upcoming Tasks', AppRoutes.tasks),
                  const SizedBox(height: 12),
                  _buildTasksSection(),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Top Bar ──────────────────────────────────────────────────

  Widget _buildTopBar() {
    return Container(
      color: _cream,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
      child: Row(children: [
        // Wordmark
        Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset(
              'image/image.png',
              width: 30,
              height: 30,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 8),
          const Text('Lumina',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: _charcoal,
                letterSpacing: -0.5,
              )),
        ]),
        const Spacer(),
        // AI button — minimal circle
        GestureDetector(
          onTap: () => Navigator.pushNamed(context, AppRoutes.assistant),
          child: Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              color: _charcoal,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.auto_awesome_rounded,
                color: _white, size: 18),
          ),
        ),
        const SizedBox(width: 10),
        // Bell button for Alerts
        GestureDetector(
          onTap: () => Navigator.pushNamed(context, '/alerts'),
          child: Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              color: _white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _charcoal.withAlpha(20)),
            ),
            child: const Icon(Icons.notifications_none_rounded,
                color: _charcoal, size: 20),
          ),
        ),
        const SizedBox(width: 10),
        // Avatar
        GestureDetector(
          onTap: () => Navigator.pushNamed(context, AppRoutes.profile),
          child: _buildAvatar(),
        ),
      ]),
    );
  }

  Widget _buildAvatar() {
    if (_avatarUrl.isNotEmpty) {
      return CircleAvatar(
          radius: 17, backgroundImage: NetworkImage(_avatarUrl));
    }
    final initials = _displayName.split(' ').take(2)
        .map((w) => w.isNotEmpty ? w[0].toUpperCase() : '').join();
    return CircleAvatar(
      radius: 17,
      backgroundColor: _sage.withAlpha(60),
      child: Text(initials,
          style: const TextStyle(
              fontSize: 12, fontWeight: FontWeight.w800, color: _sage)),
    );
  }

  // ── Greeting ─────────────────────────────────────────────────

  Widget _buildGreeting() {
    final h = DateTime.now().hour;
    final greeting = h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('$greeting, $_firstName 👋',
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: _charcoal,
            letterSpacing: -0.5,
          )),
      const SizedBox(height: 3),
      Text(_formattedDate(),
          style: TextStyle(
              fontSize: 13, color: _charcoal.withAlpha(120), fontWeight: FontWeight.w500)),
    ]);
  }

  String _formattedDate() {
    final now = DateTime.now();
    const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    const days   = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
    return '${days[now.weekday - 1]}, ${now.day} ${months[now.month - 1]} ${now.year}';
  }

  // ── 4-Block Grid ──────────────────────────────────────────────

  Widget _buildGrid() {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.05,
      children: [
        _GridCard(
          onTap: () => Navigator.pushNamed(context, AppRoutes.attendance),
          bg: _sage,
          child: _AttendanceGridContent(
            percent: _overallAttendance,
            loaded: _attendanceLoaded,
          ),
        ),
        _GridCard(
          onTap: () => Navigator.pushNamed(context, AppRoutes.assistant),
          bg: _sun,
          child: const _SimpleGridContent(
            icon: Icons.psychology_rounded,
            label: '2nd Brain',
            sub: 'RAG · Coming soon',
            iconColor: _charcoal,
            textColor: _charcoal,
          ),
        ),
        _GridCard(
          onTap: () => Navigator.pushNamed(context, AppRoutes.focus),
          bg: _mint,
          child: const _SimpleGridContent(
            icon: Icons.timer_outlined,
            label: 'Focus Mode',
            sub: 'Deep work timer',
            iconColor: _charcoal,
            textColor: _charcoal,
          ),
        ),
        _GridCard(
          onTap: () => Navigator.pushNamed(context, AppRoutes.groupChat),
          bg: _cream,
          border: true,
          child: const _SimpleGridContent(
            icon: Icons.forum_rounded,
            label: 'Group Chat',
            sub: 'Study together',
            iconColor: _sage,
            textColor: _charcoal,
          ),
        ),
      ],
    );
  }

  // ── Study Squads ──────────────────────────────────────────────

  Widget _buildStudySquads() {
    final me = FirebaseAuth.instance.currentUser;
    if (me == null) return const SizedBox.shrink();

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _buildSectionLabel('Study Squads', AppRoutes.studySquads),
      const SizedBox(height: 12),
      StreamBuilder<List<StudySquad>>(
        stream: SquadService.watchMySquads(),
        builder: (ctx, snap) {
          final squads = snap.data ?? [];
          if (squads.isEmpty) return _squadsEmptyCta();
          return SizedBox(
            height: 96,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: squads.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (ctx, i) {
                if (i == squads.length) return _addSquadChip();
                return _SquadChip(squad: squads[i]);
              },
            ),
          );
        },
      ),
    ]);
  }

  Widget _squadsEmptyCta() {
    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, AppRoutes.studySquads),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: _sage.withAlpha(30),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _sage.withAlpha(60)),
        ),
        child: Row(children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
                color: _sage.withAlpha(60),
                borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.groups_3_rounded, color: _sage, size: 22),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Study Squads',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _charcoal)),
              SizedBox(height: 2),
              Text('Focus together with friends',
                  style: TextStyle(fontSize: 12, color: _sage)),
            ]),
          ),
          const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: _sage),
        ]),
      ),
    );
  }

  Widget _addSquadChip() {
    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, AppRoutes.studySquads),
      child: Container(
        width: 72,
        decoration: BoxDecoration(
          color: _white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _sage.withAlpha(60)),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.add_rounded, color: _sage, size: 22),
          const SizedBox(height: 4),
          Text('New',
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w700, color: _sage)),
        ]),
      ),
    );
  }

  // ── Calendar Card ─────────────────────────────────────────────

  Widget _buildCalendarCard() {
    return GestureDetector(
      onTap: _openCalendar,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: _charcoal,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 38, height: 38,
              decoration: BoxDecoration(
                  color: _white.withAlpha(20),
                  borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.calendar_month_rounded,
                  color: _white, size: 20),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Calendar',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: _white)),
                Text('Tap to open full view',
                    style: TextStyle(fontSize: 11, color: Colors.white54)),
              ]),
            ),
            const Icon(Icons.arrow_forward_ios_rounded,
                size: 13, color: Colors.white38),
          ]),
          const SizedBox(height: 14),
          if (_calendarLoading)
            const LinearProgressIndicator(color: _sage, backgroundColor: Colors.white12)
          else if (_todaySlots.isEmpty)
            Text('No classes today 🎉',
                style: TextStyle(fontSize: 13, color: _white.withAlpha(160)))
          else
            Column(
              children: _todaySlots.take(3).toList().asMap().entries.map((e) {
                final accents = [_sage, _sun, _mint];
                final accent = accents[e.key % accents.length];
                final slot   = e.value;
                return Container(
                  margin: EdgeInsets.only(
                      bottom: e.key < _todaySlots.take(3).length - 1 ? 8 : 0),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: _white.withAlpha(12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(children: [
                    Container(
                        width: 3, height: 32,
                        decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(99))),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(slot['subject'] ?? '—',
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _white)),
                        if ((slot['time'] ?? '').isNotEmpty)
                          Text(slot['time']!,
                              style: TextStyle(
                                  fontSize: 11, color: _white.withAlpha(140))),
                      ]),
                    ),
                  ]),
                );
              }).toList(),
            ),
        ]),
      ),
    );
  }

  // ── Section label ─────────────────────────────────────────────

  Widget _buildSectionLabel(String title, String route) {
    return Row(children: [
      Text(title,
          style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _charcoal,
              letterSpacing: -0.2)),
      const Spacer(),
      GestureDetector(
        onTap: () => Navigator.pushNamed(context, route),
        child: Text('See all',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: _sage)),
      ),
    ]);
  }

  // ── Tasks Section ─────────────────────────────────────────────

  Widget _buildTasksSection() {
    if (_pendingTasks.isEmpty) {
      return _emptyBox('No pending tasks 🎉');
    }
    final statusColors = {
      TaskStatus.todo:  _sun,
      TaskStatus.doing: _sage,
      TaskStatus.done:  _mint,
    };
    final statusLabels = {
      TaskStatus.todo:  'To Do',
      TaskStatus.doing: 'Doing',
      TaskStatus.done:  'Done',
    };
    return Column(
      children: _pendingTasks.map((task) {
        final color = statusColors[task.status] ?? _sage;
        final label = statusLabels[task.status] ?? '';
        return GestureDetector(
          onTap: () => Navigator.pushNamed(context, AppRoutes.tasks),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: _white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                    color: _charcoal.withAlpha(8), blurRadius: 8,
                    offset: const Offset(0, 2)),
              ],
            ),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                    color: color.withAlpha(50),
                    borderRadius: BorderRadius.circular(8)),
                child: Text(label,
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: _charcoal.withAlpha(180))),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(task.title,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _charcoal),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
              Icon(Icons.chevron_right_rounded,
                  size: 18, color: _charcoal.withAlpha(80)),
            ]),
          ),
        );
      }).toList(),
    );
  }

  Widget _emptyBox(String msg) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _charcoal.withAlpha(15)),
      ),
      child: Center(
        child: Text(msg,
            style: TextStyle(
                fontSize: 13,
                color: _charcoal.withAlpha(120),
                fontWeight: FontWeight.w500)),
      ),
    );
  }
}

// ============================================================
// _GridCard
// ============================================================

class _GridCard extends StatelessWidget {
  final Widget child;
  final Color bg;
  final VoidCallback onTap;
  final bool border;

  const _GridCard({
    required this.child,
    required this.bg,
    required this.onTap,
    this.border = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: border ? Border.all(color: _charcoal.withAlpha(15)) : null,
          boxShadow: [
            BoxShadow(
              color: _charcoal.withAlpha(10),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: child,
      ),
    );
  }
}

// ============================================================
// _AttendanceGridContent
// ============================================================

class _AttendanceGridContent extends StatelessWidget {
  final double percent;
  final bool loaded;
  const _AttendanceGridContent({required this.percent, required this.loaded});

  @override
  Widget build(BuildContext context) {
    final good = percent >= 75;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Container(
          width: 38, height: 38,
          decoration: BoxDecoration(
            color: _white.withAlpha(60),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.fact_check_rounded, color: _white, size: 20),
        ),
        const Spacer(),
        loaded
            ? Text(
                percent == 0 ? '—%' : '${percent.toStringAsFixed(1)}%',
                style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: _white,
                    letterSpacing: -1),
              )
            : const SizedBox(
                width: 20, height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white70)),
        const SizedBox(height: 4),
        Text(
          'Attendance',
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _white.withAlpha(200)),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (percent / 100).clamp(0.0, 1.0),
            minHeight: 4,
            backgroundColor: _white.withAlpha(40),
            valueColor: AlwaysStoppedAnimation<Color>(
                good ? const Color(0xFFF6D186) : const Color(0xFFFECACA)),
          ),
        ),
      ],
    );
  }
}

// ============================================================
// _SimpleGridContent
// ============================================================

class _SimpleGridContent extends StatelessWidget {
  final IconData icon;
  final String label;
  final String sub;
  final Color iconColor;
  final Color textColor;
  const _SimpleGridContent({
    required this.icon,
    required this.label,
    required this.sub,
    required this.iconColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Container(
          width: 38, height: 38,
          decoration: BoxDecoration(
            color: Colors.black.withAlpha(12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        const Spacer(),
        Text(label,
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: textColor,
                letterSpacing: -0.2)),
        const SizedBox(height: 4),
        Text(sub,
            style: TextStyle(
                fontSize: 11,
                color: textColor.withAlpha(140),
                fontWeight: FontWeight.w500)),
      ],
    );
  }
}

// ============================================================
// _SquadChip
// ============================================================

class _SquadChip extends StatelessWidget {
  final StudySquad squad;
  const _SquadChip({required this.squad});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, AppRoutes.studySquads),
      child: Container(
        width: 80,
        decoration: BoxDecoration(
          color: _white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _sage.withAlpha(50)),
          boxShadow: [
            BoxShadow(
                color: _charcoal.withAlpha(6), blurRadius: 6,
                offset: const Offset(0, 2)),
          ],
        ),
        child: Stack(children: [
          Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              width: 44, height: 44,
              margin: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(
                color: _mint.withAlpha(60),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child:
                    Text(squad.emoji, style: const TextStyle(fontSize: 20)),
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(squad.name,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 10, fontWeight: FontWeight.w700, color: _charcoal)),
            ),
            Text('${squad.members.length}m',
                style: TextStyle(fontSize: 9, color: _charcoal.withAlpha(100))),
          ]),
          Positioned(
              top: 6, right: 6,
              child: _LiveDot(squadId: squad.id)),
        ]),
      ),
    );
  }
}

class _LiveDot extends StatelessWidget {
  final String squadId;
  const _LiveDot({required this.squadId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MemberPresence>>(
      stream: SquadService.watchPresence(squadId),
      builder: (_, snap) {
        final live =
            (snap.data ?? []).where((p) => p.isInFocus).length;
        if (live == 0) return const SizedBox.shrink();
        return Container(
          width: 16, height: 16,
          decoration: const BoxDecoration(
              color: Color(0xFF22C55E), shape: BoxShape.circle),
          child: Center(
              child: Text('$live',
                  style: const TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      color: _white))),
        );
      },
    );
  }
}
