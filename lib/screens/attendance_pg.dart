// ============================================================
// attendance_pg.dart  (Lumina v4 – nuclear fix edition)
//
// On page load: auto-detects if attendance has more subjects
// than the timetable and auto-replaces to fix it immediately.
// ============================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../services/attendance_service.dart';
import '../services/timetable_service.dart';
import '../widgets/app_bottom_nav.dart';
import '../utils/app_routes.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AttendancePage extends StatefulWidget {
  const AttendancePage({super.key});

  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage>
    with SingleTickerProviderStateMixin {
  static const int _navIndex = 2;

  List<AttendanceRecord> _subjects = [];
  bool _isLoading = true;
  bool _isSyncing = false;
  bool _autoFixed = false; // prevent infinite auto-fix loops
  StreamSubscription<List<AttendanceRecord>>? _sub;
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();
    _autoFixThenListen();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _anim.dispose();
    super.dispose();
  }

  // ── Step 1: Auto-fix on page open ────────────────────────────
  // Fetches timetable subjects once. If attendance count != timetable count,
  // nukes attendance and re-populates with exactly the timetable subjects.
  // Then starts the real-time stream.

  Future<void> _autoFixThenListen() async {
    _startListening(); // ✅ start UI immediately

    try {
      final timetableSubjects = await TimetableService.getUniqueSubjects();

      if (timetableSubjects.isNotEmpty && !_autoFixed) {
        _autoFixed = true;

        // ✅ run in background (no waiting)
        Future.microtask(() async {
          final existing = await AttendanceService.watchAll().first;

          if (existing.isEmpty) {
            await AttendanceService.replaceAllWithTimetable(timetableSubjects);
          }
        });
      }
    } catch (_) {}
  }

  // ── Step 2: Real-time stream ──────────────────────────────────

  void _startListening() {
    _sub = AttendanceService.watchAll().listen(
      (records) {
        if (!mounted) return;
        setState(() {
          _subjects = records;
          _isLoading = false;
        });
      },
      onError: (_) {
        if (mounted) setState(() => _isLoading = false);
      },
    );
  }

  // ── Computed stats ────────────────────────────────────────────

  int get _totalAttended => _subjects.fold(0, (s, r) => s + r.attended);
  int get _totalClasses => _subjects.fold(0, (s, r) => s + r.total);
  double get _overallPercent =>
      _totalClasses == 0 ? 0 : (_totalAttended / _totalClasses) * 100;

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
    Navigator.pushReplacementNamed(context, routes[index]);
  }

  // ── Manual Sync (forced replace) ─────────────────────────────

  Future<void> _forceSync() async {
    setState(() => _isSyncing = true);
    try {
      final subjects = await TimetableService.getUniqueSubjects();
      if (subjects.isEmpty) {
        _showInfo(
          'No timetable found. Scan a timetable first in the Timetable page.',
        );
        return;
      }
      await AttendanceService.replaceAllWithTimetable(subjects);
      _showSuccess('Synced ${subjects.length} subjects from timetable ✅');
    } catch (e) {
      _showError('Sync failed: $e');
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  // ── Clear All ─────────────────────────────────────────────────

  Future<void> _confirmClearAll() async {
    if (_subjects.isEmpty) {
      _showInfo('Nothing to clear.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.delete_sweep_rounded, color: Color(0xFFEF4444)),
            SizedBox(width: 8),
            Text('Clear All?', style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        content: const Text(
          'This deletes every attendance record.\nYou can re-import from your timetable afterwards.',
          style: TextStyle(color: Color(0xFF6B7280), height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() => _isLoading = true);
      await AttendanceService.clearAllSubjects();
      _autoFixed = false; // allow re-fix next time
      if (mounted) setState(() => _isLoading = false);
      _showSuccess('Cleared. Tap ↻ to re-import from timetable.');
    }
  }

  // ── Snackbars ─────────────────────────────────────────────────

  void _showSuccess(String msg) => _snack(msg, const Color(0xFF8EB7A2));
  void _showError(String msg) => _snack(msg, const Color(0xFFEF4444));
  void _showInfo(String msg) => _snack(msg, const Color(0xFF2E2E2E));

  void _snack(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  // ── Detail / Attendance Entry Sheet ──────────────────────────

  Future<void> _openDetailSheet(AttendanceRecord record) async {
    final totalCtrl = TextEditingController(
      text: record.total > 0 ? '${record.total}' : '',
    );
    final attendedCtrl = TextEditingController(
      text: record.attended > 0 ? '${record.attended}' : '',
    );
    final formKey = GlobalKey<FormState>();
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    bool? todayStatus = record.dailyLog[today];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Handle bar
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF8EB7A2),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.menu_book_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                record.name,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF2E2E2E),
                                ),
                              ),
                              Text(
                                record.total == 0
                                    ? 'Not tracked yet'
                                    : '${record.percentage.toStringAsFixed(1)}% attendance',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: record.total == 0
                                      ? const Color(0xFFA3D2CA)
                                      : record.isSafe
                                      ? const Color(0xFF8EB7A2)
                                      : const Color(0xFFEF4444),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 22),

                    // ── Section: Lecture Count ─────────────────
                    _sheetLabel('📋  LECTURE COUNT'),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _numField(
                            ctrl: totalCtrl,
                            label: 'Total Lectures',
                            icon: Icons.calendar_today_rounded,
                            hint: '30',
                            validator: (v) {
                              if (v == null || v.trim().isEmpty)
                                return 'Required';
                              if (int.tryParse(v.trim()) == null)
                                return 'Must be a number';
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _numField(
                            ctrl: attendedCtrl,
                            label: 'Attended',
                            icon: Icons.check_circle_outline_rounded,
                            hint: '24',
                            validator: (v) {
                              if (v == null || v.trim().isEmpty)
                                return 'Required';
                              final a = int.tryParse(v.trim());
                              if (a == null) return 'Must be a number';
                              final t =
                                  int.tryParse(totalCtrl.text.trim()) ?? 0;
                              if (a > t) return 'Cannot exceed total';
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 22),

                    // ── Section: Today's Class ─────────────────
                    _sheetLabel(
                      "📅  TODAY'S CLASS  (${DateFormat('EEE, d MMM').format(DateTime.now())})",
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setLocal(() => todayStatus = true),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              decoration: BoxDecoration(
                                color: todayStatus == true
                                    ? const Color(0xFF8EB7A2)
                                    : const Color(0xFFF0FDF4),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: todayStatus == true
                                      ? const Color(0xFF8EB7A2)
                                      : const Color(0xFFA3D2CA),
                                  width: 2,
                                ),
                              ),
                              child: Column(
                                children: [
                                  const Text(
                                    '✅',
                                    style: TextStyle(fontSize: 26),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Present',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: todayStatus == true
                                          ? Colors.white
                                          : const Color(0xFF10B981),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setLocal(() => todayStatus = false),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              decoration: BoxDecoration(
                                color: todayStatus == false
                                    ? const Color(0xFFEF4444)
                                    : const Color(0xFFFAFAF4),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: todayStatus == false
                                      ? const Color(0xFFEF4444)
                                      : const Color(0xFFF6D186),
                                  width: 2,
                                ),
                              ),
                              child: Column(
                                children: [
                                  const Text(
                                    '❌',
                                    style: TextStyle(fontSize: 26),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Absent',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: todayStatus == false
                                          ? Colors.white
                                          : const Color(0xFFEF4444),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    if (record.dailyLog[today] != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Previously marked: ${record.dailyLog[today]! ? "Present ✅" : "Absent ❌"}. Tap to change.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),

                    const SizedBox(height: 26),

                    // ── Save button ─────────────────────────────
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;

                          final previousMark = record.dailyLog[today];
                          int newTotal = int.parse(totalCtrl.text.trim());
                          int newAttended = int.parse(attendedCtrl.text.trim());
                          final newLog = Map<String, bool>.from(
                            record.dailyLog,
                          );

                          // Apply today's marking on top of entered totals
                          if (todayStatus != null &&
                              todayStatus != previousMark) {
                            // Undo previous mark if any
                            if (previousMark != null) {
                              newTotal--;
                              if (previousMark) newAttended--;
                            }
                            // Apply new mark
                            newTotal++;
                            if (todayStatus!) newAttended++;
                            newLog[today] = todayStatus!;
                          } else if (todayStatus != null) {
                            newLog[today] = todayStatus!;
                          }

                          final updated = record.copyWith(
                            attended: newAttended.clamp(0, 99999),
                            total: newTotal.clamp(0, 99999),
                            dailyLog: newLog,
                          );

                          Navigator.pop(ctx);

                          await AttendanceService.upsertSubject(updated);

                          // ✅ STEP 1: declare first
                          final percent = updated.percentage;

                          String message = "";
                          Color color = Colors.grey;

                          // ✅ STEP 2: assign values
                          if (percent <= 75) {
                            message = "❌ ${updated.name} is below 75%!";
                            color = Colors.red;
                          } else if (percent <= 80) {
                            message = "⚠️ ${updated.name} is in warning zone!";
                            color = Colors.orange;
                          } else {
                            message = "✅ ${updated.name} is safe!";
                            color = Colors.green;
                          }

                          // ✅ STEP 3: NOW use them
                          await FirebaseFirestore.instance
                              .collection('alerts')
                              .add({
                                'title': 'Attendance Alert',
                                'message': message,
                                'percent': percent,
                                'timestamp': FieldValue.serverTimestamp(),
                              });

                          // ✅ POPUP
                          showDialog(
                            context: context,
                            builder: (_) => AlertDialog(
                              title: Row(
                                children: [
                                  Icon(Icons.warning, color: color),
                                  const SizedBox(width: 10),
                                  const Text("Attendance Alert"),
                                ],
                              ),
                              content: Text(message),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text("OK"),
                                ),
                              ],
                            ),
                          );
                          // final percent = updated.percentage;

                          if (percent <= 75) {
                            _showError(
                              "❌ ${updated.name} is at ${percent.toStringAsFixed(1)}% - Low attendance!",
                            );
                          } else if (percent <= 80) {
                            _showInfo(
                              "⚠️ ${updated.name} is at ${percent.toStringAsFixed(1)}% - Be careful!",
                            );
                          } else {
                            _showSuccess(
                              "✅ ${updated.name} is safe at ${percent.toStringAsFixed(1)}%",
                            );
                          }
                          HapticFeedback.lightImpact();
                          _showSuccess('${record.name} updated ✅');
                        },
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size.fromHeight(54),
                          backgroundColor: const Color(0xFF1A1A2E),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text(
                          'Save Attendance',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sheetLabel(String text) => Text(
    text,
    style: const TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: const Color(0xFFA3D2CA),
      letterSpacing: 1,
    ),
  );

  Widget _numField({
    required TextEditingController ctrl,
    required String label,
    required IconData icon,
    required String hint,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: ctrl,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: const Color(0xFF8EB7A2), size: 20),
        filled: true,
        fillColor: const Color(0xFFFAFAF4),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF8EB7A2), width: 1.4),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFEF4444)),
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAF4),
      bottomNavigationBar: AppBottomNav(
        currentIndex: _navIndex,
        onTap: _onNavTap,
      ),
      body: SafeArea(
        child: _isLoading
            ? _buildLoading()
            : Column(
                children: [
                  _buildTopBar(),
                  Expanded(
                    child: _subjects.isEmpty
                        ? _buildEmptyState()
                        : _buildList(),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: Color(0xFF8EB7A2)),
          SizedBox(height: 14),
          Text(
            'Fixing attendance…',
            style: TextStyle(
              color: Color(0xFF2E2E2E),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ── Top Bar ──────────────────────────────────────────────────

  Widget _buildTopBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFF4F6FB),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: Color(0xFF1A1A2E),
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Attendance',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF2E2E2E),
                    letterSpacing: -0.4,
                  ),
                ),
                Text(
                  'Tap subject to log • Synced with timetable',
                  style: TextStyle(fontSize: 11, color: Color(0xFF8EB7A2)),
                ),
              ],
            ),
          ),
          // ↻ Force Sync
          GestureDetector(
            onTap: _isSyncing ? null : _forceSync,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF8EB7A2).withAlpha(25),
                borderRadius: BorderRadius.circular(10),
              ),
              child: _isSyncing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF8EB7A2),
                      ),
                    )
                  : const Icon(
                      Icons.sync_rounded,
                      color: Color(0xFF8EB7A2),
                      size: 18,
                    ),
            ),
          ),
          // 🗑️ Clear All
          GestureDetector(
            onTap: _confirmClearAll,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withAlpha(18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.delete_sweep_rounded,
                color: Color(0xFFEF4444),
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Hero card ────────────────────────────────────────────────

  Widget _buildHeroCard() {
    final pct = _overallPercent;
    final isGood = pct >= 75;
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, child) => Opacity(
        opacity: _anim.value,
        child: Transform.translate(
          offset: Offset(0, 20 * (1 - _anim.value)),
          child: child,
        ),
      ),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: const Color(0xFF2E2E2E),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2E2E2E).withAlpha(60),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Overall Attendance',
                    style: TextStyle(
                      color: Colors.white60,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _totalClasses == 0 ? '–' : '${pct.toStringAsFixed(1)}%',
                    style: const TextStyle(
                      fontSize: 46,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -2,
                    ),
                  ),
                  Text(
                    _totalClasses == 0
                        ? 'Tap a subject to enter classes'
                        : '$_totalAttended / $_totalClasses classes',
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  if (_totalClasses > 0) ...[
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: (pct / 100).clamp(0.0, 1.0),
                        minHeight: 7,
                        backgroundColor: Colors.white.withAlpha(38),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isGood
                              ? const Color(0xFF34D399)
                              : const Color(0xFFFCA5A5),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 16),
            Column(
              children: [
                Text(
                  _totalClasses == 0
                      ? '📚'
                      : isGood
                      ? '🎯'
                      : '⚠️',
                  style: const TextStyle(fontSize: 40),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(25),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    '${_subjects.length} subjects',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList() {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(child: _buildHeroCard()),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (ctx, i) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildSubjectCard(_subjects[i], i),
              ),
              childCount: _subjects.length,
            ),
          ),
        ),
      ],
    );
  }

  // ── Empty State ──────────────────────────────────────────────

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 90,
              height: 90,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFEDE9FE), Color(0xFFDBEAFE)],
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.school_rounded,
                size: 42,
                color: Color(0xFF4F46E5),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'No subjects',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Color(0xFF111827),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Scan your timetable first, then tap ↻ to import subjects here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.6,
                color: Color(0xFF6B7280),
              ),
            ),
            const SizedBox(height: 28),
            ElevatedButton.icon(
              onPressed: _isSyncing ? null : _forceSync,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4F46E5),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(Icons.sync_rounded),
              label: const Text('Import from Timetable'),
            ),
          ],
        ),
      ),
    );
  }

  // ── Card gradients ────────────────────────────────────────────

  static const _gradients = [
    [Color(0xFF8EB7A2), Color(0xFFA3D2CA)],
    [Color(0xFF2E2E2E), Color(0xFF4A4A5A)],
    [Color(0xFFA3D2CA), Color(0xFF8EB7A2)],
    [Color(0xFFF6D186), Color(0xFFE8C06A)],
    [Color(0xFF8EB7A2), Color(0xFF6B9E88)],
    [Color(0xFF2E2E2E), Color(0xFF5A5A6A)],
    [Color(0xFFA3D2CA), Color(0xFF7BB8B0)],
    [Color(0xFFF6D186), Color(0xFFD4A843)],
  ];

  // ── Subject Card ─────────────────────────────────────────────

  Widget _buildSubjectCard(AttendanceRecord r, int idx) {
    String statusText;
    Color statusColor;

    if (r.percentage <= 75) {
      statusText = "❌ Critical";
      statusColor = Colors.red;
    } else if (r.percentage <= 80) {
      statusText = "⚠️ Warning";
      statusColor = Colors.orange;
    } else {
      statusText = "✅ Safe";
      statusColor = Colors.green;
    }
    final gradient = _gradients[idx % _gradients.length];
    final pct = r.percentage;
    final safeColor = r.isSafe
        ? const Color(0xFF10B981)
        : const Color(0xFFEF4444);
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final todayMark = r.dailyLog[today];

    return GestureDetector(
      onTap: () => _openDetailSheet(r),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: gradient[0].withAlpha(22),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          children: [
            // Gradient header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: gradient),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(22),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      r.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (todayMark != null) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withAlpha(38),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        todayMark ? 'Today ✅' : 'Today ❌',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withAlpha(40),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      r.total == 0 ? 'No data' : '${pct.toStringAsFixed(1)}%',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Progress bar
            ClipRRect(
              child: LinearProgressIndicator(
                value: r.total == 0 ? 0 : (pct / 100).clamp(0.0, 1.0),
                minHeight: 5,
                backgroundColor: const Color(0xFFF3F4F6),
                valueColor: AlwaysStoppedAnimation<Color>(safeColor),
              ),
            ),

            // Stats
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Row(
                    children: [
                      _chip(
                        '✅',
                        'Attended',
                        '${r.attended}',
                        const Color(0xFF8EB7A2),
                      ),
                      const SizedBox(width: 8),
                      _chip(
                        '❌',
                        'Missed',
                        '${(r.total - r.attended).clamp(0, 9999)}',
                        const Color(0xFFEF4444),
                      ),
                      const SizedBox(width: 8),
                      _chip(
                        '📋',
                        'Total',
                        '${r.total}',
                        const Color(0xFF2E2E2E),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color:
                              (r.total == 0
                                      ? const Color(0xFF4F46E5)
                                      : safeColor)
                                  .withAlpha(25),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        // child: Text(
                        //   r.total == 0
                        //       ? 'Tap to set'
                        //       : r.isSafe
                        //       ? '✅ Safe'
                        //       : '⚠️ At Risk',
                        //   style: TextStyle(
                        //     fontSize: 11,
                        //     fontWeight: FontWeight.w700,
                        //     color: r.total == 0
                        //         ? const Color(0xFF8EB7A2)
                        //         : safeColor,
                        //   ),
                        // )
                        // ),
                        child: Text(
                          r.total == 0 ? 'Tap to set' : statusText,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (r.total > 0) ...[
                    const SizedBox(height: 10),
                    _adviceBanner(r),
                  ] else ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFA3D2CA).withAlpha(60),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        '📝  Tap to enter your lecture count',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF2E2E2E),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String emoji, String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withAlpha(18),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              color: color.withAlpha(180),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _adviceBanner(AttendanceRecord r) {
    late String msg;
    late Color bg;
    late IconData icon;

    if (r.isSafe && r.canSkip > 0) {
      msg =
          'Can skip ${r.canSkip} more ${r.canSkip == 1 ? 'class' : 'classes'} and stay safe.';
      bg = const Color(0xFFA3D2CA).withAlpha(60);
      icon = Icons.thumb_up_alt_outlined;
    } else if (!r.isSafe && r.needToAttend > 0) {
      msg =
          'Need ${r.needToAttend} more consecutive ${r.needToAttend == 1 ? 'class' : 'classes'} to reach 75%.';
      bg = const Color(0xFFF6D186).withAlpha(80);
      icon = Icons.warning_amber_rounded;
    } else {
      msg = 'Attend every class to maintain safe attendance.';
      bg = const Color(0xFFF6D186).withAlpha(50);
      icon = Icons.info_outline_rounded;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: const Color(0xFF374151)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              msg,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF374151),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
