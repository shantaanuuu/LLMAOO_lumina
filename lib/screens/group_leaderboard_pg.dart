// ============================================================
// group_leaderboard_pg.dart
// Cross-group leaderboard — ranks members by completed tasks.
// ============================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/chat_models.dart';

// ── Color tokens ───────────────────────────────────────────────
const _cream = Color(0xFFFAFAF4);
const _sage  = Color(0xFF8EB7A2);
const _mint  = Color(0xFFA3D2CA);
const _dark  = Color(0xFF2E2E2E);
const _sun   = Color(0xFFF6D186);

// ─────────────────────────────────────────────────────────────
// Data model for a ranked member entry
// ─────────────────────────────────────────────────────────────
class _RankedMember {
  final String uid;
  final String name;
  final int colorIndex;
  int done   = 0;
  int total  = 0;
  int doing  = 0;
  // which groups contributed
  final Set<String> groupNames = {};

  _RankedMember({
    required this.uid,
    required this.name,
    required this.colorIndex,
  });

  double get completionRate => total == 0 ? 0 : done / total;
}

// ─────────────────────────────────────────────────────────────
// GroupLeaderboardPage
// ─────────────────────────────────────────────────────────────
class GroupLeaderboardPage extends StatefulWidget {
  const GroupLeaderboardPage({super.key});

  @override
  State<GroupLeaderboardPage> createState() => _GroupLeaderboardPageState();
}

