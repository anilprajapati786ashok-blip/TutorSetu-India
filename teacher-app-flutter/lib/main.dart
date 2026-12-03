import 'package:flutter/material.dart';
import 'theme/app_theme.dart';
import 'screens/teacher_login_screen.dart';

void main() {
  runApp(const TutorSetuTeacherApp());
}

class TutorSetuTeacherApp extends StatelessWidget {
  const TutorSetuTeacherApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TutorSetu India - Teacher Partner',
      debugShowCheckedModeBanner: false,
      theme: TutorSetuTeacherTheme.themeData,
      home: const TeacherLoginScreen(),
    );
  }
}
