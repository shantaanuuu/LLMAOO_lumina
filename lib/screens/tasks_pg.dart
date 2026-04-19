import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/ai_models.dart';
import '../models/task_item.dart';
import '../services/ai_service.dart';
import '../services/task_service.dart';
import '../utils/app_routes.dart';
import '../widgets/app_bottom_nav.dart';

class TasksPage extends StatefulWidget {
  const TasksPage({super.key, this.groupId, this.groupName});

  final String? groupId;
  final String? groupName;

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  final TaskService _taskService = TaskService();
  final int _navIndex = 3;

  User? get _currentUser => FirebaseAuth.instance.currentUser;

  void _onNavTap(int index) {
    if (index == _navIndex) return;
    const routes = [
      AppRoutes.dashboard,
      AppRoutes.timetable,
      AppRoutes.attendance,
      AppRoutes.tasks,
      AppRoutes.expenses,
    ];
    Navigator.pushReplacementNamed(context, routes[index]);
  }

  @override
  Widget build(BuildContext context) {
    final user = _currentUser;
    final isGroup = widget.groupId != null;

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAF4),
      floatingActionButton: user == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _showAddTaskSheet,
              backgroundColor: const Color(0xFF8EB7A2),
              foregroundColor: Colors.white,
              elevation: 3,
              icon: const Icon(Icons.add_task_rounded),
              label: const Text(
                'New Task',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
      appBar: isGroup ? AppBar(
        backgroundColor: const Color(0xFFFAFAF4),
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF2E2E2E)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          '\${widget.groupName} Tasks',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Color(0xFF2E2E2E),
          ),
        ),
      ) : null,
      body: SafeArea(
        child: user == null
            ? _buildLoggedOutState()
            : _buildTaskStream(user.uid),
      ),
      bottomNavigationBar: isGroup ? null : AppBottomNav(
        currentIndex: _navIndex,
        onTap: _onNavTap,
      ),
    );
  }

  Widget _buildTaskStream(String userId) {
    return StreamBuilder<List<TaskItem>>(
      stream: _taskService.watchTasks(userId, groupId: widget.groupId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildErrorState();
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF8EB7A2)),
            ),
          );
        }

        final tasks = snapshot.data ?? <TaskItem>[];
        return _buildContent(tasks, userId);
      },
    );
  }

  Widget _buildContent(List<TaskItem> tasks, String userId) {
    final todoTasks = tasks
        .where((task) => task.status == TaskStatus.todo)
        .toList();
    final doingTasks = tasks
        .where((task) => task.status == TaskStatus.doing)
        .toList();
    final doneTasks = tasks
        .where((task) => task.status == TaskStatus.done)
        .toList();

    double totalWeight = 0;
    double completedWeight = 0;

    for (var task in tasks) {
      if (task.subtasks.isEmpty) {
        totalWeight += 1.0;
        if (task.status == TaskStatus.done) {
          completedWeight += 1.0;
        }
      } else {
        totalWeight += task.subtasks.length;
        if (task.status == TaskStatus.done) {
          completedWeight += task.subtasks.length;
        } else {
          completedWeight += task.completedSubtasksCount;
        }
      }
    }

    final completedCount = doneTasks.length;
    final totalCount = tasks.length;
    final completion = totalWeight == 0 ? 0.0 : completedWeight / totalWeight;
    final subtaskCount = tasks.fold<int>(
      0,
      (sum, task) => sum + task.subtasks.length,
    );
    final completedSubtaskCount = tasks.fold<int>(
      0,
      (sum, task) => sum + task.completedSubtasksCount,
    );

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTopBar(totalCount),
                const SizedBox(height: 18),
                _buildHeroCard(
                  tasks.length,
                  doingTasks.length,
                  completedCount,
                  completion,
                ),
                const SizedBox(height: 16),
                _buildStatsRow(
                  totalCount,
                  doingTasks.length,
                  completedSubtaskCount,
                  subtaskCount,
                ),
                const SizedBox(height: 18),
                Text(
                  widget.groupId == null ? 'Personal workflow' : 'Group workflow',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF2E2E2E),
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Move tasks across To Do, Doing, and Done. Break big goals into smaller wins.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: const Color(0xFF2E2E2E).withAlpha(130),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 18),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            child: Column(
              children: [
                _buildBoardColumn(
                  title: 'To Do',
                  subtitle: 'Ready to start',
                  status: TaskStatus.todo,
                  tasks: todoTasks,
                  accent: const Color(0xFFEF4444),
                  background: const Color(0xFFFAFAF4),
                  userId: userId,
                ),
                const SizedBox(height: 16),
                _buildBoardColumn(
                  title: 'Doing',
                  subtitle: 'In motion',
                  status: TaskStatus.doing,
                  tasks: doingTasks,
                  accent: const Color(0xFFF6D186),
                  background: const Color(0xFFF6D186).withAlpha(40),
                  userId: userId,
                ),
                const SizedBox(height: 16),
                _buildBoardColumn(
                  title: 'Done',
                  subtitle: 'Finished strong',
                  status: TaskStatus.done,
                  tasks: doneTasks,
                  accent: const Color(0xFF8EB7A2),
                  background: const Color(0xFFA3D2CA).withAlpha(60),
                  userId: userId,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTopBar(int totalTasks) {
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF8EB7A2), Color(0xFFA3D2CA)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(
            Icons.fact_check_rounded,
            color: Colors.white,
            size: 26,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Task Board',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF2E2E2E),
                  letterSpacing: -0.6,
                ),
              ),
              Text(
                '$totalTasks tasks synced with Firebase',
                style: TextStyle(
                  fontSize: 13,
                  color: const Color(0xFF2E2E2E).withAlpha(130),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHeroCard(
    int totalCount,
    int doingCount,
    int completedCount,
    double completion,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF3D5A50), Color(0xFF8EB7A2), Color(0xFFA3D2CA)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF8EB7A2).withAlpha(55),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(38),
              borderRadius: BorderRadius.circular(30),
            ),
            child: const Text(
              'Focus mode for your day',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Build your own next-level to do system inside Lumina.',
            style: TextStyle(
              fontSize: 24,
              height: 1.2,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: -0.7,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '$doingCount active now, $completedCount completed, $totalCount total goals on your board.',
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: Colors.white.withAlpha(220),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: LinearProgressIndicator(
              value: completion,
              minHeight: 10,
              backgroundColor: Colors.white.withAlpha(38),
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xFFFFFFFF),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${(completion * 100).round()}% complete',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white.withAlpha(230),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(
    int totalCount,
    int doingCount,
    int completedSubtasks,
    int totalSubtasks,
  ) {
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            title: 'Total',
            value: '$totalCount',
            caption: 'all tasks',
            accent: const Color(0xFF8EB7A2),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            title: 'Doing',
            value: '$doingCount',
            caption: 'in progress',
            accent: const Color(0xFFF6D186),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            title: 'Subtasks',
            value: '$completedSubtasks/$totalSubtasks',
            caption: 'small wins',
            accent: const Color(0xFF8EB7A2),
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required String caption,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(10),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          ),
          const SizedBox(height: 14),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Color(0xFF2E2E2E),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              color: const Color(0xFF2E2E2E).withAlpha(160),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            style: TextStyle(
              fontSize: 11,
              color: const Color(0xFF2E2E2E).withAlpha(120),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBoardColumn({
    required String title,
    required String subtitle,
    required TaskStatus status,
    required List<TaskItem> tasks,
    required Color accent,
    required Color background,
    required String userId,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: accent.withAlpha(18),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(210),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: accent,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: const Color(0xFF2E2E2E).withAlpha(130),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withAlpha(24),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${tasks.length}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          tasks.isEmpty
              ? _buildEmptyColumnState(status, accent)
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: tasks.length,
                  separatorBuilder: (_, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final task = tasks[index];
                    return _TaskCard(
                      task: task,
                      accent: accent,
                      status: status,
                      onDelete: () => _deleteTask(userId, task),
                      onMoveBackward: status == TaskStatus.todo
                          ? null
                          : () => _taskService.updateStatus(
                              userId,
                              task.id,
                              _previousStatus(status),
                              groupId: widget.groupId
                            ),
                      onMoveForward: status == TaskStatus.done
                          ? null
                          : () => _taskService.updateStatus(
                              userId,
                              task.id,
                              _nextStatus(status),
                              groupId: widget.groupId
                            ),
                      onToggleSubtask: (subtaskIndex, value) {
                        _taskService.toggleSubtask(
                          userId,
                          task,
                          subtaskIndex,
                          value,
                          groupId: widget.groupId
                        );
                      },
                    );
                  },
                ),
        ],
      ),
    );
  }

  Widget _buildEmptyColumnState(TaskStatus status, Color accent) {
    String title;
    String subtitle;

    switch (status) {
      case TaskStatus.todo:
        title = 'Nothing pending';
        subtitle = 'Add a fresh task and it will appear here.';
        break;
      case TaskStatus.doing:
        title = 'No active work';
        subtitle = 'Move a task here when you start working on it.';
        break;
      case TaskStatus.done:
        title = 'No finished tasks yet';
        subtitle = 'Complete a task to celebrate the win here.';
        break;
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(Icons.inbox_rounded, size: 36, color: accent),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Color(0xFF2E2E2E),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: const Color(0xFF2E2E2E).withAlpha(130),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoggedOutState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF8EB7A2), Color(0xFFA3D2CA)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(28),
              ),
              child: const Icon(
                Icons.lock_person_rounded,
                color: Colors.white,
                size: 44,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Sign in to load your personal tasks',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: Color(0xFF2E2E2E),
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Your board is stored on Firebase per account, so your task progress stays with you.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.6,
                color: const Color(0xFF2E2E2E).withAlpha(130),
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: () {
                Navigator.pushReplacementNamed(context, AppRoutes.login);
              },
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF8EB7A2),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: const Text(
                'Go to Login',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 54,
              color: Color(0xFFEF4444),
            ),
            const SizedBox(height: 16),
            const Text(
              'Unable to load tasks',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Color(0xFF2E2E2E),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Check Firestore rules or your internet connection and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: const Color(0xFF2E2E2E).withAlpha(130),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteTask(String userId, TaskItem task) async {
    await _taskService.deleteTask(userId, task.id, groupId: widget.groupId);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${task.title} deleted'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _showAddTaskSheet() async {
    final user = _currentUser;
    if (user == null) return;

    final task = await showModalBottomSheet<TaskItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const _CreateTaskSheet(),
    );

    if (task == null) {
      return;
    }

    await _taskService.addTask(user.uid, task, groupId: widget.groupId);
  }

  TaskStatus _nextStatus(TaskStatus status) {
    switch (status) {
      case TaskStatus.todo:
        return TaskStatus.doing;
      case TaskStatus.doing:
        return TaskStatus.done;
      case TaskStatus.done:
        return TaskStatus.done;
    }
  }

  TaskStatus _previousStatus(TaskStatus status) {
    switch (status) {
      case TaskStatus.todo:
        return TaskStatus.todo;
      case TaskStatus.doing:
        return TaskStatus.todo;
      case TaskStatus.done:
        return TaskStatus.doing;
    }
  }
}

