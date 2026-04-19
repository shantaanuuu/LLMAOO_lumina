import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/task_item.dart';

class TaskService {
  TaskService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _tasksRef(String userId, {String? groupId}) {
    if (groupId != null && groupId.isNotEmpty) {
      return _firestore.collection('groups').doc(groupId).collection('tasks');
    }
    return _firestore.collection('users').doc(userId).collection('tasks');
  }

  Stream<List<TaskItem>> watchTasks(String userId, {String? groupId}) {
    return _tasksRef(userId, groupId: groupId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(TaskItem.fromDocument).toList());
  }

  Future<void> addTask(String userId, TaskItem task, {String? groupId}) async {
    await _tasksRef(userId, groupId: groupId).add(task.toMap());
  }

  Future<void> updateTask(String userId, TaskItem task, {String? groupId}) async {
    final payload = task.toMap();
    payload['createdAt'] = task.createdAt == null
        ? FieldValue.serverTimestamp()
        : Timestamp.fromDate(task.createdAt!);
    await _tasksRef(userId, groupId: groupId).doc(task.id).set(payload, SetOptions(merge: true));
  }

  Future<void> updateStatus(
    String userId,
    String taskId,
    TaskStatus status,
    {String? groupId}
  ) async {
    await _tasksRef(userId, groupId: groupId).doc(taskId).update({
      'status': status.name,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> toggleSubtask(
    String userId,
    TaskItem task,
    int index,
    bool isCompleted,
    {String? groupId}
  ) async {
    final updated = [...task.subtasks];
    updated[index] = updated[index].copyWith(isCompleted: isCompleted);

    await _tasksRef(userId, groupId: groupId).doc(task.id).update({
      'subtasks': updated.map((item) => item.toMap()).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteTask(String userId, String taskId, {String? groupId}) async {
    await _tasksRef(userId, groupId: groupId).doc(taskId).delete();
  }
}
