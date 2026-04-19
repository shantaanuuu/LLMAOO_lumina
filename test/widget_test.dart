import 'package:flutter_test/flutter_test.dart';
import 'package:lumina/models/task_item.dart';

void main() {
  test('task subtask progress is calculated correctly', () {
    const task = TaskItem(
      id: 'task-1',
      title: 'Prepare for exam',
      category: 'Study',
      notes: 'Break revision into smaller pieces',
      status: TaskStatus.doing,
      priority: TaskPriority.high,
      dueDate: null,
      subtasks: [
        TaskSubtask(title: 'Revise Unit 1', isCompleted: true),
        TaskSubtask(title: 'Revise Unit 2', isCompleted: false),
        TaskSubtask(title: 'Solve PYQs', isCompleted: true),
      ],
      createdAt: null,
      updatedAt: null,
    );

    expect(task.completedSubtasksCount, 2);
    expect(task.subtaskProgress, closeTo(2 / 3, 0.001));
  });
}
