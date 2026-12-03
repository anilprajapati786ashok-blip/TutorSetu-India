import 'package:flutter/material.dart';
import 'theme/app_theme.dart';
import 'screens/splash_login_screen.dart';

void main() {
  runApp(const TutorSetuStudentApp());
}

class TutorSetuStudentApp extends StatelessWidget {
  const TutorSetuStudentApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TutorSetu India - Student & Parent',
      debugShowCheckedModeBanner: false,
      theme: TutorSetuTheme.themeData,
      home: const SplashLoginScreen(),
    );
  }
}
