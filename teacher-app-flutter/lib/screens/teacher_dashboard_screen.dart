import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import 'lead_inbox_screen.dart';
import 'teaching_tools_screen.dart';
import 'manage_batches_live_screen.dart';
import 'earnings_payouts_screen.dart';
import 'availability_and_docs_screen.dart';
import 'growth_hub_screen.dart';
import 'teacher_calendar_screen.dart';
import 'teacher_chat_screen.dart';
import 'teacher_policy_pages_screen.dart';
import 'teacher_profile_screen.dart';
import 'teacher_content_studio_screen.dart';
import 'ai_studio_screen.dart';
import '../widgets/developer_footer.dart';

class TeacherDashboardScreen extends StatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  int _index = 0;

  final List<Widget> _tabs = const [
    _TeacherOverviewTab(),
    LeadInboxScreen(),
    TeachingToolsScreen(),
    ManageBatchesLiveScreen(),
    EarningsPayoutsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: Scaffold(
        body: _tabs[_index],
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          indicatorColor: TutorSetuTeacherTheme.orangeLight,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard, color: TutorSetuTeacherTheme.saffronOrange),
              label: 'Overview',
            ),
            NavigationDestination(
              icon: Icon(Icons.inbox_outlined),
              selectedIcon: Icon(Icons.inbox, color: TutorSetuTeacherTheme.saffronOrange),
              label: 'Leads',
            ),
            NavigationDestination(
              icon: Icon(Icons.school_outlined),
              selectedIcon: Icon(Icons.school, color: TutorSetuTeacherTheme.saffronOrange),
              label: 'Tools',
            ),
            NavigationDestination(
              icon: Icon(Icons.live_tv_outlined),
              selectedIcon: Icon(Icons.live_tv, color: TutorSetuTeacherTheme.saffronOrange),
              label: 'Live Batches',
            ),
            NavigationDestination(
              icon: Icon(Icons.account_balance_wallet_outlined),
              selectedIcon: Icon(Icons.account_balance_wallet, color: TutorSetuTeacherTheme.saffronOrange),
              label: 'Earnings',
            ),
          ],
        ),
      ),
    );
  }
}

class _TeacherOverviewTab extends StatefulWidget {
  const _TeacherOverviewTab();

  @override
  State<_TeacherOverviewTab> createState() => _TeacherOverviewTabState();
}

class _TeacherOverviewTabState extends State<_TeacherOverviewTab> {
  Map<String, dynamic> _dashboard = {
    'fullName': 'Teacher Partner',
    'ratingAvg': 0.0,
    'totalReviews': 0,
    'activeStudents': 0,
    'newLeadsCount': 0,
    'pendingDemos': 0,
    'totalNetEarnings': 0.0,
    'walletBalance': 0.0,
    'isPausedForLeads': false,
    'verificationStatus': 'Draft',
    'subscriptionTier': 'Free',
    'badges': {'mobileVerified': true, 'idVerified': false, 'qualificationVerified': false, 'backgroundVerified': false},
  };

  @override
  void initState() {
    super.initState();
    _fetchDashboard();
  }

  Future<void> _fetchDashboard() async {
    try {
      final data = await TeacherApiService.getDashboard();
      if (mounted) setState(() => _dashboard = data);
    } catch (_) {}
  }

