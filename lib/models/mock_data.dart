// ============================================================
// mock_data.dart
// Dummy data for the Dashboard.
// ============================================================

import 'dashboard_models.dart';

class MockDashboardData {
  static const UserProfile currentUser = UserProfile(
    name: 'Dhruv Jagare',
    role: 'Student · CE Sem 4',
    avatarUrl: '',
    notificationCount: 3,
  );

  static const List<SummaryCardModel> summaryCards = [
    SummaryCardModel(
      title: 'Attendance',
      value: '87%',
      subtitle: '↑ 2% this week',
      iconAsset: 'calendar_today',
      colorHex: '#4F8EF7',
    ),
    SummaryCardModel(
      title: 'Tasks Due',
      value: '5',
      subtitle: '2 high priority',
      iconAsset: 'assignment',
      colorHex: '#F7824F',
    ),
    SummaryCardModel(
      title: 'Notifications',
      value: '3',
      subtitle: '1 unread alert',
      iconAsset: 'notifications',
      colorHex: '#9B59B6',
    ),
    SummaryCardModel(
      title: 'GPA / CGPA',
      value: '8.4',
      subtitle: 'Last semester',
      iconAsset: 'school',
      colorHex: '#1ABC9C',
    ),
  ];

  static const List<ScheduleItem> todaySchedule = [
    ScheduleItem(
      subject: 'Data Structures',
      teacher: 'Prof. R. Mehta',
      room: 'Room 204',
      startTime: '09:00',
      endTime: '10:00',
      isOngoing: false,
    ),
    ScheduleItem(
      subject: 'Operating Systems',
      teacher: 'Prof. S. Joshi',
      room: 'Room 301',
      startTime: '10:15',
      endTime: '11:15',
      isOngoing: true,
    ),
    ScheduleItem(
      subject: 'Machine Learning Lab',
      teacher: 'Prof. P. Nair',
      room: 'Lab 102',
      startTime: '12:00',
      endTime: '13:30',
      isOngoing: false,
    ),
    ScheduleItem(
      subject: 'Computer Networks',
      teacher: 'Prof. A. Rao',
      room: 'Room 105',
      startTime: '14:00',
      endTime: '15:00',
      isOngoing: false,
    ),
  ];

  static const List<TaskItem> upcomingTasks = [
    TaskItem(
      title: 'Submit ML Assignment 3',
      subject: 'Machine Learning',
      dueDate: 'Today, 11:59 PM',
      priority: TaskPriority.high,
    ),
    TaskItem(
      title: 'OS Lab Report',
      subject: 'Operating Systems',
      dueDate: 'Tomorrow',
      priority: TaskPriority.high,
    ),
    TaskItem(
      title: 'CN Module 4 Notes',
      subject: 'Computer Networks',
      dueDate: 'Apr 20',
      priority: TaskPriority.medium,
    ),
    TaskItem(
      title: 'DSA Practice Problems',
      subject: 'Data Structures',
      dueDate: 'Apr 22',
      priority: TaskPriority.low,
      isCompleted: true,
    ),
  ];

  static const List<QuickAction> quickActions = [
    QuickAction(
      label: 'Timetable',
      iconName: 'schedule',
      routeName: '/timetable',
    ),
    QuickAction(
      label: 'Attendance',
      iconName: 'fact_check',
      routeName: '/attendance',
    ),
    QuickAction(label: 'Focus Mode', iconName: 'focus', routeName: '/focus'),
    QuickAction(
      label: 'Group Chat',
      iconName: 'group_chat',
      routeName: '/group_chat',
    ),
    QuickAction(
      label: 'Study Squads',
      iconName: 'study_squads',
      routeName: '/study_squads',
    ),
    QuickAction(
      label: 'Assignments',
      iconName: 'assignment',
      routeName: '/assignments',
    ),
    QuickAction(label: 'Notices', iconName: 'campaign', routeName: '/notices'),
    QuickAction(label: 'Marks', iconName: 'grade', routeName: '/marks'),
    QuickAction(label: 'Profile', iconName: 'person', routeName: '/profile'),
  ];
}
