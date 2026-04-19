// ============================================================
// bunk_pg.dart
// Bunk analysis – Lumina design system.
// ============================================================

import 'package:flutter/material.dart';
import '../widgets/app_bottom_nav.dart';
import '../utils/app_routes.dart';

class BunkPage extends StatefulWidget {
  const BunkPage({super.key});

  @override
  State<BunkPage> createState() => _BunkPageState();
}

class _BunkPageState extends State<BunkPage> {
  int _navIndex = 2;

  final List<_BunkSubject> _subjects = [
    _BunkSubject(name: 'Data Structures', code: 'CS201', attended: 24, total: 28, required: 75),
    _BunkSubject(name: 'Operating Systems', code: 'CS205', attended: 18, total: 24, required: 75),
    _BunkSubject(name: 'Machine Learning', code: 'CS301', attended: 15, total: 20, required: 75),
    _BunkSubject(name: 'Computer Networks', code: 'CS302', attended: 20, total: 22, required: 75),
    _BunkSubject(name: 'Database Systems', code: 'CS303', attended: 12, total: 20, required: 75),
  ];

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

  int get _totalSafeBunks {
    int count = 0;
    for (final subject in _subjects) {
      count += _calculateSafeBunks(subject);
    }
    return count;
  }

  int _calculateSafeBunks(_BunkSubject subject) {
    final currentPercent = (subject.attended / subject.total) * 100;
    if (currentPercent < subject.required) return 0;
    final maxBunks =
        (subject.attended - (subject.required / 100 * subject.total)) ~/ (subject.required / 100 - 1);
    return maxBunks > 0 ? maxBunks : 0;
  }

  int get _atRiskCount =>
      _subjects.where((s) => (s.attended / s.total * 100) < s.required).length;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FB),
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 28),
                    const Text(
                      'Subject Breakdown',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1A1A2E),
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _buildSubjectList(),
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
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFFF4F6FB),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.arrow_back_rounded, color: Color(0xFF1A1A2E), size: 20),
            ),
          ),
          const SizedBox(width: 16),
          const Text(
            'Bunk Analysis',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1A1A2E),
              letterSpacing: -0.5,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF4F8EF7).withAlpha((0.12 * 255).round()),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.analytics_outlined, size: 14, color: Color(0xFF4F8EF7)),
                const SizedBox(width: 4),
                Text(
                  '${_subjects.length} Subjects',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4F8EF7),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final isSafe = _totalSafeBunks > 0;
    final List<Color> gradientColors = isSafe
        ? [const Color(0xFF1ABC9C), const Color(0xFF16A085)]
        : [const Color(0xFFE74C3C), const Color(0xFFC0392B)];
    final Color shadowColor = isSafe ? const Color(0xFF1ABC9C) : const Color(0xFFE74C3C);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: shadowColor.withAlpha((0.35 * 255).round()),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha((0.2 * 255).round()),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    isSafe ? '🎉' : '⚠️',
                    style: const TextStyle(fontSize: 34),
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isSafe
                          ? 'You can safely bunk'
                          : 'No safe bunks',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.white70,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isSafe ? '$_totalSafeBunks classes' : 'Attend more classes',
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isSafe ? 'Keep attendance above 75%' : 'Build buffer to stay safe',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white60,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha((0.15 * 255).round()),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildHeaderStat('Safe Bunks', '$_totalSafeBunks'),
                Container(width: 1, height: 40, color: Colors.white24),
                _buildHeaderStat('At Risk', '$_atRiskCount'),
                Container(width: 1, height: 40, color: Colors.white24),
                _buildHeaderStat('Total Subj.', '${_subjects.length}'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderStat(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: Colors.white70,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildSubjectList() {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _subjects.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final subject = _subjects[index];
        final safeBunks = _calculateSafeBunks(subject);
        final percent = (subject.attended / subject.total * 100).round();
        final isSafe = safeBunks > 0;
        final safeColor = isSafe ? const Color(0xFF1ABC9C) : const Color(0xFFE74C3C);

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: isSafe
                ? null
                : Border.all(color: const Color(0xFFE74C3C).withAlpha((0.25 * 255).round()), width: 1.5),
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
              Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: safeColor.withAlpha((0.12 * 255).round()),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      isSafe ? Icons.check_circle_outline : Icons.warning_amber_rounded,
                      color: safeColor,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subject.name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1A1A2E),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subject.code,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade500,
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
                        '$percent%',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: safeColor,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: safeColor.withAlpha((0.12 * 255).round()),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          isSafe ? 'Safe' : 'At Risk',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: safeColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Attendance progress bar
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: percent / 100,
                  minHeight: 6,
                  backgroundColor: safeColor.withAlpha((0.12 * 255).round()),
                  valueColor: AlwaysStoppedAnimation<Color>(safeColor),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF4F6FB),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          _buildMiniStat('Attended', '${subject.attended}', const Color(0xFF1ABC9C)),
                          const SizedBox(width: 16),
                          _buildMiniStat('Missed', '${subject.total - subject.attended}', const Color(0xFFE74C3C)),
                          const SizedBox(width: 16),
                          _buildMiniStat('Required', '${subject.required}%', const Color(0xFF4F8EF7)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: safeColor.withAlpha((0.12 * 255).round()),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        isSafe
                            ? '$safeBunks bunks left'
                            : 'Need ${(75 * subject.total / 100 - subject.attended).ceil()} more',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: safeColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMiniStat(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 10, color: Colors.grey.shade500, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}

class _BunkSubject {
  final String name;
  final String code;
  final int attended;
  final int total;
  final int required;

  _BunkSubject({
    required this.name,
    required this.code,
    required this.attended,
    required this.total,
    required this.required,
  });
}
