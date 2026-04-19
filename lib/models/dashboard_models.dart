// ============================================================
// dashboard_models.dart
// All data models for the Dashboard screen.
// ============================================================

class SummaryCardModel {
  final String title;
  final String value;
  final String subtitle;
  final String iconAsset;
  final String colorHex;

  const SummaryCardModel({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.iconAsset,
    required this.colorHex,
  });
}

class ScheduleItem {
  final String subject;
  final String teacher;
  final String room;
  final String startTime;
  final String endTime;
  final bool isOngoing;

  const ScheduleItem({
    required this.subject,
    required this.teacher,
    required this.room,
    required this.startTime,
    required this.endTime,
    this.isOngoing = false,
  });
}

class TaskItem {
  final String title;
  final String subject;
  final String dueDate;
  final TaskPriority priority;
  final bool isCompleted;

  const TaskItem({
    required this.title,
    required this.subject,
    required this.dueDate,
    required this.priority,
    this.isCompleted = false,
  });
}

enum TaskPriority { high, medium, low }

class QuickAction {
  final String label;
  final String iconName;
  final String routeName;

  const QuickAction({
    required this.label,
    required this.iconName,
    required this.routeName,
  });
}

class UserProfile {
  final String name;
  final String role;
  final String avatarUrl;
  final int notificationCount;

  const UserProfile({
    required this.name,
    required this.role,
    this.avatarUrl = '',
    this.notificationCount = 0,
  });
}