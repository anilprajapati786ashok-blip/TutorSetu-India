import 'package:flutter/material.dart';
import 'theme/app_theme.dart';
import 'services/api_service.dart';
import 'screens/splash_login_screen.dart';
import 'screens/student_home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppThemeController.init();
  await AppLanguageController.init();
  runApp(const TutorSetuStudentApp());
}

class TutorSetuStudentApp extends StatelessWidget {
  const TutorSetuStudentApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppThemeController.mode,
      builder: (_, themeMode, __) => ValueListenableBuilder<String>(
        valueListenable: AppLanguageController.lang,
        builder: (_, __, ___) => MaterialApp(
          title: 'TutorSetu India - Student & Parent',
          debugShowCheckedModeBanner: false,
          theme: TutorSetuTheme.themeData,
          darkTheme: TutorSetuTheme.darkThemeData,
          themeMode: themeMode,
          home: const _StudentAuthGate(),
        ),
      ),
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
