// ============================================================
// group_tasks_pg.dart
// Group Task Board — Simplified: Task Board + Progress tabs.
// Leader gets FAB to assign. No composite Firestore index needed.
// ============================================================

import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../models/chat_models.dart';
import '../config/gemini_api_key.dart';

// ── Color tokens ───────────────────────────────────────────────
const _cream = Color(0xFFFAFAF4);
const _sage  = Color(0xFF8EB7A2);
const _mint  = Color(0xFFA3D2CA);
const _dark  = Color(0xFF2E2E2E);
const _sun   = Color(0xFFF6D186);
const _white = Colors.white;

const _red   = Color(0xFFEF4444);

// ── Firestore path ─────────────────────────────────────────────
CollectionReference<Map<String, dynamic>> _taskCol(String groupId) =>
    FirebaseFirestore.instance
        .collection('groups')
        .doc(groupId)
        .collection('group_tasks');

// ─────────────────────────────────────────────────────────────
// GroupTasksPage
// ─────────────────────────────────────────────────────────────
class GroupTasksPage extends StatefulWidget {
  const GroupTasksPage({super.key, required this.group});
  final CustomGroup group;

  @override
  State<GroupTasksPage> createState() => _GroupTasksPageState();
}

class _GroupTasksPageState extends State<GroupTasksPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;
  final _me = FirebaseAuth.instance.currentUser;

  bool get _isLeader => _me?.uid == widget.group.leaderId;

  @override
  void initState() {
    super.initState();
    // Always 2 tabs: Task Board + Progress
    _tab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      appBar: _buildAppBar(),
      body: TabBarView(
        controller: _tab,
        children: [
          _TaskBoardTab(group: widget.group, isLeader: _isLeader, me: _me),
          _ProgressTab(group: widget.group, isLeader: _isLeader, me: _me),
        ],
      ),
      // Leader-only FAB to open assign sheet
      floatingActionButton: _isLeader
          ? FloatingActionButton.extended(
              onPressed: _showAssignSheet,
              backgroundColor: _sage,
              foregroundColor: _white,
              elevation: 4,
              icon: const Icon(Icons.add_task_rounded),
              label: const Text('Assign Task',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
            )
          : null,
    );
  }

  AppBar _buildAppBar() {
    return AppBar(
      backgroundColor: _cream,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_rounded, color: _dark),
        onPressed: () => Navigator.pop(context),
      ),
      title: Row(
        children: [
          Text(widget.group.emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.group.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800, color: _dark),
                ),
                Text(
                  _isLeader ? 'Leader · Task Dashboard' : 'Member · My Tasks',
                  style: TextStyle(
                      fontSize: 10,
                      color: _isLeader ? _sage : _mint,
                      fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
      bottom: TabBar(
        controller: _tab,
        labelColor: _sage,
        unselectedLabelColor: _dark.withAlpha(100),
        indicatorColor: _sage,
        indicatorWeight: 2.5,
        labelStyle:
            const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        tabs: const [Tab(text: 'Task Board'), Tab(text: 'Progress')],
      ),
    );
  }

  void _showAssignSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AssignTaskSheet(group: widget.group, me: _me),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Tab 0 — Task Board
// ─────────────────────────────────────────────────────────────
class _TaskBoardTab extends StatelessWidget {
  const _TaskBoardTab(
      {required this.group, required this.isLeader, required this.me});

  final CustomGroup group;
  final bool isLeader;
  final User? me;

  @override
  Widget build(BuildContext context) {
    // No compound query — fetch all, filter client-side to avoid index requirement
    return StreamBuilder<QuerySnapshot>(
      stream: _taskCol(group.id).snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: _sage, strokeWidth: 2));
        }
        if (snap.hasError) {
          return Center(
              child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Error: ${snap.error}',
                textAlign: TextAlign.center,
                style: TextStyle(color: _dark.withAlpha(150), fontSize: 13)),
          ));
        }

        var tasks = (snap.data?.docs ?? [])
            .map((d) => _GroupTaskFull.fromDoc(d))
            .toList();

        // Members only see their own tasks
        if (!isLeader) {
          tasks = tasks
              .where((t) => t.assignedToUid == me?.uid)
              .toList();
        }

        // Sort client-side (no Firestore index needed)
        tasks.sort((a, b) =>
            (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));

        final todo  = tasks.where((t) => t.status == 'todo').toList();
        final doing = tasks.where((t) => t.status == 'doing').toList();
        final done  = tasks.where((t) => t.status == 'done').toList();

        if (tasks.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                      color: _sage.withAlpha(20),
                      borderRadius: BorderRadius.circular(24)),
                  child: const Icon(Icons.assignment_rounded,
                      size: 36, color: _sage),
                ),
                const SizedBox(height: 16),
                Text(
                  isLeader
                      ? 'No tasks yet\nUse the Assign Task button to get started.'
                      : 'No tasks assigned to you yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 14,
                      color: _dark.withAlpha(130),
                      height: 1.6),
                ),
              ],
            ),
          );
        }

        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: _BoardStatsBar(
                    total: tasks.length,
                    doing: doing.length,
                    done: done.length),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _KanbanColumn(
                      title: 'To Do',
                      color: _red,
                      tasks: todo,
                      group: group,
                      me: me,
                      isLeader: isLeader),
                  const SizedBox(height: 14),
                  _KanbanColumn(
                      title: 'Doing',
                      color: _sun,
                      tasks: doing,
                      group: group,
                      me: me,
                      isLeader: isLeader),
                  const SizedBox(height: 14),
                  _KanbanColumn(
                      title: 'Done',
                      color: _sage,
                      tasks: done,
                      group: group,
                      me: me,
                      isLeader: isLeader),
                  const SizedBox(height: 100),
                ]),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Board Stats Bar
