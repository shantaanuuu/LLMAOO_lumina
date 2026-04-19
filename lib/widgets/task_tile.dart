// ============================================================
// task_tile.dart
// Reusable tile for displaying an upcoming task/assignment.
// ============================================================

import 'package:flutter/material.dart';
import '../models/dashboard_models.dart';

class TaskTile extends StatelessWidget {
  final TaskItem item;

  const TaskTile({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final priorityColor = _priorityColor(item.priority);
    final priorityLabel = _priorityLabel(item.priority);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: item.isCompleted ? const Color(0xFFF8F8FC) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEEEEF5), width: 1.2),
        boxShadow: [
          if (!item.isCompleted)
            BoxShadow(
              color: Colors.black.withAlpha((0.04 * 255).round()),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: item.isCompleted ? const Color(0xFF1ABC9C) : Colors.transparent,
              border: Border.all(
                color: item.isCompleted ? const Color(0xFF1ABC9C) : Colors.grey.shade300,
                width: 2,
              ),
            ),
            child: item.isCompleted
                ? const Icon(Icons.check_rounded, size: 13, color: Colors.white)
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: item.isCompleted ? Colors.grey.shade400 : const Color(0xFF1A1A2E),
                    decoration: item.isCompleted ? TextDecoration.lineThrough : null,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.book_outlined, size: 11, color: Colors.grey.shade500),
                    const SizedBox(width: 4),
                    Text(item.subject, style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                    const SizedBox(width: 10),
                    Icon(Icons.access_time_rounded, size: 11, color: Colors.grey.shade500),
                    const SizedBox(width: 4),
                    Text(item.dueDate, style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                  ],
                ),
              ],
            ),
          ),
          if (!item.isCompleted)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: priorityColor.withAlpha((0.12 * 255).round()),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                priorityLabel,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: priorityColor,
                  letterSpacing: 0.3,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Color _priorityColor(TaskPriority p) {
    switch (p) {
      case TaskPriority.high:
        return const Color(0xFFE74C3C);
      case TaskPriority.medium:
        return const Color(0xFFF7824F);
      case TaskPriority.low:
        return const Color(0xFF1ABC9C);
    }
  }

  String _priorityLabel(TaskPriority p) {
    switch (p) {
      case TaskPriority.high:
        return 'High';
      case TaskPriority.medium:
        return 'Medium';
      case TaskPriority.low:
        return 'Low';
    }
  }
}