class _GroupLeaderboardPageState extends State<GroupLeaderboardPage> {
  final _me = FirebaseAuth.instance.currentUser;
  late Future<List<_RankedMember>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  // Aggregate done tasks across all groups this user belongs to
  Future<List<_RankedMember>> _load() async {
    if (_me == null) return [];

    // Fetch all groups where current user is a member
    final groupSnap = await FirebaseFirestore.instance
        .collection('groups')
        .where('memberUids', arrayContains: _me.uid)
        .get();

    final Map<String, _RankedMember> stats = {};

    for (final groupDoc in groupSnap.docs) {
      final group = CustomGroup.fromDoc(groupDoc);

      // Register all members of this group
      for (final m in group.members) {
        if (!stats.containsKey(m.uid)) {
          stats[m.uid] = _RankedMember(
            uid: m.uid,
            name: m.name,
            colorIndex: m.colorIndex,
          );
        }
      }

      // Fetch tasks for this group (no compound query — no index needed)
      final taskSnap = await FirebaseFirestore.instance
          .collection('groups')
          .doc(group.id)
          .collection('group_tasks')
          .get();

      for (final taskDoc in taskSnap.docs) {
        final data   = taskDoc.data();
        final uid    = data['assignedToUid'] as String? ?? '';
        final status = data['status'] as String? ?? 'todo';

        if (uid.isEmpty || !stats.containsKey(uid)) continue;

        final entry = stats[uid]!;
        entry.total++;
        entry.groupNames.add(group.name);
        if (status == 'done') entry.done++;
        if (status == 'doing') entry.doing++;
      }
    }

    // Sort by done tasks desc, then by total for tie-breaking
    final ranked = stats.values
        .where((m) => m.total > 0) // only include members with tasks
        .toList()
      ..sort((a, b) {
        final cmp = b.done.compareTo(a.done);
        if (cmp != 0) return cmp;
        return b.total.compareTo(a.total);
      });

    return ranked;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
        backgroundColor: _cream,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: _dark),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Group Leaderboard',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: _dark,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: _sage),
            tooltip: 'Refresh',
            onPressed: () => setState(() {
              _future = _load();
            }),
          ),
        ],
      ),
      body: FutureBuilder<List<_RankedMember>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: _sage, strokeWidth: 2),
                  SizedBox(height: 16),
                  Text('Counting completed tasks…',
                      style: TextStyle(
                          color: _dark, fontSize: 13, fontWeight: FontWeight.w500)),
                ],
              ),
            );
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Error: ${snap.error}',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _dark.withAlpha(150))),
              ),
            );
          }

          final members = snap.data ?? [];

          if (members.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: _sage.withAlpha(18),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Icon(Icons.emoji_events_rounded,
                        size: 40, color: _sage),
                  ),
                  const SizedBox(height: 16),
                  const Text('No tasks completed yet!',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: _dark)),
                  const SizedBox(height: 8),
                  Text('Complete tasks in your groups\nto appear here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 13,
                          color: _dark.withAlpha(130),
                          height: 1.6)),
                ],
              ),
            );
          }

          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // Hero header
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF3D5A50), _sage, _mint],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: _sage.withAlpha(60),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      const Text('🏆', style: TextStyle(fontSize: 36)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Top Performer',
                                style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            Text(
                              members.first.name,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.4),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${members.first.done} tasks completed across ${members.first.groupNames.length} group${members.first.groupNames.length == 1 ? '' : 's'}',
                              style: TextStyle(
                                  color: Colors.white.withAlpha(200),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Podium (top 3)
              if (members.length >= 2)
                SliverToBoxAdapter(
                  child: _PodiumRow(members: members),
                ),

              // Full ranked list
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (_, i) => _RankCard(member: members[i], rank: i + 1),
                    childCount: members.length,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Podium row (top 1-3)
// ─────────────────────────────────────────────────────────────
class _PodiumRow extends StatelessWidget {
  const _PodiumRow({required this.members});
  final List<_RankedMember> members;

  @override
  Widget build(BuildContext context) {
    final top = members.take(3).toList();
    // Reorder: 2nd, 1st, 3rd for visual podium layout
    final ordered = [
      if (top.length > 1) top[1],
      top[0],
      if (top.length > 2) top[2],
    ];
    final heights = top.length > 1 ? [80.0, 110.0, 60.0] : [110.0];
    final ranks   = top.length > 1 ? [2, 1, 3] : [1];
    final medals  = ['🥈', '🥇', '🥉'];
    final colors  = [_mint, _sun, const Color(0xFFCD7F32)];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(ordered.length, (i) {
          final m = ordered[i];
          final color = _avatarColor(m.colorIndex);
          return Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(medals[i], style: const TextStyle(fontSize: 24)),
                const SizedBox(height: 6),
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: color.withAlpha(30),
                    shape: BoxShape.circle,
                    border: Border.all(color: colors[i], width: 2),
                  ),
                  child: Center(
                    child: Text(
                      m.name.isNotEmpty ? m.name[0].toUpperCase() : '?',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: color),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  m.name.split(' ').first,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _dark),
                ),
                Text(
                  '${m.done} done',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: _dark.withAlpha(130)),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  height: heights[i],
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: colors[i].withAlpha(i == 1 ? 60 : 35),
                    borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(10)),
                    border: Border(
                      top: BorderSide(color: colors[i].withAlpha(80)),
                      left: BorderSide(color: colors[i].withAlpha(80)),
                      right: BorderSide(color: colors[i].withAlpha(80)),
                    ),
                  ),
                  child: Center(
                    child: Text(
                      '#${ranks[i]}',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: colors[i]),
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Ranked list card
// ─────────────────────────────────────────────────────────────
class _RankCard extends StatelessWidget {
  const _RankCard({required this.member, required this.rank});
  final _RankedMember member;
  final int rank;

  @override
  Widget build(BuildContext context) {
    final color = _avatarColor(member.colorIndex);
    final pct   = member.completionRate;
    final isTop = rank <= 3;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: isTop
            ? Border.all(color: _sage.withAlpha(60), width: 1.5)
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(6),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          // Rank badge
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isTop ? _sage.withAlpha(20) : _mint.withAlpha(15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                rank <= 3
                    ? ['🥇', '🥈', '🥉'][rank - 1]
                    : '#$rank',
                style: TextStyle(
                  fontSize: rank <= 3 ? 18 : 12,
                  fontWeight: FontWeight.w800,
                  color: _dark,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Avatar
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withAlpha(30),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
                style: TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w800, color: color),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        member.name,
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _dark),
                      ),
                    ),
                    // Done count badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: _sage.withAlpha(20),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${member.done} done',
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _sage),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      '${member.total} total',
                      style: TextStyle(
                          fontSize: 11,
                          color: _dark.withAlpha(120),
                          fontWeight: FontWeight.w600),
                    ),
                    if (member.doing > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: _sun.withAlpha(30),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '${member.doing} in progress',
                          style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: _sun),
                        ),
                      ),
                    ],
                    const Spacer(),
                    Text(
                      '${(pct * 100).round()}%',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _dark.withAlpha(140)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: pct,
                    minHeight: 5,
                    backgroundColor: color.withAlpha(18),
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
                if (member.groupNames.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    member.groupNames.take(2).join(', ') +
                        (member.groupNames.length > 2
                            ? ' +${member.groupNames.length - 2}'
                            : ''),
                    style: TextStyle(
                        fontSize: 10,
                        color: _dark.withAlpha(100),
                        fontWeight: FontWeight.w500),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Avatar color helper
// ─────────────────────────────────────────────────────────────
Color _avatarColor(int index) {
  const colors = [
    Color(0xFF4F8EF7),
    Color(0xFF9B59B6),
    Color(0xFF1ABC9C),
    Color(0xFFF7824F),
    Color(0xFFE74C3C),
    Color(0xFFF1C40F),
  ];
  return colors[index % colors.length];
}
