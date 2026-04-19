import 'package:cloud_firestore/cloud_firestore.dart';

enum TaskStatus { todo, doing, done }

enum TaskPriority { low, medium, high }

class TaskSubtask {
  const TaskSubtask({required this.title, required this.isCompleted});

  final String title;
  final bool isCompleted;

  factory TaskSubtask.fromMap(Map<String, dynamic> map) {
    return TaskSubtask(
      title: (map['title'] as String? ?? '').trim(),
      isCompleted: map['isCompleted'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {'title': title, 'isCompleted': isCompleted};
  }

  TaskSubtask copyWith({String? title, bool? isCompleted}) {
    return TaskSubtask(
      title: title ?? this.title,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }
}

class TaskItem {
  const TaskItem({
    required this.id,
    required this.title,
    required this.category,
    required this.notes,
    required this.status,
    required this.priority,
    required this.subtasks,
    required this.createdAt,
    required this.updatedAt,
    this.dueDate,
  });

  final String id;
  final String title;
  final String category;
  final String notes;
  final TaskStatus status;
  final TaskPriority priority;
  final DateTime? dueDate;
  final List<TaskSubtask> subtasks;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  int get completedSubtasksCount =>
      subtasks.where((item) => item.isCompleted).length;
  double get subtaskProgress =>
      subtasks.isEmpty ? 0 : completedSubtasksCount / subtasks.length;

  factory TaskItem.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final subtasksData = (data['subtasks'] as List<dynamic>? ?? <dynamic>[])
        .whereType<Map>()
        .map((item) => TaskSubtask.fromMap(Map<String, dynamic>.from(item)))
        .where((item) => item.title.isNotEmpty)
        .toList();

    return TaskItem(
      id: doc.id,
      title: (data['title'] as String? ?? '').trim(),
      category: (data['category'] as String? ?? 'Personal').trim(),
      notes: (data['notes'] as String? ?? '').trim(),
      status: _taskStatusFromString(data['status'] as String?),
      priority: _taskPriorityFromString(data['priority'] as String?),
      dueDate: (data['dueDate'] as Timestamp?)?.toDate(),
      subtasks: subtasksData,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'category': category,
      'notes': notes,
      'status': status.name,
      'priority': priority.name,
      'dueDate': dueDate == null ? null : Timestamp.fromDate(dueDate!),
      'subtasks': subtasks.map((item) => item.toMap()).toList(),
      'createdAt': createdAt == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(createdAt!),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  TaskItem copyWith({
    String? id,
    String? title,
    String? category,
    String? notes,
    TaskStatus? status,
    TaskPriority? priority,
    DateTime? dueDate,
    bool clearDueDate = false,
    List<TaskSubtask>? subtasks,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TaskItem(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      dueDate: clearDueDate ? null : dueDate ?? this.dueDate,
      subtasks: subtasks ?? this.subtasks,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

TaskStatus _taskStatusFromString(String? value) {
  switch (value) {
    case 'doing':
      return TaskStatus.doing;
    case 'done':
      return TaskStatus.done;
    case 'todo':
    default:
      return TaskStatus.todo;
  }
}

TaskPriority _taskPriorityFromString(String? value) {
  switch (value) {
    case 'high':
      return TaskPriority.high;
    case 'low':
      return TaskPriority.low;
    case 'medium':
    default:
      return TaskPriority.medium;
  }
}