// ─────────────────────────────────────────────────────────────
class _BoardStatsBar extends StatelessWidget {
  const _BoardStatsBar(
      {required this.total, required this.doing, required this.done});
  final int total, doing, done;

  @override
  Widget build(BuildContext context) {
    final pct = total == 0 ? 0.0 : done / total;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF3D5A50), _sage, _mint],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: _sage.withAlpha(55),
              blurRadius: 16,
              offset: const Offset(0, 5))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.groups_rounded, color: _white, size: 16),
              const SizedBox(width: 6),
              const Text('Task Board',
                  style: TextStyle(
                      color: _white,
                      fontWeight: FontWeight.w800,
                      fontSize: 14)),
              const Spacer(),
              _chip('$total tasks', _white.withAlpha(200)),
            ],
          ),
          const SizedBox(height: 12),
          Row(children: [
            _chip('$doing doing', _sun),
            const SizedBox(width: 6),
            _chip('$done done', _white),
          ]),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 7,
              backgroundColor: _white.withAlpha(35),
              valueColor: const AlwaysStoppedAnimation<Color>(_white),
            ),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: Text('${(pct * 100).round()}% complete',
                style: TextStyle(
                    color: _white.withAlpha(210),
                    fontSize: 11,
                    fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
            color: _white.withAlpha(25),
            borderRadius: BorderRadius.circular(99)),
        child: Text(label,
            style: TextStyle(
                color: color, fontSize: 11, fontWeight: FontWeight.w700)),
      );
}

// ─────────────────────────────────────────────────────────────
// Kanban Column
// ─────────────────────────────────────────────────────────────
class _KanbanColumn extends StatelessWidget {
  const _KanbanColumn({
    required this.title,
    required this.color,
    required this.tasks,
    required this.group,
    required this.me,
    required this.isLeader,
  });
  final String title;
  final Color color;
  final List<_GroupTaskFull> tasks;
  final CustomGroup group;
  final User? me;
  final bool isLeader;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color.withAlpha(12),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withAlpha(40)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(
              children: [
                Container(
                    width: 10,
                    height: 10,
                    decoration:
                        BoxDecoration(color: color, shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Text(title,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: color)),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                      color: color.withAlpha(20),
                      borderRadius: BorderRadius.circular(99)),
                  child: Text('${tasks.length}',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: color)),
                ),
              ],
            ),
          ),
          if (tasks.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Text('Nothing here',
                  style: TextStyle(
                      fontSize: 12,
                      color: _dark.withAlpha(90),
                      fontWeight: FontWeight.w500)),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              itemCount: tasks.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) => _TaskCard(
                  task: tasks[i],
                  accentColor: color,
                  group: group,
                  me: me,
                  isLeader: isLeader),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Task Card
