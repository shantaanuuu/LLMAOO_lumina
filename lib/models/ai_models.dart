import 'task_item.dart';

class AiTaskDraft {
  const AiTaskDraft({
    required this.title,
    required this.category,
    required this.notes,
    required this.priority,
    required this.subtasks,
    this.suggestedDueDate,
  });

  final String title;
  final String category;
  final String notes;
  final TaskPriority priority;
  final List<String> subtasks;
  final DateTime? suggestedDueDate;

  factory AiTaskDraft.fromMap(Map<String, dynamic> map) {
    return AiTaskDraft(
      title: (map['title'] as String? ?? '').trim(),
      category: (map['category'] as String? ?? 'Personal').trim(),
      notes: (map['notes'] as String? ?? '').trim(),
      priority: _parsePriority(map['priority'] as String?),
      subtasks: (map['subtasks'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => (item['title'] as String? ?? '').trim())
          .where((title) => title.isNotEmpty)
          .toList(),
      suggestedDueDate: _parseDate(map['suggestedDueDate'] as String?),
    );
  }

  static TaskPriority _parsePriority(String? value) {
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

  static DateTime? _parseDate(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }

    return DateTime.tryParse(value.trim());
  }
}

class StudyAssistantResponse {
  const StudyAssistantResponse({required this.reply, required this.followUps});

  final String reply;
  final List<String> followUps;

  factory StudyAssistantResponse.fromMap(Map<String, dynamic> map) {
    return StudyAssistantResponse(
      reply: (map['reply'] as String? ?? '').trim(),
      followUps: (map['followUps'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList(),
    );
  }
}