  Future<void> _togglePause(bool val) async {
    setState(() => _dashboard['isPausedForLeads'] = val);
    await TeacherApiService.togglePauseLeads(val);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(val ? 'New student lead matching paused.' : 'New student leads resumed!')),
      );
    }
  }

  int _countVerifiedBadges() {
    final b = _dashboard['badges'];
    if (b is Map) {
      int c = 0;
      if (b['mobileVerified'] == true) c++;
      if (b['idVerified'] == true) c++;
      if (b['qualificationVerified'] == true) c++;
      if (b['backgroundVerified'] == true) c++;
      return c;
    }
    return 4;
  }

  void _shareProfile() {
    final name = (_dashboard['fullName'] ?? 'TutorSetu Educator').toString();
    Clipboard.setData(ClipboardData(text: 'Learn with $name on TutorSetu India! Book a Free Demo or join Live Batches: https://tutorsetu.in/tutors'));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Shareable Teacher Profile link copied to clipboard!')));
  }

  @override
  Widget build(BuildContext context) {
    final bool isPaused = _dashboard['isPausedForLeads'] == true;
    final String verificationStatus = (_dashboard['verificationStatus'] ?? 'Draft').toString();
    final bool isVerified = verificationStatus == 'Verified';
    final String name = (_dashboard['fullName'] ?? 'Teacher').toString();
    final double rating = (_dashboard['ratingAvg'] as num?)?.toDouble() ?? 0.0;
    final int students = ((_dashboard['activeStudents'] ?? _dashboard['activeStudentsCount'] ?? 0) as num).toInt();
    final int enquiries = ((_dashboard['newLeadsCount'] ?? 0) as num).toInt();
    final int demos = ((_dashboard['pendingDemos'] ?? 0) as num).toInt();
    final double netEarnings = ((_dashboard['totalNetEarnings'] ?? _dashboard['walletBalance'] ?? 0) as num).toDouble();
    final int verifiedCount = _countVerifiedBadges();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset('assets/images/logo.jpeg', height: 30, width: 30, fit: BoxFit.cover),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text('TutorSetu Teacher Hub', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17), overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Share Teacher Profile',
            onPressed: _shareProfile,
          ),
          IconButton(
            icon: const Icon(Icons.calendar_month_outlined),
            tooltip: 'Schedule Calendar',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherCalendarScreen())),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10, left: 4),
            child: GestureDetector(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherProfileScreen())).then((_) => _fetchDashboard()),
              child: Tooltip(
                message: 'Teacher Profile & Settings',
                child: TeacherAvatar(name: name, photoUrl: _dashboard['profilePhotoUrl']?.toString(), radius: 17),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchDashboard,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!isVerified) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF4E5),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: TutorSetuTeacherTheme.saffronOrange, width: 1.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.verified_user_outlined, color: TutorSetuTeacherTheme.saffronOrange),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            verificationStatus == 'Draft'
                                ? 'Verification Required — Action Needed'
                                : 'Verification Status: $verificationStatus',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: TutorSetuTeacherTheme.navyBlue),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      verificationStatus == 'Draft'
                          ? 'Upload your Govt ID & Qualification Certificate to unlock Accepting Student Leads and Publishing Live Batches.'
                          : 'Your documents are under review by Admin. Accepting Student Leads and Publishing Live Batches will unlock once Verified.',
                      style: const TextStyle(fontSize: 12.5, color: TutorSetuTeacherTheme.textMuted),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.saffronOrange, foregroundColor: Colors.white),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AvailabilityAndDocsScreen())).then((_) => _fetchDashboard()),
                      icon: const Icon(Icons.upload_file, size: 18),
                      label: const Text('Upload Govt ID & Qualification Certificate'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            // Hero Welcome & KPIs Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: TutorSetuTeacherTheme.heroGradient,
                borderRadius: BorderRadius.circular(18),
                boxShadow: TutorSetuTeacherTheme.softShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      TeacherAvatar(name: name, photoUrl: _dashboard['profilePhotoUrl']?.toString(), radius: 24),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Welcome, $name ✓', style: const TextStyle(color: Colors.white, fontSize: 17.5, fontWeight: FontWeight.bold)),
                            Text('${_dashboard['subscriptionTier'] ?? 'Pro'} Partner • $rating ★ Rating', style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildMetricItem('Enquiries', '$enquiries'),
                      _buildMetricItem('Students', '$students'),
                      _buildMetricItem('Demos', '$demos'),
                      _buildMetricItem('Net Earned', '₹${netEarnings.toStringAsFixed(0)}'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 4-Level Verification Progress Bar
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('4-Level Verification Progress', style: TextStyle(fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
                        Text('$verifiedCount / 4 Badges', style: const TextStyle(fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.successGreen, fontSize: 12.5)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: verifiedCount / 4.0,
                        minHeight: 8,
                        backgroundColor: Colors.grey.shade200,
                        valueColor: const AlwaysStoppedAnimation<Color>(TutorSetuTeacherTheme.successGreen),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(child: Text('Mobile • Govt ID • Qualification • Background', style: TextStyle(fontSize: 11.5, color: TutorSetuTeacherTheme.textMuted))),
                        TextButton(
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AvailabilityAndDocsScreen())),
                          child: const Text('Docs & Slots →'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Pause Leads Switch
            Card(
              child: SwitchListTile(
                title: const Text('Temporarily Pause New Student Leads', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Turn on when your schedule is full to stop new matching inquiries'),
                value: isPaused,
                activeThumbColor: TutorSetuTeacherTheme.saffronOrange,
                onChanged: _togglePause,
              ),
            ),
            const SizedBox(height: 8),

            // Quick Actions Grid
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Quick Teaching & Publishing Studio', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: TutorSetuTeacherTheme.navyBlue)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      alignment: WrapAlignment.spaceAround,
                      children: [
                        _buildQuickAction('Publish Notes', Icons.upload_file, () {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherContentStudioScreen(initialTab: 0)));
                        }),
                        _buildQuickAction('Create Test', Icons.quiz_outlined, () {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherContentStudioScreen(initialTab: 1)));
                        }),
                        _buildQuickAction('Comments', Icons.comment_outlined, () {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherContentStudioScreen(initialTab: 2)));
                        }),
                        _buildQuickAction('Schedule', Icons.calendar_month_outlined, () {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherCalendarScreen()));
                        }),
                        _buildQuickAction('Student Chat', Icons.chat_bubble_outline, () {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherChatScreen(studentId: 5, studentName: 'Aarav Gupta (Student)')));
                        }),
                        _buildQuickAction('Policies', Icons.policy_outlined, () {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherPolicyPagesScreen()));
                        }),
                        _buildQuickAction('AI Studio', Icons.auto_awesome, () {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const AiStudioScreen())).then((_) => _fetchDashboard());
                        }),
                        _buildQuickAction('Proofs & Khata', Icons.qr_code_2_outlined, () {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const EarningsPayoutsScreen())).then((_) => _fetchDashboard());
                        }),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),

            // AI Test Series & Notes Studio Card
            Card(
              color: TutorSetuTeacherTheme.navyBlue,
              child: Material(
                color: Colors.transparent,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: TutorSetuTeacherTheme.saffronOrange,
                    child: Icon(Icons.auto_awesome, color: Colors.white),
                  ),
                  title: const Text('AI Test Series & Notes Studio', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
                  subtitle: const Text('Generate Bilingual MCQ Slides, Exam Papers & Chapter Notes with Diagrams', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.white),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AiStudioScreen())).then((_) => _fetchDashboard()),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Teacher Growth Hub Card
            Card(
              child: Material(
                color: Colors.transparent,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: TutorSetuTeacherTheme.orangeLight,
                    child: Icon(Icons.trending_up_rounded, color: TutorSetuTeacherTheme.saffronOrange),
                  ),
                  title: const Text('Teacher Growth Hub & Webinars', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Profile completeness score, free webinars & Certified Educator badge'),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GrowthHubScreen())),
                ),
              ),
            ),
            const DeveloperFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricItem(String label, String value) {
    return Column(
      children: [
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
      ],
    );
  }

  Widget _buildQuickAction(String title, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 84,
        child: Column(
          children: [
            CircleAvatar(
              backgroundColor: TutorSetuTeacherTheme.orangeLight,
              child: Icon(icon, color: TutorSetuTeacherTheme.saffronOrange, size: 20),
            ),
            const SizedBox(height: 6),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: TutorSetuTeacherTheme.navyBlue)),
          ],
        ),
      ),
    );
  }
}
