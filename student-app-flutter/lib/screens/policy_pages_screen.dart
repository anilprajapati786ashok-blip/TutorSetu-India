import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class PolicyPagesScreen extends StatelessWidget {
  final int initialTab;
  const PolicyPagesScreen({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: DefaultTabController(
        length: 4,
        initialIndex: initialTab,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Trust, Safety & Policies'),
            bottom: const TabBar(
              isScrollable: true,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              indicatorColor: TutorSetuTheme.saffronOrange,
              tabs: [
                Tab(text: 'Terms & Conditions'),
                Tab(text: 'Privacy Policy'),
                Tab(text: '14-Day Replacement'),
                Tab(text: 'Refund & Cancellation'),
              ],
            ),
          ),
          body: const TabBarView(
            children: [
              _PolicyView(
                icon: Icons.gavel_rounded,
                title: 'TutorSetu India — Terms & Conditions',
                updated: 'Effective: December 2026',
                sections: [
                  _PolicySection(
                    '1. Platform Role & Verified Educators',
                    'TutorSetu India connects students and parents with verified home and online tutors. All educators undergo Mobile, Government ID (Aadhaar/PAN), Qualification, and Background checks before receiving the Verified Badge.',
                  ),
                  _PolicySection(
                    '2. Minor Safety & Guardian Consent',
                    'Students under 18 years of age must register with Parent/Guardian consent and a valid guardian mobile number. Parents can monitor attendance, monthly progress reports, and chat communications from the Parent Dashboard.',
                  ),
                  _PolicySection(
                    '3. Code of Conduct',
                    'Harassment, off-platform fee solicitation, or sharing unverified contact details before tuition confirmation is strictly prohibited. Users can report or block any contact directly from the chat screen.',
                  ),
                ],
              ),
              _PolicyView(
                icon: Icons.privacy_tip_rounded,
                title: 'Privacy & Data Protection Policy',
                updated: 'Compliant with Indian DPDP Act',
                sections: [
                  _PolicySection(
                    '1. Locality-Only Location Privacy',
                    'Exact residential home addresses of both students and tutors are NEVER shown on public search or the Nearby Tutor Map. Only approximate locality zones (~1.2 km radius) are displayed until a tuition is confirmed.',
                  ),
                  _PolicySection(
                    '2. Document Security',
                    'Teacher Aadhaar, PAN, and degree certificates uploaded to TutorSetu are stored securely and accessed solely by authorized Document Reviewers for verification.',
                  ),
                  _PolicySection(
                    '3. Chat & Safety Logs',
                    'In-app Parent–Teacher messages and safety reports are encrypted in transit and retained for dispute resolution and minor safety compliance.',
                  ),
                ],
              ),
              _PolicyView(
                icon: Icons.swap_horiz_rounded,
                title: '14-Day Free Tutor Replacement Guarantee',
                updated: 'Zero Extra Cost Promise',
                sections: [
                  _PolicySection(
                    '1. Eligibility Window',
                    'Every confirmed 1-on-1 monthly tuition includes a 14-day replacement guarantee from the tuition start date.',
                  ),
                  _PolicySection(
                    '2. Instant Shortlist & Switch',
                    'If teaching style, schedule, or subject alignment does not fit, raise a replacement request from the Parent Dashboard. Our operations team assigns a matched backup tutor within 24–48 hours at zero extra charge.',
                  ),
                  _PolicySection(
                    '3. Pro-Rata Fee Carryover',
                    'Remaining classes from your paid monthly tuition cycle are seamlessly transferred to the replacement tutor.',
                  ),
                ],
              ),
              _PolicyView(
                icon: Icons.currency_rupee_rounded,
                title: 'Refund & Cancellation Policy',
                updated: 'Transparent Fee Protection',
                sections: [
                  _PolicySection(
                    '1. Free Demo Bookings',
                    'Demo classes are free of charge and may be cancelled or rescheduled up to 2 hours before the scheduled slot.',
                  ),
                  _PolicySection(
                    '2. Monthly Tuition & Batch Refunds',
                    'If a replacement tutor cannot be arranged within 72 hours of a valid replacement request during the 14-day window, unused session fees are refunded to the original payment source within 5–7 business days.',
                  ),
                  _PolicySection(
                    '3. Study Materials & Subscriptions',
                    'Digital study materials once unlocked/downloaded are non-refundable. Platform subscriptions can be cancelled anytime before the next billing cycle.',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PolicySection {
  final String heading;
  final String body;
  const _PolicySection(this.heading, this.body);
}

class _PolicyView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String updated;
  final List<_PolicySection> sections;

  const _PolicyView({
    required this.icon,
    required this.title,
    required this.updated,
    required this.sections,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: TutorSetuTheme.heroGradient,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Icon(icon, color: TutorSetuTheme.saffronOrange, size: 36),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(updated, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ...sections.map(
          (s) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: TutorSetuTheme.softShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.heading, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue)),
                const SizedBox(height: 6),
                Text(s.body, style: const TextStyle(fontSize: 13.5, color: TutorSetuTheme.textDark, height: 1.45)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
