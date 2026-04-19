// ============================================================
// profile_pg.dart
// User profile with real-time stats and theme modifications.
// ============================================================

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../widgets/app_bottom_nav.dart';
import '../utils/app_routes.dart';

import '../services/attendance_service.dart';
import '../services/task_service.dart';
import '../services/focus_service.dart';
import '../models/task_item.dart';

import 'privacy_pg.dart';
import 'help_pg.dart';
import 'about_pg.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  int _navIndex = 4;

  // Real-time Streams
  StreamSubscription? _attendanceSub;
  StreamSubscription? _taskSub;
  StreamSubscription? _focusSub;

  double _overallAttendance = 0;
  int _tasksDone = 0;
  int _tasksTotal = 0;
  int _focusMinutes = 0;

  final _taskService = TaskService();
  final _focusService = FocusService();

  @override
  void initState() {
    super.initState();
    _subscribeStats();
  }

  void _subscribeStats() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // Attendance
    _attendanceSub = AttendanceService.watchAll().listen((records) {
      if (!mounted) return;
      final total = records.fold(0, (s, r) => s + r.total);
      final attended = records.fold(0, (s, r) => s + r.attended);
      setState(() {
        _overallAttendance = total == 0 ? 0 : (attended / total) * 100;
      });
    });

    // Tasks (My Tasks only)
    _taskSub = _taskService.watchTasks(user.uid).listen((tasks) {
      if (!mounted) return;
      setState(() {
        _tasksTotal = tasks.length;
        _tasksDone = tasks.where((t) => t.status == TaskStatus.done).length;
      });
    });

    // Focus
    _focusSub = _focusService.watchSessions().listen((sessions) {
      if (!mounted) return;
      final stats = FocusStats.fromSessions(sessions);
      setState(() {
        _focusMinutes = stats.totalFocusMinutes;
      });
    });
  }

  @override
  void dispose() {
    _attendanceSub?.cancel();
    _taskSub?.cancel();
    _focusSub?.cancel();
    super.dispose();
  }

  void _onNavTap(int index) {
    if (index == _navIndex) return;
    final routes = [
      AppRoutes.dashboard,
      AppRoutes.timetable,
      AppRoutes.attendance,
      AppRoutes.tasks,
      AppRoutes.expenses,
    ];
    if (index == 4) {
      setState(() => _navIndex = 4);
    } else {
      Navigator.pushNamed(context, routes[index])
          .then((_) => setState(() => _navIndex = 4));
    }
  }

  Future<void> _logout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Sign Out',
            style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF2E2E2E))),
        content: const Text('Are you sure you want to sign out?',
            style: TextStyle(fontWeight: FontWeight.w500, color: Color(0xFF2E2E2E))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel',
                style: TextStyle(color: Colors.grey.shade500, fontWeight: FontWeight.w700)),
          ),
          GestureDetector(
            onTap: () => Navigator.pop(context, true),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF6D186),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text('Sign Out',
                  style: TextStyle(color: Color(0xFF2E2E2E), fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );

    if (shouldLogout == true && mounted) {
      await GoogleSignIn().signOut();
      await FirebaseAuth.instance.signOut();
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (route) => false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final displayName = user?.displayName ?? user?.email?.split('@').first ?? 'User';
    final email = user?.email ?? '';
    final initials = displayName
        .split(' ')
        .take(2)
        .map((w) => w.isNotEmpty ? w[0].toUpperCase() : '')
        .join();

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAF4),
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Column(
                  children: [
                    _buildProfileCard(displayName, initials, email),
                    const SizedBox(height: 24),
                    _buildStatsRow(),
                    const SizedBox(height: 24),
                    _buildMenuSection(),
                    const SizedBox(height: 20),
                    _buildLogoutButton(),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: AppBottomNav(currentIndex: _navIndex, onTap: _onNavTap),
    );
  }

  Widget _buildAppBar() {
    return Container(
      color: Colors.transparent,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(5),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  )
                ]
              ),
              child: const Icon(Icons.arrow_back_rounded, color: Color(0xFF2E2E2E), size: 20),
            ),
          ),
          const SizedBox(width: 16),
          const Text(
            'Profile',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Color(0xFF2E2E2E),
              letterSpacing: -0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileCard(String name, String initials, String email) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: const Color(0xFF8EB7A2),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF8EB7A2).withOpacity(0.35),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha((0.12 * 255).round()),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            padding: const EdgeInsets.all(4),
            child: CircleAvatar(
              radius: 42,
              backgroundColor: const Color(0xFFFAFAF4),
              child: Text(
                initials,
                style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF8EB7A2),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            name,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Color(0xFFFAFAF4),
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          if (email.isNotEmpty)
            Text(
              email,
              style: TextStyle(
                fontSize: 12,
                color: const Color(0xFFFAFAF4).withOpacity(0.8),
                fontWeight: FontWeight.w600,
              ),
            ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFF6D186),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              '⚡ Lumina Member',
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF2E2E2E),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow() {
    int hrs = (_focusMinutes / 60).floor();
    int mins = _focusMinutes % 60;
    String focusStr = hrs > 0 ? '${hrs}h ${mins}m' : '${mins}m';

    return Row(
      children: [
        _buildStatCard('Attendance', '${_overallAttendance.toStringAsFixed(0)}%', Icons.bar_chart_rounded, const Color(0xFF8EB7A2)),
        const SizedBox(width: 12),
        _buildStatCard('Tasks Done', '$_tasksDone/$_tasksTotal', Icons.task_alt_rounded, const Color(0xFFA3D2CA)),
        const SizedBox(width: 12),
        _buildStatCard('Focus Time', focusStr, Icons.timer_outlined, const Color(0xFFF6D186)),
      ],
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha((0.04 * 255).round()),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color == const Color(0xFFF6D186) ? const Color(0xFF2E2E2E) : color, size: 22),
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: const Color(0xFF2E2E2E),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuSection() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha((0.04 * 255).round()),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Removed Edit Profile per instructions
          _buildMenuItem(Icons.notifications_outlined, 'Notifications', const Color(0xFFA3D2CA), () {}),
          _divider(),
          _buildMenuItem(Icons.security_outlined, 'Privacy & Security', const Color(0xFF8EB7A2), () {
            Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacySecurityPage()));
          }),
          _divider(),
          _buildMenuItem(Icons.help_outline_rounded, 'Help & Support', const Color(0xFFF6D186), () {
            Navigator.push(context, MaterialPageRoute(builder: (_) => const HelpSupportPage()));
          }),
          _divider(),
          _buildMenuItem(Icons.info_outline_rounded, 'About Lumina', const Color(0xFF2E2E2E), () {
            Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutPage()));
          }),
        ],
      ),
    );
  }

  Widget _buildMenuItem(IconData icon, String title, Color bgColor, VoidCallback onTap) {
    Color iconColor = bgColor == const Color(0xFFF6D186) ? const Color(0xFF2E2E2E) : bgColor;

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: bgColor.withOpacity(0.15),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: iconColor, size: 22),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: Color(0xFF2E2E2E),
        ),
      ),
      trailing: Icon(Icons.chevron_right_rounded, color: Colors.grey.shade300, size: 22),
    );
  }

  Widget _divider() {
    return Divider(height: 1, indent: 76, endIndent: 20, color: Colors.grey.shade200);
  }

  Widget _buildLogoutButton() {
    return GestureDetector(
      onTap: _logout,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF2E2E2E).withAlpha(30)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha((0.04 * 255).round()),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.logout_rounded, color: Color(0xFF2E2E2E), size: 22),
            const SizedBox(width: 10),
            const Text(
              'Sign Out',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Color(0xFF2E2E2E),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