class _CreateTaskSheet extends StatefulWidget {
  const _CreateTaskSheet();

  @override
  State<_CreateTaskSheet> createState() => _CreateTaskSheetState();
}

class _CreateTaskSheetState extends State<_CreateTaskSheet> {
  final AiService _aiService = AiService();
  final _generationController = TextEditingController();
  final _titleController = TextEditingController();
  final _categoryController = TextEditingController();
  final _notesController = TextEditingController();
  final List<TextEditingController> _subtaskControllers = [
    TextEditingController(),
    TextEditingController(),
  ];

  DateTime? _dueDate;
  TaskPriority _selectedPriority = TaskPriority.medium;
  bool _isGenerating = false;
  bool _isSaving = false;

  @override
  void dispose() {
    _generationController.dispose();
    _titleController.dispose();
    _categoryController.dispose();
    _notesController.dispose();
    for (final controller in _subtaskControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );

    if (!mounted || picked == null) return;
    setState(() => _dueDate = picked);
  }

  Future<void> _generateTaskDraft() async {
    final messenger = ScaffoldMessenger.of(context);
    final description = _generationController.text.trim();

    if (description.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Describe what you want to do first')),
      );
      return;
    }

    setState(() => _isGenerating = true);

    try {
      final draft = await _aiService.generateTaskDraft(description);
      if (!mounted) return;
      _applyDraft(draft);
      messenger.showSnackBar(
        const SnackBar(content: Text('AI task draft generated')),
      );
    } on AiServiceException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Unable to generate task draft right now'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isGenerating = false);
      }
    }
  }

  void _applyDraft(AiTaskDraft draft) {
    setState(() {
      _titleController.text = draft.title;
      _categoryController.text = draft.category;
      _notesController.text = draft.notes;
      for (final controller in _subtaskControllers) {
        controller.dispose();
      }
      _subtaskControllers
        ..clear()
        ..addAll(
          (draft.subtasks.isEmpty ? ['', ''] : draft.subtasks).map(
            (item) => TextEditingController(text: item),
          ),
        );
      _selectedPriority = draft.priority;
      _dueDate = draft.suggestedDueDate ?? _dueDate;
    });
  }

  void _saveTask() {
    final messenger = ScaffoldMessenger.of(context);
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Task title is required')),
      );
      return;
    }

    final subtasks = _subtaskControllers
        .map((controller) => controller.text.trim())
        .where((value) => value.isNotEmpty)
        .map((value) => TaskSubtask(title: value, isCompleted: false))
        .toList();

    setState(() => _isSaving = true);

    final task = TaskItem(
      id: '',
      title: title,
      category: _categoryController.text.trim().isEmpty
          ? 'Personal'
          : _categoryController.text.trim(),
      notes: _notesController.text.trim(),
      status: TaskStatus.todo,
      priority: _selectedPriority,
      dueDate: _dueDate,
      subtasks: subtasks,
      createdAt: null,
      updatedAt: null,
    );

    Navigator.of(context).pop(task);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFFFAFAF4),
          borderRadius: BorderRadius.vertical(top: Radius.circular(34)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 46,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFA3D2CA).withAlpha(60),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Create a new personal task',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF2E2E2E),
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Add priority, due date, notes, and smaller subtasks so big work feels manageable.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: const Color(0xFF2E2E2E).withAlpha(130),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF2E2E2E), Color(0xFF8EB7A2)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: Colors.white.withAlpha(28),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.auto_awesome_rounded,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Generate task with AI',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Describe the work once and let Gemini fill the task and subtasks.',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    height: 1.5,
                                    color: Color(0xFF8EB7A2),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _generationController,
                        maxLines: 3,
                        decoration: InputDecoration(
                          hintText:
                              'Example: I need to prepare for my OS viva this weekend and revise file systems, memory management, and important viva questions.',
                          hintStyle: const TextStyle(color: Color(0xFF5A8B7E)),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: const BorderSide(
                              color: Color(0xFF8EB7A2),
                              width: 1.2,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _isGenerating ? null : _generateTaskDraft,
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF2E2E2E),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          icon: _isGenerating
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Color(0xFF2E2E2E),
                                    ),
                                  ),
                                )
                              : const Icon(Icons.psychology_alt_rounded),
                          label: Text(
                            _isGenerating
                                ? 'Generating task...'
                                : 'Generate task and subtasks',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _taskSheetField(
                  controller: _titleController,
                  label: 'Task title',
                  hint: 'Finish DSA revision plan',
                  icon: Icons.edit_note_rounded,
                ),
                const SizedBox(height: 14),
                _taskSheetField(
                  controller: _categoryController,
                  label: 'Category',
                  hint: 'Study, Health, Project...',
                  icon: Icons.category_rounded,
                ),
                const SizedBox(height: 14),
                _taskSheetField(
                  controller: _notesController,
                  label: 'Notes',
                  hint: 'Anything important about this task',
                  icon: Icons.notes_rounded,
                  maxLines: 4,
                ),
                const SizedBox(height: 18),
                Text(
                  'Priority',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF2E2E2E).withAlpha(160),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: TaskPriority.values.map((priority) {
                    final isSelected = _selectedPriority == priority;
                    final color = _sheetPriorityColor(priority);
                    return ChoiceChip(
                      label: Text(_sheetPriorityLabel(priority)),
                      selected: isSelected,
                      onSelected: (_) {
                        setState(() => _selectedPriority = priority);
                      },
                      selectedColor: color.withAlpha(24),
                      backgroundColor: Colors.white,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: isSelected ? color : const Color(0xFF2E2E2E),
                      ),
                      shape: StadiumBorder(
                        side: BorderSide(
                          color: isSelected ? color : const Color(0xFFA3D2CA).withAlpha(60),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),
                Text(
                  'Due date',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF2E2E2E).withAlpha(160),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickDate,
                        icon: const Icon(Icons.calendar_month_rounded),
                        label: Text(
                          _dueDate == null
                              ? 'Pick date'
                              : _sheetDateLabel(_dueDate!),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF2E2E2E),
                          side: BorderSide(color: const Color(0xFFA3D2CA).withAlpha(60)),
                          backgroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      ),
                    ),
                    if (_dueDate != null) ...[
                      const SizedBox(width: 10),
                      IconButton.filledTonal(
                        onPressed: () => setState(() => _dueDate = null),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Text(
                      'Subtasks',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF2E2E2E).withAlpha(160),
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () {
                        setState(() {
                          _subtaskControllers.add(TextEditingController());
                        });
                      },
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add subtask'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...List.generate(_subtaskControllers.length, (index) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: _taskSheetField(
                            controller: _subtaskControllers[index],
                            label: 'Step ${index + 1}',
                            hint: 'Smaller task step',
                            icon: Icons.subdirectory_arrow_right_rounded,
                          ),
                        ),
                        if (_subtaskControllers.length > 1) ...[
                          const SizedBox(width: 8),
                          IconButton(
                            onPressed: () {
                              setState(() {
                                final controller = _subtaskControllers.removeAt(
                                  index,
                                );
                                controller.dispose();
                              });
                            },
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                        ],
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _isSaving ? null : _saveTask,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF8EB7A2),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : const Text(
                            'Save task to Firebase',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.accent,
    required this.status,
    required this.onDelete,
    required this.onMoveBackward,
    required this.onMoveForward,
    required this.onToggleSubtask,
  });

  final TaskItem task;
  final Color accent;
  final TaskStatus status;
  final VoidCallback onDelete;
  final VoidCallback? onMoveBackward;
  final VoidCallback? onMoveForward;
  final void Function(int index, bool value) onToggleSubtask;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(10),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(color: accent.withAlpha(26)),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          collapsedShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 4,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                task.title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2E2E2E),
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _InfoChip(
                    icon: Icons.folder_open_rounded,
                    label: task.category,
                    background: const Color(0xFFFAFAF4),
                    foreground: const Color(0xFF2E2E2E),
                  ),
                  _InfoChip(
                    icon: Icons.flag_rounded,
                    label: task.priority.name.toUpperCase(),
                    background: _priorityColor(task.priority).withAlpha(24),
                    foreground: _priorityColor(task.priority),
                  ),
                  if (task.dueDate != null)
                    _InfoChip(
                      icon: Icons.calendar_today_rounded,
                      label: _formatDate(task.dueDate!),
                      background: const Color(0xFFA3D2CA).withAlpha(50),
                      foreground: const Color(0xFF8EB7A2),
                    ),
                ],
              ),
              if (task.notes.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  task.notes,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: const Color(0xFF2E2E2E).withAlpha(130),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
          trailing: status == TaskStatus.done
              ? Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFA3D2CA).withAlpha(60),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: IconButton(
                    onPressed: onDelete,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: Color(0xFF8EB7A2),
                    ),
                    tooltip: 'Delete task',
                  ),
                )
              : PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'delete') {
                      onDelete();
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem<String>(
                      value: 'delete',
                      child: Text('Delete task'),
                    ),
                  ],
                ),
          children: [
            if (task.subtasks.isNotEmpty) ...[
              Row(
                children: [
                  const Text(
                    'Subtasks',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF2E2E2E),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${task.completedSubtasksCount}/${task.subtasks.length}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF2E2E2E).withAlpha(130),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: task.subtaskProgress,
                  minHeight: 8,
                  backgroundColor: const Color(0xFFFAFAF4),
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                ),
              ),
              const SizedBox(height: 10),
              ...List.generate(task.subtasks.length, (index) {
                final subtask = task.subtasks[index];
                return CheckboxListTile(
                  value: subtask.isCompleted,
                  onChanged: (value) {
                    if (value == null) return;
                    onToggleSubtask(index, value);
                  },
                  activeColor: accent,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    subtask.title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: subtask.isCompleted
                          ? const Color(0xFFA3D2CA)
                          : const Color(0xFF2E2E2E),
                      decoration: subtask.isCompleted
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                    ),
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                );
              }),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                if (onMoveBackward != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onMoveBackward,
                      icon: const Icon(Icons.arrow_back_rounded),
                      label: const Text('Back'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF2E2E2E),
                        side: BorderSide(color: const Color(0xFFA3D2CA).withAlpha(60)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                if (onMoveBackward != null && onMoveForward != null)
                  const SizedBox(width: 10),
                if (onMoveForward != null)
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onMoveForward,
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text('Move'),
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (status == TaskStatus.done) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Remove from Done'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF8EB7A2),
                    side: const BorderSide(color: Color(0xFF8EB7A2)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _formatDate(DateTime value) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${value.day} ${months[value.month - 1]}';
  }

  static Color _priorityColor(TaskPriority priority) {
    switch (priority) {
      case TaskPriority.high:
        return const Color(0xFFEF4444);
      case TaskPriority.medium:
        return const Color(0xFFF6D186);
      case TaskPriority.low:
        return const Color(0xFF8EB7A2);
    }
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

Widget _taskSheetField({
  required TextEditingController controller,
  required String label,
  required String hint,
  required IconData icon,
  int maxLines = 1,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: const Color(0xFF2E2E2E).withAlpha(160),
        ),
      ),
      const SizedBox(height: 8),
      TextField(
        controller: controller,
        maxLines: maxLines,
        decoration: InputDecoration(
          hintText: hint,
          filled: true,
          fillColor: Colors.white,
          prefixIcon: maxLines == 1
              ? Icon(icon, color: const Color(0xFF8EB7A2))
              : null,
          alignLabelWithHint: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide(color: const Color(0xFFFAFAF4)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: const BorderSide(color: Color(0xFF8EB7A2), width: 1.3),
          ),
        ),
      ),
    ],
  );
}

String _sheetDateLabel(DateTime value) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${value.day} ${months[value.month - 1]} ${value.year}';
}

String _sheetPriorityLabel(TaskPriority priority) {
  switch (priority) {
    case TaskPriority.high:
      return 'High';
    case TaskPriority.medium:
      return 'Medium';
    case TaskPriority.low:
      return 'Low';
  }
}

Color _sheetPriorityColor(TaskPriority priority) {
  switch (priority) {
    case TaskPriority.high:
      return const Color(0xFFEF4444);
    case TaskPriority.medium:
      return const Color(0xFFF6D186);
    case TaskPriority.low:
      return const Color(0xFF8EB7A2);
  }
}