// ─────────────────────────────────────────────────────────────
class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.accentColor,
    required this.group,
    required this.me,
    required this.isLeader,
  });
  final _GroupTaskFull task;
  final Color accentColor;
  final CustomGroup group;
  final User? me;
  final bool isLeader;

  bool get _canEdit => isLeader || me?.uid == task.assignedToUid;

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final totalSubs = task.subtasks.length;
    final doneSubs  = task.subtasks.where((s) => s['isCompleted'] == true).length;
    final pct       = totalSubs == 0 ? 0.0 : doneSubs / totalSubs;

    return GestureDetector(
      onTap: () => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _TaskDetailSheet(
            task: task, canEdit: _canEdit, group: group),
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: accentColor.withAlpha(15),
                blurRadius: 10,
                offset: const Offset(0, 3))
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Text(task.title,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _dark,
                        decoration: task.status == 'done'
                            ? TextDecoration.lineThrough
                            : TextDecoration.none)),
              ),
              if (_canEdit) ...[
                const SizedBox(width: 6),
                _StatusBadge(
                    status: task.status,
                    groupId: group.id,
                    taskId: task.id),
              ],
            ]),
            if (task.assignedToName.isNotEmpty) ...[
              const SizedBox(height: 5),
              Row(children: [
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                      color: accentColor.withAlpha(35),
                      shape: BoxShape.circle),
                  child: Center(
                    child: Text(task.assignedToName[0].toUpperCase(),
                        style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: accentColor)),
                  ),
                ),
                const SizedBox(width: 5),
                Text(task.assignedToName,
                    style: TextStyle(
                        fontSize: 11,
                        color: _dark.withAlpha(130),
                        fontWeight: FontWeight.w600)),
                if (task.priority.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  _PriorityChip(priority: task.priority),
                ],
              ]),
            ],
            if (totalSubs > 0) ...[
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: pct,
                      minHeight: 4,
                      backgroundColor: accentColor.withAlpha(20),
                      valueColor:
                          AlwaysStoppedAnimation<Color>(accentColor),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text('$doneSubs/$totalSubs',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: _dark.withAlpha(130))),
              ]),
            ],
            if (task.dueDate != null) ...[
              const SizedBox(height: 6),
              Row(children: [
                Icon(Icons.calendar_today_rounded,
                    size: 11, color: _dark.withAlpha(110)),
                const SizedBox(width: 3),
                Text(
                  '${task.dueDate!.day} ${_months[task.dueDate!.month - 1]}',
                  style: TextStyle(
                      fontSize: 10,
                      color: _dark.withAlpha(110),
                      fontWeight: FontWeight.w600),
                ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge(
      {required this.status, required this.groupId, required this.taskId});
  final String status, groupId, taskId;

  Color get _color => status == 'done'
      ? _sage
      : status == 'doing'
          ? _sun
          : _red;

  String get _label => status == 'done'
      ? 'Done ✓'
      : status == 'doing'
          ? 'Doing'
          : 'To Do';

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        final next = status == 'todo'
            ? 'doing'
            : status == 'doing'
                ? 'done'
                : 'todo';
        _taskCol(groupId).doc(taskId).update({
          'status': next,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: _color.withAlpha(18),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: _color.withAlpha(55)),
        ),
        child: Text(_label,
            style: TextStyle(
                fontSize: 10, fontWeight: FontWeight.w700, color: _color)),
      ),
    );
  }
}

class _PriorityChip extends StatelessWidget {
  const _PriorityChip({required this.priority});
  final String priority;

  @override
  Widget build(BuildContext context) {
    final c = priority == 'high'
        ? _red
        : priority == 'medium'
            ? _sun
            : _mint;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
          color: c.withAlpha(18), borderRadius: BorderRadius.circular(99)),
      child: Text(priority,
          style:
              TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: c)),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Tab 1 — Progress
// ─────────────────────────────────────────────────────────────
class _ProgressTab extends StatelessWidget {
  const _ProgressTab(
      {required this.group, required this.isLeader, required this.me});

  final CustomGroup group;
  final bool isLeader;
  final User? me;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: _taskCol(group.id).snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(
              child: CircularProgressIndicator(color: _sage, strokeWidth: 2));
        }
        final all = (snap.data?.docs ?? [])
            .map((d) => _GroupTaskFull.fromDoc(d))
            .toList();

        return isLeader
            ? _LeaderProgress(group: group, tasks: all)
            : _MemberProgress(
                tasks: all.where((t) => t.assignedToUid == me?.uid).toList());
      },
    );
  }
}

