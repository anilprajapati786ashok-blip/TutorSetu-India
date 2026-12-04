import 'package:flutter/material.dart';
import 'theme/app_theme.dart';
import 'services/api_service.dart';
import 'services/update_service.dart';
import 'screens/teacher_login_screen.dart';
import 'screens/teacher_dashboard_screen.dart';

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
      home: const _TeacherAuthGate(),
    );
  }
}

class _TeacherAuthGate extends StatefulWidget {
  const _TeacherAuthGate();

  @override
  State<_TeacherAuthGate> createState() => _TeacherAuthGateState();
}

class _TeacherAuthGateState extends State<_TeacherAuthGate> {
  bool? _hasSession;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final valid = await TeacherApiService.hasValidSession();
    if (!mounted) return;
    setState(() => _hasSession = valid);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AutoUpdateService.checkForUpdate(context, apkAssetName: 'TutorSetu_Teacher_v3.apk');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_hasSession == null) {
      return const Scaffold(
        backgroundColor: TutorSetuTeacherTheme.navyBlue,
        body: Center(child: CircularProgressIndicator(color: TutorSetuTeacherTheme.saffronOrange)),
      );
    }
    return _hasSession! ? const TeacherDashboardScreen() : const TeacherLoginScreen();
  }
}
