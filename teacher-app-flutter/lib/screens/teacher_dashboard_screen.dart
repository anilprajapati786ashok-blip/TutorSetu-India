import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import '../widgets/developer_footer.dart';
import 'lead_inbox_screen.dart';
import 'teaching_tools_screen.dart';
import 'manage_batches_live_screen.dart';
import 'earnings_payouts_screen.dart';
import 'availability_and_docs_screen.dart';
import 'growth_hub_screen.dart';
import 'teacher_calendar_screen.dart';
import 'teacher_profile_screen.dart';
import 'teacher_content_studio_screen.dart';
import 'ai_studio_screen.dart';
import 'teacher_premium_catalog_screen.dart';

class TeacherDashboardScreen extends StatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final tabs = [
      _TeacherOverviewTab(onSwitchTab: (i) => setState(() => _index = i)),
      const LeadInboxScreen(),
      const ManageBatchesLiveScreen(),
      const AiStudioScreen(),
      const TeacherProfileScreen(),
    ];

    return ValueListenableBuilder<String>(
      valueListenable: AppLanguageController.lang,
      builder: (_, __, ___) => ResponsiveWebContainer(
        allowWideGrid: true,
        child: Scaffold(
          body: tabs[_index],
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            indicatorColor: TutorSetuTeacherTheme.saffronOrange.withValues(alpha: 0.16),
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.home_outlined),
                selectedIcon: const Icon(Icons.home, color: TutorSetuTeacherTheme.saffronOrange),
                label: AppLanguageController.t('Home', 'होम'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.inbox_outlined),
                selectedIcon: const Icon(Icons.inbox, color: TutorSetuTeacherTheme.saffronOrange),
                label: AppLanguageController.t('Leads', 'लीड्स'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.live_tv_outlined),
                selectedIcon: const Icon(Icons.live_tv, color: TutorSetuTeacherTheme.saffronOrange),
                label: AppLanguageController.t('Classes', 'क्लास'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.auto_awesome_outlined),
                selectedIcon: const Icon(Icons.auto_awesome, color: TutorSetuTeacherTheme.saffronOrange),
                label: AppLanguageController.t('Studio', 'स्टूडियो'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.person_outline),
                selectedIcon: const Icon(Icons.person, color: TutorSetuTeacherTheme.saffronOrange),
                label: AppLanguageController.t('Profile', 'प्रोफ़ाइल'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TeacherOverviewTab extends StatefulWidget {
  final ValueChanged<int> onSwitchTab;
  const _TeacherOverviewTab({required this.onSwitchTab});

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
    'isAvailable': true,
    'verificationStatus': 'Draft',
    'city': 'India',
  };
  List<dynamic> _batches = [];
  List<dynamic> _notifications = [];
  int _unreadNotifs = 0;
  bool _loading = true;
  final PageController _promoCtrl = PageController();

  @override
  void initState() {
    super.initState();
    _fetchDashboard();
  }

  @override
  void dispose() {
    _promoCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchDashboard() async {
    setState(() => _loading = true);
    final res = await Future.wait([
      TeacherApiService.getDashboard(),
      TeacherApiService.getMyBatches(),
      TeacherApiService.getNotifications(),
    ]);
    if (mounted) {
      final notifData = res[2] as Map<String, dynamic>;
      setState(() {
        _dashboard = res[0] as Map<String, dynamic>;
        _batches = res[1] as List<dynamic>;
        _notifications = (notifData['items'] as List?) ?? [];
        _unreadNotifs = ((notifData['unreadCount'] ?? 0) as num).toInt();
        _loading = false;
      });
    }
  }

  Future<void> _openNotificationsSheet(int leadsCount) async {
    if (_unreadNotifs > 0) {
      setState(() => _unreadNotifs = 0);
      TeacherApiService.markNotificationsRead();
    }
    final latest = await TeacherApiService.getNotifications();
    if (mounted) {
      setState(() => _notifications = (latest['items'] as List?) ?? _notifications);
    }
    if (!mounted) return;
    final t = AppLanguageController.t;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        maxChildSize: 0.9,
        builder: (_, ctrl) => Column(
          children: [
            const SizedBox(height: 10),
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[400], borderRadius: BorderRadius.circular(2))),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  const Icon(Icons.notifications_active_rounded, color: TutorSetuTeacherTheme.saffronOrange),
                  const SizedBox(width: 8),
                  Expanded(child: Text(t('Notifications & Alerts', 'सूचनाएं और अलर्ट'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                  if (leadsCount > 0)
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        widget.onSwitchTab(1);
                      },
                      child: Text('$leadsCount Leads →'),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _notifications.isEmpty
                  ? Center(child: Text(t('No notifications yet.', 'अभी कोई सूचना नहीं है।')))
                  : ListView.separated(
                      controller: ctrl,
                      padding: const EdgeInsets.all(14),
                      itemCount: _notifications.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final n = _notifications[i] as Map<String, dynamic>;
                        final type = (n['type'] ?? 'system').toString().toLowerCase();
                        IconData icon = Icons.notifications_rounded;
                        Color col = TutorSetuTeacherTheme.navyBlue;
                        if (type == 'payment') {
                          icon = Icons.verified_rounded;
                          col = Colors.green;
                        } else if (type == 'offer') {
                          icon = Icons.local_offer_rounded;
                          col = TutorSetuTeacherTheme.saffronOrange;
                        } else if (type == 'news') {
                          icon = Icons.newspaper_rounded;
                          col = const Color(0xFF1652E6);
                        }
                        return Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.grey.withValues(alpha: 0.2))),
                          child: ListTile(
                            leading: CircleAvatar(backgroundColor: col.withValues(alpha: 0.12), child: Icon(icon, color: col, size: 20)),
                            title: Text((n['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 3),
                                Text((n['message'] ?? '').toString(), style: const TextStyle(fontSize: 12.5)),
                                if (n['createdAt'] != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(n['createdAt'].toString().split('T').first, style: TextStyle(fontSize: 10.5, color: Colors.grey[600])),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLanguageController.t;
    final isDark = AppThemeController.isDark;
    final String verification = (_dashboard['verificationStatus'] ?? 'Draft').toString();
    final int newLeads = ((_dashboard['newLeadsCount'] ?? 0) as num).toInt();
    final int pendingDemos = ((_dashboard['pendingDemos'] ?? 0) as num).toInt();
    final int activeStudents = ((_dashboard['activeStudents'] ?? 0) as num).toInt();
    final double monthlyEarnings = ((_dashboard['totalNetEarnings'] ?? 0) as num).toDouble();
    final double walletBalance = ((_dashboard['walletBalance'] ?? 0) as num).toDouble();
    final String city = (_dashboard['city'] ?? 'India').toString();
    final int notifCount = _unreadNotifs > 0 ? _unreadNotifs : (newLeads + pendingDemos);

    final categories = [
      {
        'title': t('Premium Batch / Course', 'प्रीमियम बैच / कोर्स'),
        'sub': t('All Exams', 'सभी परीक्षाएं'),
        'icon': Icons.workspace_premium_rounded,
        'color': const Color(0xFF1652E6),
        'onTap': () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherPremiumCatalogScreen(initialTab: 0))),
      },
      {
        'title': t('Premium Test Series', 'प्रीमियम टेस्ट सीरीज'),
        'sub': t('Mock • PYQ', 'मॉक • PYQ'),
        'icon': Icons.quiz_rounded,
        'color': TutorSetuTeacherTheme.saffronOrange,
        'onTap': () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherPremiumCatalogScreen(initialTab: 1))),
      },
      {
        'title': t('Student Leads', 'छात्र लीड्स'),
        'sub': '$newLeads ${t('new', 'नए')}',
        'icon': Icons.people_alt_rounded,
        'color': const Color(0xFF14A44D),
        'onTap': () => widget.onSwitchTab(1),
      },
      {
        'title': t('My Tuition', 'मेरा ट्यूशन'),
        'sub': t('1-on-1', '1-ऑन-1'),
        'icon': Icons.school_rounded,
        'color': const Color(0xFF0B2D7A),
        'onTap': () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TeachingToolsScreen())),
      },
      {
        'title': t('My Batch', 'मेरा बैच'),
        'sub': t('Private', 'निजी'),
        'icon': Icons.layers_rounded,
        'color': const Color(0xFF7C3AED),
        'onTap': () => widget.onSwitchTab(2),
      },
      {
        'title': t('Live Studio', 'लाइव स्टूडियो'),
        'sub': t('Whiteboard', 'व्हाइटबोर्ड'),
        'icon': Icons.podcasts_rounded,
        'color': Colors.redAccent,
        'onTap': () => widget.onSwitchTab(2),
      },
      {
        'title': t('PDF Book / Notes', 'PDF बुक / नोट्स'),
        'sub': t('NCERT + PDF', 'NCERT + PDF'),
        'icon': Icons.menu_book_rounded,
        'color': Colors.teal,
        'onTap': () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherContentStudioScreen(initialTab: 0))),
      },
      {
        'title': t('Earnings & Payouts', 'कमाई और पेआउट'),
        'sub': '₹${monthlyEarnings.toStringAsFixed(0)}',
        'icon': Icons.account_balance_wallet_rounded,
        'color': const Color(0xFF15803D),
        'onTap': () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EarningsPayoutsScreen())).then((_) => _fetchDashboard()),
      },
      {
        'title': t('Create Notes / Slide', 'नोट्स / स्लाइड बनाएं'),
        'sub': t('16:9 AI Maker', '16:9 AI मेकर'),
        'icon': Icons.auto_awesome,
        'color': TutorSetuTeacherTheme.saffronOrange,
        'onTap': () => widget.onSwitchTab(3),
      },
      {
        'title': t('Join Us / My Channel', 'कम्युनिटी / चैनल'),
        'sub': t('Community', 'ग्रोथ हब'),
        'icon': Icons.trending_up_rounded,
        'color': const Color(0xFF1652E6),
        'onTap': () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GrowthHubScreen())),
      },
    ];

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _fetchDashboard,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // Top Navy Rounded Header
            Container(
              padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 12, 16, 18),
              decoration: const BoxDecoration(
                color: Color(0xFF0B2D7A),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset('assets/images/logo.jpeg', height: 34, width: 34, fit: BoxFit.cover),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          children: [
                            const Text('TutorSetu India', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(color: Colors.amber, borderRadius: BorderRadius.circular(6)),
                              child: Text(t('Teacher App', 'शिक्षक ऐप'), style: const TextStyle(color: Color(0xFF0B2D7A), fontSize: 10, fontWeight: FontWeight.w900)),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: AppLanguageController.toggle,
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(16)),
                          child: Text(AppLanguageController.isHindi ? 'हिं/EN' : 'EN/हिं', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _openNotificationsSheet(newLeads),
                        icon: Badge(
                          isLabelVisible: notifCount > 0,
                          label: Text('$notifCount'),
                          child: const Icon(Icons.notifications_outlined, color: Colors.white, size: 21),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: AppThemeController.toggle,
                        icon: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: Colors.amberAccent, size: 21),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.location_on, size: 13, color: TutorSetuTeacherTheme.saffronOrange),
                      const SizedBox(width: 4),
                      Text('$city • ${t('10 km radius', '10 किमी दायरा')}', style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
                      const Spacer(),
                      Text((_dashboard['fullName'] ?? '').toString(), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Stats Summary Card
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _statCol(t('Monthly Earnings', 'मासिक कमाई'), '₹${monthlyEarnings.toStringAsFixed(0)}'),
                        InkWell(
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EarningsPayoutsScreen())).then((_) => _fetchDashboard()),
                          child: _statCol(t('Lead Wallet (+ Add)', 'वॉलेट (+ जोड़ें)'), '₹${walletBalance.toStringAsFixed(0)}'),
                        ),
                        _statCol(t('Active Students', 'सक्रिय छात्र'), '$activeStudents'),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_loading) const LinearProgressIndicator(minHeight: 2),

                  // Verification Banner if not verified
                  if (verification != 'Verified')
                    Card(
                      color: const Color(0xFFFFF4E5),
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        leading: const Icon(Icons.verified_user_outlined, color: TutorSetuTeacherTheme.saffronOrange),
                        title: Text('${t('Verification Required', 'सत्यापन आवश्यक')}: $verification', style: const TextStyle(fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue, fontSize: 13.5)),
                        subtitle: Text(t('Upload Govt ID & Qualification Certificate to unlock leads & batches.', 'लीड्स और बैच शुरू करने के लिए दस्तावेज़ अपलोड करें।'), style: const TextStyle(fontSize: 11.5, color: TutorSetuTeacherTheme.textDark)),
                        trailing: ElevatedButton(
                          style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AvailabilityAndDocsScreen())).then((_) => _fetchDashboard()),
                          child: Text(t('Verify', 'सत्यापित करें'), style: const TextStyle(fontSize: 11.5)),
                        ),
                      ),
                    ),

                  // Swipeable Promo Banner
                  SizedBox(
                    height: 92,
                    child: PageView(
                      controller: _promoCtrl,
                      children: [
                        InkWell(
                          onTap: () => widget.onSwitchTab(1),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [Color(0xFFFF6B00), Color(0xFFE04D00)]),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(t('ZERO COMMISSION LEADS', 'ज़ीरो कमीशन लीड्स'), style: const TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w800)),
                                      const SizedBox(height: 3),
                                      Text(t('ZERO COMMISSION — View Student Leads →', 'ज़ीरो कमीशन — छात्र लीड्स देखें →'), style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.arrow_forward_ios, color: Colors.white, size: 18),
                              ],
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () => widget.onSwitchTab(3),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [Color(0xFF0B2D7A), Color(0xFF1652E6)]),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Text('GEMINI AI STUDIO', style: TextStyle(color: Colors.amberAccent, fontSize: 10.5, fontWeight: FontWeight.w800)),
                                      const SizedBox(height: 3),
                                      Text(t('Create Bilingual MCQ Slides & Notes →', 'द्विभाषी MCQ स्लाइड और नोट्स बनाएं →'), style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.auto_awesome, color: Colors.amberAccent, size: 22),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Teacher Categories 2x2 Grid
                  Text(t('Teacher Categories', 'शिक्षक श्रेणियाँ'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 10),
                  GridView.builder(
                    itemCount: categories.length,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 2.05,
                    ),
                    itemBuilder: (_, i) {
                      final c = categories[i];
                      final color = c['color'] as Color;
                      return InkWell(
                        onTap: c['onTap'] as VoidCallback,
                        borderRadius: BorderRadius.circular(14),
                        child: Card(
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: color.withValues(alpha: 0.14),
                                  child: Icon(c['icon'] as IconData, color: color, size: 19),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(c['title'] as String, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11.8), maxLines: 1, overflow: TextOverflow.ellipsis),
                                      Text(c['sub'] as String, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color), maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),

                  // Today's Schedule Section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(t("Today's Schedule", 'आज का शेड्यूल'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                      TextButton(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherCalendarScreen())),
                        child: Text(t('Full Calendar', 'पूरा कैलेंडर')),
                      ),
                    ],
                  ),
                  if (_batches.isEmpty)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.event_available, color: TutorSetuTeacherTheme.saffronOrange),
                        title: Text(t('No live batches scheduled yet', 'अभी कोई लाइव बैच शेड्यूल नहीं है')),
                        subtitle: Text(t('Tap Classes tab to create a batch or start an instant live session.', 'बैच या लाइव क्लास शुरू करने के लिए क्लास टैब पर जाएं।'), style: const TextStyle(fontSize: 12)),
                        trailing: ElevatedButton(
                          onPressed: () => widget.onSwitchTab(2),
                          child: Text(t('Start Live', 'लाइव शुरू'), style: const TextStyle(fontSize: 12)),
                        ),
                      ),
                    )
                  else
                    ..._batches.take(3).map((b) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: TutorSetuTeacherTheme.orangeLight,
                              child: Icon(Icons.podcasts, color: TutorSetuTeacherTheme.saffronOrange),
                            ),
                            title: Text((b['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                            subtitle: Text('${b['subject']} • ${b['scheduleText'] ?? 'Scheduled'}', style: const TextStyle(fontSize: 11.5)),
                            trailing: ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.saffronOrange, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
                              onPressed: () => widget.onSwitchTab(2),
                              child: Text(t('Start Live', 'लाइव शुरू'), style: const TextStyle(fontSize: 11.5)),
                            ),
                          ),
                        )),
                  const DeveloperFooter(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statCol(String label, String val) {
    return Column(
      children: [
        Text(val, style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w900)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10.5)),
      ],
    );
  }
}