class _LeaderProgress extends StatelessWidget {
  const _LeaderProgress({required this.group, required this.tasks});
  final CustomGroup group;
  final List<_GroupTaskFull> tasks;

  @override
  Widget build(BuildContext context) {
    // Per-member stats
    final Map<String, _MemberStat> stats = {
      for (final m in group.members)
        m.uid: _MemberStat(name: m.name, colorIndex: m.colorIndex)
    };
    for (final t in tasks) {
      stats[t.assignedToUid]?.add(t.status);
    }

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Team Progress',
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: _dark,
                        letterSpacing: -0.5)),
                const SizedBox(height: 2),
                Text(
                  '${group.members.length} members · ${tasks.length} tasks',
                  style: TextStyle(
                      fontSize: 13, color: _dark.withAlpha(130)),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (_, i) {
                final stat = stats.values.toList()[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _MemberProgressCard(stat: stat),
                );
              },
              childCount: stats.length,
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 30)),
      ],
    );
  }
}

class _MemberProgress extends StatelessWidget {
  const _MemberProgress({required this.tasks});
  final List<_GroupTaskFull> tasks;

  @override
  Widget build(BuildContext context) {
    final done  = tasks.where((t) => t.status == 'done').length;
    final doing = tasks.where((t) => t.status == 'doing').length;
    final todo  = tasks.where((t) => t.status == 'todo').length;
    final pct   = tasks.isEmpty ? 0.0 : done / tasks.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('My Progress',
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: _dark,
                  letterSpacing: -0.5)),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [Color(0xFF3D5A50), _sage],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${(pct * 100).round()}%',
                    style: const TextStyle(
                        fontSize: 42,
                        fontWeight: FontWeight.w900,
                        color: _white,
                        letterSpacing: -1.5)),
                Text('${tasks.length} tasks assigned to you',
                    style: TextStyle(
                        color: _white.withAlpha(190), fontSize: 13)),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: pct,
                    minHeight: 8,
                    backgroundColor: _white.withAlpha(35),
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(_white),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: _statCard('To Do', todo, _red)),
            const SizedBox(width: 10),
            Expanded(child: _statCard('Doing', doing, _sun)),
            const SizedBox(width: 10),
            Expanded(child: _statCard('Done', done, _sage)),
          ]),
        ],
      ),
    );
  }

  Widget _statCard(String label, int n, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
              color: color.withAlpha(18),
              blurRadius: 14,
              offset: const Offset(0, 5))
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(height: 8),
        Text('$n',
            style: const TextStyle(
                fontSize: 24, fontWeight: FontWeight.w900, color: _dark)),
        Text(label,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: _dark.withAlpha(150))),
      ]),
    );
  }
}

class _MemberProgressCard extends StatelessWidget {
  const _MemberProgressCard({required this.stat});
  final _MemberStat stat;

  static const _colors = [
    Color(0xFF4F8EF7), Color(0xFF9B59B6), Color(0xFF1ABC9C),
    Color(0xFFF7824F), Color(0xFFE74C3C), Color(0xFFF1C40F),
  ];

  @override
  Widget build(BuildContext context) {
    final color = _colors[stat.colorIndex % _colors.length];
    final pct   = stat.total == 0 ? 0.0 : stat.done / stat.total;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withAlpha(7),
              blurRadius: 12,
              offset: const Offset(0, 3))
        ],
      ),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration:
              BoxDecoration(color: color.withAlpha(30), shape: BoxShape.circle),
          child: Center(
            child: Text(
              stat.name.isNotEmpty ? stat.name[0].toUpperCase() : '?',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w800, color: color),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(stat.name,
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w700, color: _dark)),
            const SizedBox(height: 3),
            Text('${stat.done}/${stat.total} done',
                style: TextStyle(
                    fontSize: 11,
                    color: _dark.withAlpha(120),
                    fontWeight: FontWeight.w600)),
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
          ]),
        ),
        const SizedBox(width: 10),
        Text('${(pct * 100).round()}%',
            style: TextStyle(
                fontSize: 15, fontWeight: FontWeight.w900, color: color)),
      ]),
    );
  }
}

class _MemberStat {
  _MemberStat({required this.name, required this.colorIndex});
  final String name;
  final int colorIndex;
  int total = 0, done = 0, doing = 0;

  void add(String status) {
    total++;
    if (status == 'done') done++;
    else if (status == 'doing') doing++;
  }
}

