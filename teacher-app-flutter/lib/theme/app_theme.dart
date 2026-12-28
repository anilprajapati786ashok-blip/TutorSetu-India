import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';

class AppThemeController {
  static final ValueNotifier<ThemeMode> mode = ValueNotifier<ThemeMode>(ThemeMode.light);

  static bool get isDark => mode.value == ThemeMode.dark;

  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('app_theme_mode') ?? 'light';
      mode.value = saved == 'dark' ? ThemeMode.dark : ThemeMode.light;
    } catch (_) {}
  }

  static Future<void> toggle() async {
    mode.value = isDark ? ThemeMode.light : ThemeMode.dark;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('app_theme_mode', isDark ? 'dark' : 'light');
    } catch (_) {}
  }
}

class AppLanguageController {
  static final ValueNotifier<String> lang = ValueNotifier<String>('EN');

  static bool get isHindi => lang.value == 'HI';

  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      lang.value = prefs.getString('app_lang') ?? 'EN';
    } catch (_) {}
  }

  static Future<void> toggle() async {
    lang.value = isHindi ? 'EN' : 'HI';
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('app_lang', lang.value);
    } catch (_) {}
  }

  static String t(String en, String hi) => isHindi ? hi : en;
}

class TutorSetuTeacherTheme {
  static const Color navyBlue = Color(0xFF0A1F5C);
  static const Color navyDark = Color(0xFF06143D);
  static const Color saffronOrange = Color(0xFFFF6B00);
  static const Color orangeLight = Color(0xFFFFF3E8);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color iceBackground = Color(0xFFF4F7FC);
  static const Color desktopBackdrop = Color(0xFFE7EEF9);
  static const Color textDark = Color(0xFF141B2D);
  static const Color textMuted = Color(0xFF5A657D);
  static const Color successGreen = Color(0xFF15803D);

  static const LinearGradient heroGradient = LinearGradient(
    colors: [navyBlue, Color(0xFF15368A)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static List<BoxShadow> get softShadow => [
        BoxShadow(
          color: navyBlue.withValues(alpha: 0.06),
          blurRadius: 14,
          offset: const Offset(0, 6),
        ),
      ];

  static ThemeData get themeData {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: iceBackground,
      colorScheme: ColorScheme.fromSeed(
        seedColor: navyBlue,
        primary: navyBlue,
        secondary: saffronOrange,
        surface: surfaceWhite,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: navyBlue,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: saffronOrange,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceWhite,
        elevation: 1.5,
        shadowColor: navyBlue.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceWhite,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: navyBlue, width: 1.8),
        ),
      ),
    );
  }

  static ThemeData get darkThemeData {
    const darkBg = Color(0xFF111318);
    const darkCard = Color(0xFF1A1D24);
    const darkHeader = Color(0xFF0B2D7A);
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: darkBg,
      colorScheme: ColorScheme.fromSeed(
        brightness: Brightness.dark,
        seedColor: darkHeader,
        primary: const Color(0xFF1652E6),
        secondary: saffronOrange,
        surface: darkCard,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: darkHeader,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: saffronOrange,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      cardTheme: CardThemeData(
        color: darkCard,
        elevation: 1.5,
        shadowColor: Colors.black.withValues(alpha: 0.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF232732),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF2F3545)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: saffronOrange, width: 1.6),
        ),
      ),
    );
  }
}

class ResponsiveWebContainer extends StatelessWidget {
  final Widget child;
  final bool allowWideGrid;

  const ResponsiveWebContainer({
    super.key,
    required this.child,
    this.allowWideGrid = false,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = allowWideGrid
            ? (constraints.maxWidth > 1080 ? 1080.0 : constraints.maxWidth)
            : 480.0;
        if (constraints.maxWidth <= maxW) return child;
        return Container(
          color: TutorSetuTeacherTheme.desktopBackdrop,
          alignment: Alignment.topCenter,
          child: Container(
            width: maxW,
            decoration: BoxDecoration(
              color: TutorSetuTeacherTheme.iceBackground,
              boxShadow: [
                BoxShadow(
                  color: TutorSetuTeacherTheme.navyBlue.withValues(alpha: 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: child,
          ),
        );
      },
    );
  }
}

class TeacherAvatar extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final double radius;

  const TeacherAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.radius = 28,
  });

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'TS';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final resolved = TeacherApiService.resolveFileUrl(photoUrl);
    final initialsWidget = Text(
      _initials,
      style: TextStyle(
        color: TutorSetuTeacherTheme.navyBlue,
        fontWeight: FontWeight.w800,
        fontSize: radius * 0.68,
      ),
    );
    return CircleAvatar(
      radius: radius,
      backgroundColor: TutorSetuTeacherTheme.orangeLight,
      child: resolved.isEmpty
          ? initialsWidget
          : ClipOval(
              child: Image.network(
                resolved,
                width: radius * 2,
                height: radius * 2,
                fit: BoxFit.cover,
                errorBuilder: (_, err, ___) {
                  debugPrint('TeacherAvatar load failed ($resolved): $err');
                  return Center(child: initialsWidget);
                },
              ),
            ),
    );
  }
}
