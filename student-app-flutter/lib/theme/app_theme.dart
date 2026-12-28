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

class AppLang {
  static ValueNotifier<String> get current => AppLanguageController.lang;
  static bool get isHindi => AppLanguageController.isHindi;
  static Future<void> toggle() => AppLanguageController.toggle();
  static String t(String en, String hi) => AppLanguageController.t(en, hi);
}

class TutorSetuTheme {
  // Brand Colors extracted from TutorSetu India Logo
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

  static const LinearGradient saffronGradient = LinearGradient(
    colors: [saffronOrange, Color(0xFFFF8F38)],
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
        centerTitle: false,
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
        centerTitle: false,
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

/// Centers content in a clean mobile-width (480px) or responsive wide (up to 1080px) shell
/// so Flutter Web views never look stretched on desktop browsers.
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
          color: TutorSetuTheme.desktopBackdrop,
          alignment: Alignment.topCenter,
          child: Container(
            width: maxW,
            decoration: BoxDecoration(
              color: TutorSetuTheme.iceBackground,
              boxShadow: [
                BoxShadow(
                  color: TutorSetuTheme.navyBlue.withValues(alpha: 0.08),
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

class TutorAvatar extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final double radius;

  const TutorAvatar({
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
    final resolved = ApiService.resolveMediaUrl(photoUrl);
    final initialsWidget = Text(
      _initials,
      style: TextStyle(
        color: TutorSetuTheme.navyBlue,
        fontWeight: FontWeight.w800,
        fontSize: radius * 0.68,
      ),
    );
    return CircleAvatar(
      radius: radius,
      backgroundColor: TutorSetuTheme.navyBlue.withValues(alpha: 0.12),
      child: resolved.isEmpty
          ? initialsWidget
          : ClipOval(
              child: Image.network(
                resolved,
                width: radius * 2,
                height: radius * 2,
                fit: BoxFit.cover,
                errorBuilder: (_, err, ___) {
                  debugPrint('TutorAvatar load failed ($resolved): $err');
                  return initialsWidget;
                },
              ),
            ),
    );
  }
}

class VerifiedTrustBadge extends StatelessWidget {
  final String label;
  final Color color;

  const VerifiedTrustBadge({
    super.key,
    this.label = 'Verified',
    this.color = TutorSetuTheme.successGreen,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.verified_rounded, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }
}

class ShimmerListPlaceholder extends StatelessWidget {
  final int count;
  const ShimmerListPlaceholder({super.key, this.count = 3});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(
        count,
        (index) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: TutorSetuTheme.softShadow,
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: Colors.grey.shade200, shape: BoxShape.circle),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(height: 14, width: 150, decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(6))),
                    const SizedBox(height: 8),
                    Container(height: 11, width: 220, decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(6))),
                    const SizedBox(height: 8),
                    Container(height: 11, width: 110, decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(6))),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class EmptyStateIllustration extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyStateIllustration({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: TutorSetuTheme.orangeLight,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 46, color: TutorSetuTheme.saffronOrange),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: TutorSetuTheme.textMuted),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 14),
              ElevatedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

String? resolveVideoThumbnailUrl(String? customThumb, String? videoUrl) {
  final custom = (customThumb ?? '').trim();
  if (custom.isNotEmpty) return ApiService.resolveMediaUrl(custom);
  final vid = (videoUrl ?? '').trim();
  if (vid.isEmpty) return null;
  final m = RegExp(r'(?:youtu\.be/|youtube\.com/(?:watch\?(?:.*&)?v=|live/|shorts/|embed/))([A-Za-z0-9_-]{11})').firstMatch(vid);
  if (m != null && m.groupCount >= 1) {
    return 'https://img.youtube.com/vi/${m.group(1)!}/hqdefault.jpg';
  }
  return null;
}

class TutorSetuThumbBox extends StatelessWidget {
  final String? customThumb;
  final String? videoUrl;
  final double width;
  final double height;
  final IconData fallbackIcon;
  final String? badgeText;
  final bool showPlayOverlay;

  const TutorSetuThumbBox({
    super.key,
    this.customThumb,
    this.videoUrl,
    this.width = 104,
    this.height = 60,
    this.fallbackIcon = Icons.play_circle_fill_rounded,
    this.badgeText,
    this.showPlayOverlay = true,
  });

  @override
  Widget build(BuildContext context) {
    final url = resolveVideoThumbnailUrl(customThumb, videoUrl);
    final fallback = Container(
      width: width,
      height: height,
      decoration: const BoxDecoration(gradient: TutorSetuTheme.heroGradient),
      child: Center(child: Icon(fallbackIcon, color: Colors.white, size: height * 0.44)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (url != null && url.isNotEmpty)
              Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback)
            else
              fallback,
            if (showPlayOverlay)
              const Center(
                child: CircleAvatar(
                  radius: 14,
                  backgroundColor: Colors.black54,
                  child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 18),
                ),
              ),
            if (badgeText != null && badgeText!.trim().isNotEmpty)
              Positioned(
                right: 4,
                bottom: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.72), borderRadius: BorderRadius.circular(4)),
                  child: Text(badgeText!, style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w700)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