// ─────────────────────────────────────────────────────────────
// Assign Task Sheet — entirely self-contained, AI included
// ─────────────────────────────────────────────────────────────
class _AssignTaskSheet extends StatefulWidget {
  const _AssignTaskSheet({required this.group, required this.me});
  final CustomGroup group;
  final User? me;

  @override
  State<_AssignTaskSheet> createState() => _AssignTaskSheetState();
}

class _AssignTaskSheetState extends State<_AssignTaskSheet> {
  // controllers
  final _descCtrl  = TextEditingController();
  final _titleCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  List<TextEditingController> _subCtrl = [
    TextEditingController(),
    TextEditingController(),
  ];

  GroupMember? _selectedMember;
  String    _priority      = 'medium';
  DateTime? _dueDate;
  bool      _isGenerating  = false;
  bool      _isSaving      = false;

  // ── Gemini call (direct, no ai_service, avoids JSON mime issues) ──
  static const _endpoint =
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent';

  Future<void> _generate() async {
    final desc = _descCtrl.text.trim();
    if (desc.isEmpty) {
      _snack('Describe the task first');
      return;
    }
    setState(() => _isGenerating = true);

    final prompt = '''
You are Lumina AI helping a student group leader create a task.
Return ONLY valid JSON, no markdown, no code fences.
Shape: {"title":"","notes":"","priority":"low|medium|high","suggestedDueDate":"YYYY-MM-DD or null","subtasks":["","",""]}
Create 3-5 useful subtasks.
User description: $desc
''';

    try {
      final res = await http.post(
        Uri.parse(_endpoint),
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': geminiApiKey,
        },
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': prompt}
              ]
            }
          ],
          'generationConfig': {'temperature': 0.7},
        }),
      );

      if (res.statusCode >= 400) {
        _snack('AI error ${res.statusCode}');
        return;
      }

      final body       = jsonDecode(res.body) as Map<String, dynamic>;
      final candidates = body['candidates'] as List<dynamic>? ?? [];
      if (candidates.isEmpty) {
        _snack('AI returned no response');
        return;
      }
      final content = (candidates.first as Map)['content'] as Map;
      final parts   = content['parts'] as List<dynamic>? ?? [];
      var   text    = parts
          .whereType<Map>()
          .map((p) => p['text']?.toString() ?? '')
          .join()
          .trim();

      // Strip code fences if present
      text = text
          .replaceAll('```json', '')
          .replaceAll('```', '')
          .trim();

      final json = jsonDecode(text) as Map<String, dynamic>;

      if (!mounted) return;
      setState(() {
        _titleCtrl.text = json['title'] as String? ?? '';
        _notesCtrl.text = json['notes'] as String? ?? '';
        _priority       = json['priority'] as String? ?? 'medium';

        final dateStr = json['suggestedDueDate'] as String?;
        if (dateStr != null && dateStr != 'null' && dateStr.isNotEmpty) {
          try {
            _dueDate = DateTime.parse(dateStr);
          } catch (_) {}
        }

        final rawSubs = json['subtasks'];
        final subs    = rawSubs is List ? rawSubs.map((e) => e.toString()).toList() : <String>[];

        for (final c in _subCtrl) { c.dispose(); }
        _subCtrl = (subs.isEmpty ? ['', ''] : subs)
            .map((s) => TextEditingController(text: s))
            .toList();
      });
      _snack('✨ AI task generated!');
    } catch (e) {
      _snack('AI failed: $e');
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _save() async {
    if (_titleCtrl.text.trim().isEmpty) { _snack('Task title required'); return; }
    if (_selectedMember == null) { _snack('Select a member to assign to'); return; }

    setState(() => _isSaving = true);
    final subtasks = _subCtrl
        .map((c) => c.text.trim())
        .where((v) => v.isNotEmpty)
        .map((v) => {'title': v, 'isCompleted': false})
        .toList();

    await _taskCol(widget.group.id).add({
      'title':          _titleCtrl.text.trim(),
      'notes':          _notesCtrl.text.trim(),
      'priority':       _priority,
      'status':         'todo',
      'assignedToUid':  _selectedMember!.uid,
      'assignedToName': _selectedMember!.name,
      'createdByUid':   widget.me?.uid ?? '',
      'subtasks':       subtasks,
      'dueDate': _dueDate == null ? null : Timestamp.fromDate(_dueDate!),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Task assigned!')));
    }
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _titleCtrl.dispose();
    _notesCtrl.dispose();
    for (final c in _subCtrl) { c.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.92,
        decoration: const BoxDecoration(
          color: _cream,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            // Drag handle
            const SizedBox(height: 12),
            Center(
              child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                      color: _mint.withAlpha(60),
                      borderRadius: BorderRadius.circular(99))),
            ),
            const SizedBox(height: 12),

            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Assign Group Task',
                        style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: _dark,
                            letterSpacing: -0.5)),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: _dark),
                  )
                ],
              ),
            ),

            // Scrollable body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── AI Generator
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF2E2E2E), _sage],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(children: [
                            Icon(Icons.auto_awesome_rounded,
                                color: _white, size: 16),
                            SizedBox(width: 6),
                            Text('Generate with AI',
                                style: TextStyle(
                                    color: _white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14)),
                          ]),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _descCtrl,
                            maxLines: 2,
                            style: const TextStyle(fontSize: 13),
                            decoration: InputDecoration(
                              hintText:
                                  'e.g. Create slides for our ML project demo',
                              hintStyle: const TextStyle(
                                  color: const Color(0xFF5A8B7E), fontSize: 12),
                              filled: true,
                              fillColor: _white,
                              contentPadding: const EdgeInsets.all(12),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _isGenerating ? null : _generate,
                              style: FilledButton.styleFrom(
                                backgroundColor: _white,
                                foregroundColor: _dark,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                              ),
                              icon: _isGenerating
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: _dark))
                                  : const Icon(Icons.psychology_alt_rounded,
                                      size: 16),
                              label: Text(
                                _isGenerating
                                    ? 'Generating…'
                                    : 'Generate Task + Subtasks',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // ── Assign to member
                    _label('Assign To'),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 54,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: widget.group.members.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final m   = widget.group.members[i];
                          final sel = _selectedMember?.uid == m.uid;
                          return GestureDetector(
                            onTap: () => setState(() => _selectedMember = m),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: sel ? _sage : _white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                    color: sel ? _sage : _mint.withAlpha(70),
                                    width: sel ? 2 : 1),
                              ),
                              child: Row(children: [
                                Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                      color: sel
                                          ? _white.withAlpha(50)
                                          : _sage.withAlpha(25),
                                      shape: BoxShape.circle),
                                  child: Center(
                                    child: Text(
                                      m.name.isNotEmpty
                                          ? m.name[0].toUpperCase()
                                          : '?',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: sel ? _white : _sage),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(m.name.split(' ').first,
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: sel ? _white : _dark)),
                              ]),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ── Title
                    _label('Task Title'),
                    const SizedBox(height: 6),
                    _field(_titleCtrl, 'e.g. Complete Database ER Diagram',
                        Icons.edit_note_rounded),
                    const SizedBox(height: 14),

                    // ── Notes
                    _label('Notes (optional)'),
                    const SizedBox(height: 6),
                    _field(_notesCtrl, 'Extra context or instructions…',
                        Icons.notes_rounded,
                        maxLines: 2),
                    const SizedBox(height: 14),

                    // ── Priority
                    _label('Priority'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: ['low', 'medium', 'high'].map((p) {
                        final sel = _priority == p;
                        final c = p == 'high' ? _red : p == 'medium' ? _sun : _mint;
                        return ChoiceChip(
                          label: Text(p[0].toUpperCase() + p.substring(1)),
                          selected: sel,
                          onSelected: (_) => setState(() => _priority = p),
                          selectedColor: c.withAlpha(20),
                          backgroundColor: _white,
                          labelStyle: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: sel ? c : _dark),
                          shape: StadiumBorder(
                              side: BorderSide(
                                  color: sel ? c : _mint.withAlpha(55))),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),

                    // ── Due Date
                    _label('Due Date'),
                    const SizedBox(height: 6),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _pickDate,
                          icon: const Icon(Icons.calendar_month_rounded,
                              color: _sage, size: 16),
                          label: Text(
                            _dueDate == null
                                ? 'Pick a date'
                                : '${_dueDate!.day}/${_dueDate!.month}/${_dueDate!.year}',
                            style: TextStyle(
                                color: _dueDate == null
                                    ? _dark.withAlpha(120)
                                    : _sage,
                                fontWeight: FontWeight.w600,
                                fontSize: 13),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: _mint.withAlpha(70)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                            padding:
                                const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                      if (_dueDate != null) ...[
                        const SizedBox(width: 6),
                        IconButton(
                          icon: const Icon(Icons.close_rounded,
                              size: 18, color: _dark),
                          onPressed: () => setState(() => _dueDate = null),
                        ),
                      ],
                    ]),
                    const SizedBox(height: 14),

                    // ── Subtasks
                    _label('Subtasks'),
                    const SizedBox(height: 8),
                    ..._subCtrl.asMap().entries.map((e) {
                      final i = e.key;
                      final c = e.value;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(children: [
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                                color: _sage.withAlpha(18),
                                shape: BoxShape.circle),
                            child: Center(
                              child: Text('${i + 1}',
                                  style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: _sage)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: c,
                              style: const TextStyle(fontSize: 13),
                              decoration: InputDecoration(
                                hintText: 'Subtask ${i + 1}',
                                hintStyle: TextStyle(
                                    color: _dark.withAlpha(90), fontSize: 12),
                                filled: true,
                                fillColor: _white,
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(11),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          if (_subCtrl.length > 1)
                            GestureDetector(
                              onTap: () => setState(() {
                                c.dispose();
                                _subCtrl.removeAt(i);
                              }),
                              child: const Padding(
                                padding: EdgeInsets.only(left: 4),
                                child: Icon(Icons.close_rounded,
                                    size: 16, color: _dark),
                              ),
                            ),
                        ]),
                      );
                    }),
                    TextButton.icon(
                      onPressed: () => setState(() {
                        _subCtrl.add(TextEditingController());
                      }),
                      icon: const Icon(Icons.add_circle_outline_rounded,
                          color: _sage, size: 16),
                      label: const Text('Add subtask',
                          style: TextStyle(
                              color: _sage,
                              fontWeight: FontWeight.w700,
                              fontSize: 13)),
                    ),
                    const SizedBox(height: 16),

                    // ── Save
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _isSaving ? null : _save,
                        style: FilledButton.styleFrom(
                          backgroundColor: _sage,
                          foregroundColor: _white,
                          padding:
                              const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: _white))
                            : const Text('Assign Task',
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String s) => Text(s,
      style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: _dark.withAlpha(150)));

  Widget _field(TextEditingController ctrl, String hint, IconData icon,
      {int maxLines = 1}) {
    return TextField(
      controller: ctrl,
      maxLines: maxLines,
      style: const TextStyle(fontSize: 13),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: _dark.withAlpha(90), fontSize: 12),
        prefixIcon: Icon(icon, color: _sage, size: 18),
        filled: true,
        fillColor: _white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide:
              const BorderSide(color: _sage, width: 1.5),
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final p = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (!mounted || p == null) return;
    setState(() => _dueDate = p);
  }
}

