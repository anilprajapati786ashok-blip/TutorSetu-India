import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_theme.dart';

/// Paste your LinkedIn profile URL here when ready (e.g. 'https://www.linkedin.com/in/anil-prajapati').
const String developerLinkedInUrl = '';

class DeveloperFooter extends StatelessWidget {
  final EdgeInsetsGeometry padding;

  const DeveloperFooter({
    super.key,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
  });

  Future<void> _open(String url) async {
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      margin: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: TutorSetuTeacherTheme.navyBlue.withValues(alpha: 0.1))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Developed by Anil Prajapati (anilprajapati786ashok@gmail.com • 7307173589)',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: TutorSetuTeacherTheme.navyBlue,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Mobile App & Full-Stack Web Developer • Want an app or website? Contact me',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              color: TutorSetuTeacherTheme.textMuted,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              _ActionPill(
                icon: Icons.email_outlined,
                label: 'Email',
                color: TutorSetuTeacherTheme.navyBlue,
                onTap: () => _open('mailto:anilprajapati786ashok@gmail.com'),
              ),
              _ActionPill(
                icon: Icons.call_outlined,
                label: 'Call',
                color: TutorSetuTeacherTheme.saffronOrange,
                onTap: () => _open('tel:+917307173589'),
              ),
              _ActionPill(
                icon: Icons.chat_outlined,
                label: 'WhatsApp',
                color: TutorSetuTeacherTheme.successGreen,
                onTap: () => _open('https://wa.me/917307173589'),
              ),
              if (developerLinkedInUrl.isNotEmpty)
                _ActionPill(
                  icon: Icons.work_outline,
                  label: 'LinkedIn',
                  color: const Color(0xFF0A66C2),
                  onTap: () => _open(developerLinkedInUrl),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
