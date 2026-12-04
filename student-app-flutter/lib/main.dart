import 'package:flutter/material.dart';
import 'theme/app_theme.dart';
import 'services/api_service.dart';
import 'services/update_service.dart';
import 'screens/splash_login_screen.dart';
import 'screens/student_home_screen.dart';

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
      home: const _StudentAuthGate(),
    );
  }
}

class _StudentAuthGate extends StatefulWidget {
  const _StudentAuthGate();

  @override
  State<_StudentAuthGate> createState() => _StudentAuthGateState();
}

class _StudentAuthGateState extends State<_StudentAuthGate> {
  bool? _hasSession;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final valid = await ApiService.hasValidSession();
    if (!mounted) return;
    setState(() => _hasSession = valid);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AutoUpdateService.checkForUpdate(context, apkAssetName: 'TutorSetu_Student_v3.apk');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_hasSession == null) {
      return const Scaffold(
        backgroundColor: TutorSetuTheme.navyBlue,
        body: Center(child: CircularProgressIndicator(color: TutorSetuTheme.saffronOrange)),
      );
    }
    return _hasSession! ? const StudentHomeScreen() : const SplashLoginScreen();
  }
}
