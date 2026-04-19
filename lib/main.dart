import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'screens/login_pg.dart';
import 'screens/home_pg.dart';
import 'screens/attendance_pg.dart';
import 'screens/timetable_pg.dart';
import 'screens/calendar_pg.dart';
import 'screens/tasks_pg.dart';
import 'screens/profile_pg.dart';
import 'screens/bunk_pg.dart';
import 'screens/focus_pg.dart';
import 'screens/second_brain_pg.dart';
import 'screens/group_chat_pg.dart';
import 'screens/study_squads_pg.dart';
import 'screens/expense_pg.dart';
import 'screens/alerts_pg.dart';
import 'utils/app_routes.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'services/user_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  FirebaseAuth.instance.authStateChanges().listen((user) {
    if (user != null) {
      UserService.upsertCurrentUser();
    }
  });

  runApp(const LuminaApp());
}

class LuminaApp extends StatelessWidget {
  const LuminaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lumina',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.deepPurple),
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              backgroundColor: Color(0xFFF4F6FB),
              body: Center(child: CircularProgressIndicator(color: Color(0xFF4F8EF7))),
            );
          }
          if (snapshot.hasData && snapshot.data != null) {
            return const HomePage();
          }
          return const LoginPage();
        },
      ),
      routes: {
        AppRoutes.login: (context) => const LoginPage(),
        AppRoutes.attendance: (context) => const AttendancePage(),
        AppRoutes.timetable: (context) => const TimetablePage(),
        AppRoutes.calendar: (context) => const CalendarPage(),
        AppRoutes.tasks: (context) => const TasksPage(),
        AppRoutes.profile: (context) => const ProfilePage(),
        AppRoutes.bunk: (context) => const BunkPage(),
        AppRoutes.focus: (context) => const FocusPage(),
        AppRoutes.assistant: (context) => const SecondBrainPage(),
        AppRoutes.groupChat: (context) => const GroupChatPage(),
        AppRoutes.studySquads: (context) => const StudySquadsPage(),
        AppRoutes.expenses: (context) => const ExpensePage(),
        '/alerts': (context) => const AlertsPage(),
      },
    );
  }
}