// ─────────────────────────────────────────────────────────────
// Task Detail Sheet
// ─────────────────────────────────────────────────────────────
class _TaskDetailSheet extends StatefulWidget {
  const _TaskDetailSheet(
      {required this.task, required this.canEdit, required this.group});
  final _GroupTaskFull task;
  final bool canEdit;
  final CustomGroup group;

  @override
  State<_TaskDetailSheet> createState() => _TaskDetailSheetState();
}

class _TaskDetailSheetState extends State<_TaskDetailSheet> {
  late List<Map<String, dynamic>> _subtasks;

  @override
  void initState() {
    super.initState();
    _subtasks = List<Map<String, dynamic>>.from(widget.task.subtasks);
  }

  @override
  Widget build(BuildContext context) {
    final task  = widget.task;
    final done  = _subtasks.where((s) => s['isCompleted'] == true).length;
    final total = _subtasks.length;
    final pct   = total == 0 ? 0.0 : done / total;

    return Container(
      height: MediaQuery.of(context).size.height * 0.80,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      decoration: const BoxDecoration(
        color: _cream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: _mint.withAlpha(60),
                    borderRadius: BorderRadius.circular(99))),
          ),
          const SizedBox(height: 16),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Text(task.title,
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: _dark,
                      letterSpacing: -0.4)),
            ),
            if (widget.canEdit) _StatusDropdown(task: task, group: widget.group),
          ]),
          const SizedBox(height: 6),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: _sage.withAlpha(18),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text('Assigned to ${task.assignedToName}',
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _sage)),
          ),
          if (task.notes.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(task.notes,
                style: TextStyle(
                    fontSize: 13, color: _dark.withAlpha(140), height: 1.5)),
          ],
          if (total > 0) ...[
            const SizedBox(height: 18),
            Row(children: [
              const Text('Subtasks',
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800, color: _dark)),
              const Spacer(),
              Text('$done/$total',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _dark.withAlpha(140))),
            ]),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: pct,
                minHeight: 5,
                backgroundColor: _sage.withAlpha(18),
                valueColor: const AlwaysStoppedAnimation<Color>(_sage),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: _subtasks.length,
                itemBuilder: (_, i) {
                  final s    = _subtasks[i];
                  final isDone = s['isCompleted'] == true;
                  return CheckboxListTile(
                    value: isDone,
                    contentPadding: EdgeInsets.zero,
                    activeColor: _sage,
                    title: Text(
                      s['title']?.toString() ?? '',
                      style: TextStyle(
                          fontSize: 13,
                          color: isDone ? _dark.withAlpha(100) : _dark,
                          decoration: isDone
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                          fontWeight: FontWeight.w600),
                    ),
                    onChanged: widget.canEdit
                        ? (val) => _toggleSub(i, val ?? false)
                        : null,
                  );
                },
              ),
            ),
          ] else
            const Expanded(child: SizedBox()),
        ],
      ),
    );
  }

  void _toggleSub(int i, bool val) {
    final updated = List<Map<String, dynamic>>.from(_subtasks);
    updated[i] = {...updated[i], 'isCompleted': val};
    setState(() => _subtasks = updated);
    _taskCol(widget.group.id).doc(widget.task.id).update({
      'subtasks': updated,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}

class _StatusDropdown extends StatelessWidget {
  const _StatusDropdown({required this.task, required this.group});
  final _GroupTaskFull task;
  final CustomGroup group;

  @override
  Widget build(BuildContext context) {
    return DropdownButton<String>(
      value: task.status,
      underline: const SizedBox(),
      borderRadius: BorderRadius.circular(14),
      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: _sage),
      style: const TextStyle(
          fontWeight: FontWeight.w700, color: _sage, fontSize: 12),
      items: const [
        DropdownMenuItem(value: 'todo', child: Text('To Do')),
        DropdownMenuItem(value: 'doing', child: Text('Doing')),
        DropdownMenuItem(value: 'done', child: Text('Done ✓')),
      ],
      onChanged: (val) {
        if (val == null) return;
        _taskCol(group.id)
            .doc(task.id)
            .update({'status': val, 'updatedAt': FieldValue.serverTimestamp()});
        Navigator.pop(context);
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Data model (self-contained, no imports from task_item.dart)
// ─────────────────────────────────────────────────────────────
class _GroupTaskFull {
  final String id;
  final String title;
  final String notes;
  final String status;
  final String priority;
  final String assignedToUid;
  final String assignedToName;
  final String createdByUid;
  final DateTime? dueDate;
  final DateTime? createdAt;
  final List<Map<String, dynamic>> subtasks;

  const _GroupTaskFull({
    required this.id,
    required this.title,
    required this.notes,
    required this.status,
    required this.priority,
    required this.assignedToUid,
    required this.assignedToName,
    required this.createdByUid,
    this.dueDate,
    this.createdAt,
    required this.subtasks,
  });

  factory _GroupTaskFull.fromDoc(DocumentSnapshot doc) {
    final d   = doc.data() as Map<String, dynamic>;
    final raw = (d['subtasks'] as List<dynamic>? ?? []);
    final subs =
        raw.whereType<Map>().map((s) => Map<String, dynamic>.from(s)).toList();
    return _GroupTaskFull(
      id:             doc.id,
      title:          d['title'] as String? ?? '',
      notes:          d['notes'] as String? ?? '',
      status:         d['status'] as String? ?? 'todo',
      priority:       d['priority'] as String? ?? 'medium',
      assignedToUid:  d['assignedToUid'] as String? ?? '',
      assignedToName: d['assignedToName'] as String? ?? '',
      createdByUid:   d['createdByUid'] as String? ?? '',
      dueDate:        (d['dueDate'] as Timestamp?)?.toDate(),
      createdAt:      (d['createdAt'] as Timestamp?)?.toDate(),
      subtasks:       subs,
    );
  }
}
