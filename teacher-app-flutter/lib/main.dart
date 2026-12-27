import 'package:flutter/material.dart';
import 'theme/app_theme.dart';
import 'services/api_service.dart';
import 'screens/teacher_login_screen.dart';
import 'screens/teacher_dashboard_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppThemeController.init();
  await AppLanguageController.init();
  runApp(const TutorSetuTeacherApp());
}

class TutorSetuTeacherApp extends StatelessWidget {
  const TutorSetuTeacherApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppThemeController.mode,
      builder: (_, themeMode, __) => ValueListenableBuilder<String>(
        valueListenable: AppLanguageController.lang,
        builder: (_, __, ___) => MaterialApp(
          title: 'TutorSetu India - Teacher Partner',
          debugShowCheckedModeBanner: false,
          theme: TutorSetuTeacherTheme.themeData,
          darkTheme: TutorSetuTeacherTheme.darkThemeData,
          themeMode: themeMode,
          home: const _TeacherAuthGate(),
        ),
      ),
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
