import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class TeacherPolicyPagesScreen extends StatelessWidget {
  final int initialTab;
  const TeacherPolicyPagesScreen({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: DefaultTabController(
        length: 4,
        initialIndex: initialTab,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Educator Terms & Policies'),
            bottom: const TabBar(
              isScrollable: true,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              indicatorColor: TutorSetuTeacherTheme.saffronOrange,
              tabs: [
                Tab(text: 'Terms & Conditions'),
                Tab(text: 'Privacy Policy'),
                Tab(text: '14-Day Replacement'),
                Tab(text: 'Refund & Payouts'),
              ],
            ),
          ),
          body: const TabBarView(
            children: [
              _TeacherPolicyBody(
                title: 'Educator Terms & Code of Conduct',
                items: [
                  'All tutors must submit valid Govt ID, Qualification, and Background documents for verification.',
                  'Maintain professional conduct, punctuality, and minor-safety standards during all home and online sessions.',
                  'Direct fee solicitation outside TutorSetu violates platform terms and may lead to suspension.',
                ],
              ),
              _TeacherPolicyBody(
                title: 'Educator Privacy & Locality Protection',
                items: [
                  'Your exact home address and personal phone number remain hidden until a demo/tuition is confirmed.',
                  'Verification documents are encrypted and reviewed only by authorized TutorSetu Document Reviewers.',
                ],
              ),
              _TeacherPolicyBody(
                title: '14-Day Replacement Guarantee Terms',
                items: [
                  'Students have a 14-day replacement window if schedule or pedagogy alignment does not fit.',
                  'Completed classes before replacement are settled pro-rata to your Tutor Wallet.',
                ],
              ),
              _TeacherPolicyBody(
                title: 'Commission, Payouts & Refund Policy',
                items: [
                  'Platform commission (5–15%, default 10%) is deducted transparently at fee settlement.',
                  'Payouts to your verified UPI/bank account are settled within 24–48 business hours after Admin approval.',
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TeacherPolicyBody extends StatelessWidget {
  final String title;
  final List<String> items;
  const _TeacherPolicyBody({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(gradient: TutorSetuTeacherTheme.heroGradient, borderRadius: BorderRadius.circular(14)),
          child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 12),
        ...items.map((txt) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.check_circle_outline, color: TutorSetuTeacherTheme.saffronOrange, size: 20),
                    const SizedBox(width: 10),
                    Expanded(child: Text(txt, style: const TextStyle(fontSize: 13.5, height: 1.4))),
                  ],
                ),
              ),
            )),
      ],
    );
  }
}
