import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import '../widgets/tutor_profile_card.dart';
import 'tutor_detail_screen.dart';
import 'tutor_compare_screen.dart';
import 'requirement_form_screen.dart';
import 'live_batches_screen.dart';
import 'learning_hub_screen.dart';
import 'parent_dashboard_screen.dart';
import 'nearby_tutors_map_screen.dart';
import 'student_profile_screen.dart';
import 'category_browse_screen.dart';
import 'premium_catalog_explorer_screen.dart';

class StudentHomeScreen extends StatefulWidget {
  const StudentHomeScreen({super.key});

  @override
  State<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends State<StudentHomeScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      _DiscoverTutorsTab(onSwitchTab: (i) => setState(() => _selectedIndex = i)),
      const LiveBatchesScreen(),
      const LearningHubScreen(),
      const RequirementFormScreen(),
      const StudentProfileScreen(),
    ];

    return ValueListenableBuilder<String>(
      valueListenable: AppLanguageController.lang,
      builder: (_, __, ___) => ResponsiveWebContainer(
        allowWideGrid: true,
        child: Scaffold(
          body: pages[_selectedIndex],
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            indicatorColor: TutorSetuTheme.saffronOrange.withValues(alpha: 0.16),
            onDestinationSelected: (i) => setState(() => _selectedIndex = i),
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.home_outlined),
                selectedIcon: const Icon(Icons.home, color: TutorSetuTheme.saffronOrange),
                label: AppLanguageController.t('Home', 'होम'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.live_tv_outlined),
                selectedIcon: const Icon(Icons.live_tv, color: TutorSetuTheme.saffronOrange),
                label: AppLanguageController.t('Batches', 'बैच'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.quiz_outlined),
                selectedIcon: const Icon(Icons.quiz, color: TutorSetuTheme.saffronOrange),
                label: AppLanguageController.t('Tests', 'टेस्ट'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.post_add_outlined),
                selectedIcon: const Icon(Icons.post_add, color: TutorSetuTheme.saffronOrange),
                label: AppLanguageController.t('Post Need', 'ज़रूरत'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.person_outline),
                selectedIcon: const Icon(Icons.person, color: TutorSetuTheme.saffronOrange),
                label: AppLanguageController.t('Profile', 'प्रोफ़ाइल'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DiscoverTutorsTab extends StatefulWidget {
  final ValueChanged<int> onSwitchTab;
  const _DiscoverTutorsTab({required this.onSwitchTab});

  @override
  State<_DiscoverTutorsTab> createState() => _DiscoverTutorsTabState();
}

class _DiscoverTutorsTabState extends State<_DiscoverTutorsTab> {
  final Set<int> _compareIds = {};
  bool _loading = false;
  List<dynamic> _tutors = [];
  List<dynamic> _catalogCategories = [];
  List<dynamic> _liveBatches = [];
  List<dynamic> _notifications = [];
  int _unreadNotifs = 0;
  Map<String, dynamic> _studentProfile = {};

  String _selectedParentCat = 'All';
  String? _selectedSubCat;
  String _selectedMode = 'All';
  final TextEditingController _searchCtrl = TextEditingController();
  final PageController _promoCtrl = PageController();
  int _promoIndex = 0;

  static const List<Map<String, dynamic>> _parentTiles = [
    {'label': 'All', 'hi': 'सभी', 'parent': 'All', 'icon': Icons.apps_rounded},
    {'label': 'Class 1–12', 'hi': 'कक्षा 1–12', 'parent': 'Class 1-12', 'icon': Icons.menu_book_rounded},
    {'label': 'JEE', 'hi': 'जेईई', 'parent': 'JEE', 'icon': Icons.science_rounded},
    {'label': 'NEET', 'hi': 'नीट', 'parent': 'NEET', 'icon': Icons.biotech_rounded},
    {'label': 'UPSC', 'hi': 'यूपीएससी', 'parent': 'UPSC', 'icon': Icons.account_balance_rounded},
    {'label': 'One-Day', 'hi': 'वन-डे', 'parent': 'One-Day Exams', 'icon': Icons.bolt_rounded},
  ];

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _promoCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    final results = await Future.wait([
      ApiService.getCatalogCategories(),
      ApiService.getStudentProfile(),
      ApiService.getActiveBatches(),
      ApiService.getNotifications(),
    ]);
    if (mounted) {
      final notifData = results[3] as Map<String, dynamic>;
      setState(() {
        _catalogCategories = results[0] as List<dynamic>;
        _studentProfile = results[1] as Map<String, dynamic>;
        _liveBatches = results[2] as List<dynamic>;
        _notifications = (notifData['items'] as List?) ?? [];
        _unreadNotifs = ((notifData['unreadCount'] ?? 0) as num).toInt();
      });
    }
    await _fetchTutors();
  }

  Future<void> _openNotificationsSheet() async {
    if (_unreadNotifs > 0) {
      setState(() => _unreadNotifs = 0);
      ApiService.markNotificationsRead();
    }
    final latest = await ApiService.getNotifications();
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
                  const Icon(Icons.notifications_active_rounded, color: TutorSetuTheme.saffronOrange),
                  const SizedBox(width: 8),
                  Text(t('Notifications & Updates', 'सूचनाएं और अपडेट'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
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
                        Color col = TutorSetuTheme.navyBlue;
                        if (type == 'payment') {
                          icon = Icons.verified_rounded;
                          col = Colors.green;
                        } else if (type == 'offer') {
                          icon = Icons.local_offer_rounded;
                          col = TutorSetuTheme.saffronOrange;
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

  Future<void> _fetchTutors() async {
    setState(() => _loading = true);
    try {
      final data = await ApiService.searchTutors(
        subject: _searchCtrl.text.trim().isNotEmpty ? _searchCtrl.text.trim() : null,
        classGrade: _selectedSubCat,
        mode: _selectedMode != 'All' ? _selectedMode : null,
      );
      if (mounted) {
        setState(() => _tutors = _applyClientModeFilter(data));
      }
    } catch (_) {
      if (mounted) setState(() => _tutors = []);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<dynamic> _applyClientModeFilter(List<dynamic> list) {
    if (_selectedMode == 'All') return list;
    return list.where((t) {
      final m = (t['mode'] ?? t['teachingMode'] ?? 'Both').toString().toLowerCase();
      if (_selectedMode == 'Offline') return m.contains('offline') || m.contains('home') || m.contains('both');
      if (_selectedMode == 'Online') return m.contains('online') || m.contains('both');
      return true;
    }).toList();
  }

  void _onCategoryTileTap(String label, String parentKey) {
    if (parentKey == 'All') {
      setState(() {
        _selectedParentCat = 'All';
        _selectedSubCat = null;
        _searchCtrl.clear();
      });
      _fetchTutors();
      return;
    }

    final subs = _catalogCategories
        .where((c) => (c['parentName'] ?? '').toString().toLowerCase() == parentKey.toLowerCase())
        .toList();

    if (subs.length <= 1) {
      final subName = subs.isNotEmpty ? subs.first['subName'].toString() : label;
      setState(() {
        _selectedParentCat = label;
        _selectedSubCat = subName;
      });
      _fetchTutors();
      return;
    }

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Select $label Track', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: subs.map((s) {
                  final subName = (s['subName'] ?? '').toString();
                  final selected = _selectedSubCat == subName;
                  return ChoiceChip(
                    label: Text(subName),
                    selected: selected,
                    selectedColor: TutorSetuTheme.navyBlue,
                    labelStyle: TextStyle(color: selected ? Colors.white : null, fontWeight: FontWeight.w700),
                    onSelected: (_) {
                      Navigator.pop(ctx);
                      setState(() {
                        _selectedParentCat = label;
                        _selectedSubCat = subName;
                      });
                      _fetchTutors();
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
            ],
          ),
        ),
      ),
    );
  }

  void _openSubCategorySheet(String parentTitle, String categoryKey, List<String> subItems, Color accent) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.grey[400], borderRadius: BorderRadius.circular(2))),
                ),
                const SizedBox(height: 14),
                Text(parentTitle, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(
                  AppLanguageController.t('Choose your class or exam track to view batches & test series', 'अपनी कक्षा या परीक्षा चुनें और बैच व टेस्ट सीरीज देखें'),
                  style: const TextStyle(fontSize: 12.5, color: TutorSetuTheme.textMuted),
                ),
                const SizedBox(height: 14),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 2.15,
                  children: subItems.map((sub) {
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CategoryBrowseScreen(title: sub, category: categoryKey, subCategory: sub),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: accent.withValues(alpha: 0.35), width: 1.4),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: accent,
                              child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 17),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(sub, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5), maxLines: 2, overflow: TextOverflow.ellipsis),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openComparisonScreen() {
    if (_compareIds.length < 2) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => TutorCompareScreen(tutorIds: _compareIds.toList())));
  }

  void _showMatchBreakdownDialog(Map<String, dynamic> tutor) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Smart Match: ${tutor['name'] ?? tutor['fullName']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('TutorSetu 30/20/20/10/10/10 Match Formula:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: TutorSetuTheme.saffronOrange)),
            const SizedBox(height: 10),
            _buildScoreRow('Subject & Topic Expertise', '30%', Colors.green.shade700),
            _buildScoreRow('Locality & Travel Distance', '20%', Colors.blue.shade700),
            _buildScoreRow('Schedule & Slot Overlap', '20%', Colors.indigo.shade700),
            _buildScoreRow('Monthly Budget Match', '10%', Colors.orange.shade800),
            _buildScoreRow('Historical Parent Rating', '10%', Colors.purple.shade700),
            _buildScoreRow('Verification Level (4-Badges)', '10%', Colors.teal.shade700),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(context, MaterialPageRoute(builder: (_) => TutorDetailScreen(teacherId: (tutor['id'] ?? tutor['teacherId'] ?? 2) as int)));
            },
            child: const Text('View Profile'),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreRow(String label, String weight, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('• $label', style: const TextStyle(fontSize: 12)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(4)),
            child: Text(weight, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),
          ),
        ],
      ),
    );
  }

  Map<String, dynamic>? _findActiveLiveBatch() {
    for (final b in _liveBatches) {
      if (b is Map && b['isLiveNow'] == true) {
        return Map<String, dynamic>.from(b);
      }
    }
    return _liveBatches.isNotEmpty && _liveBatches.first is Map ? Map<String, dynamic>.from(_liveBatches.first as Map) : null;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppThemeController.isDark;
    final t = AppLanguageController.t;
    final city = (_studentProfile['city'] ?? 'India').toString();
    final studentName = (_studentProfile['fullName'] ?? t('Student', 'छात्र')).toString();
    final studentClass = (_studentProfile['classGrade'] ?? 'Class 10').toString();
    final liveBatch = _findActiveLiveBatch();

    final promos = [
      {
        'badge': t('FREE MOCK', 'मुफ़्त मॉक'),
        'title': t('Weekly All-India Mock Tests & PYQs', 'साप्ताहिक ऑल-इंडिया मॉक टेस्ट और PYQs'),
        'sub': t('Instant scorecard, accuracy % & rank analytics', 'तुरंत स्कोरकार्ड, सटीकता % और रैंक विश्लेषण'),
        'cta': t('Start Free Mock →', 'मुफ़्त मॉक शुरू करें →'),
        'colors': const [Color(0xFF0B2D7A), Color(0xFF1652E6)],
        'action': () => widget.onSwitchTab(2),
      },
      {
        'badge': t('100% VERIFIED', '100% सत्यापित'),
        'title': t('Find Home & Online Tutors Near You', 'अपने पास होम और ऑनलाइन ट्यूटर खोजें'),
        'sub': t('Free Demo Class • 14-Day Replacement Guarantee', 'मुफ़्त डेमो क्लास • 14-दिन रिप्लेसमेंट गारंटी'),
        'cta': t('Explore Nearby Map →', 'नज़दीकी मैप देखें →'),
        'colors': const [Color(0xFFFF6B00), Color(0xFFE04D00)],
        'action': () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NearbyTutorsMapScreen())),
      },
    ];

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _loadInitial,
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
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset('assets/images/logo.jpeg', height: 36, width: 36, fit: BoxFit.cover),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('TutorSetu India', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16.5)),
                            Row(
                              children: [
                                const Icon(Icons.location_on, size: 12, color: TutorSetuTheme.saffronOrange),
                                const SizedBox(width: 3),
                                Flexible(
                                  child: Text(city, style: const TextStyle(color: Colors.white70, fontSize: 11.5), overflow: TextOverflow.ellipsis),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (_compareIds.length >= 2)
                        IconButton(
                          onPressed: _openComparisonScreen,
                          icon: const Icon(Icons.compare_arrows, color: TutorSetuTheme.saffronOrange),
                          tooltip: 'Compare',
                        ),
                      // Language Toggle (EN / हिं)
                      InkWell(
                        onTap: AppLanguageController.toggle,
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Text(
                            AppLanguageController.isHindi ? 'हिं / EN' : 'EN / हिं',
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: _openNotificationsSheet,
                        icon: Badge(
                          isLabelVisible: _unreadNotifs > 0,
                          label: Text('$_unreadNotifs'),
                          child: const Icon(Icons.notifications_outlined, color: Colors.white, size: 21),
                        ),
                        tooltip: 'Notifications',
                      ),
                      // Dark/Light Mode Toggle
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: AppThemeController.toggle,
                        icon: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: Colors.amberAccent, size: 21),
                        tooltip: isDark ? 'Light Mode' : 'Dark Mode',
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Active Student Card
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Row(
                      children: [
                        TutorAvatar(name: studentName, photoUrl: _studentProfile['profilePhotoUrl']?.toString(), radius: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(studentName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13.5)),
                              Text(studentClass, style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
                            ],
                          ),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white54),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            minimumSize: Size.zero,
                          ),
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ParentDashboardScreen())),
                          child: Text(t('Switch', 'बदलें'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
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
                  // Swipeable Hero Promo Carousel
                  SizedBox(
                    height: 146,
                    child: PageView.builder(
                      controller: _promoCtrl,
                      itemCount: promos.length,
                      onPageChanged: (i) => setState(() => _promoIndex = i),
                      itemBuilder: (_, i) {
                        final p = promos[i];
                        return Container(
                          margin: const EdgeInsets.only(right: 4),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: p['colors'] as List<Color>, begin: Alignment.topLeft, end: Alignment.bottomRight),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(8)),
                                    child: Text(p['badge'] as String, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                                  ),
                                  Row(
                                    children: [
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        icon: const Icon(Icons.chevron_left, color: Colors.white70, size: 20),
                                        onPressed: () => _promoCtrl.previousPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
                                      ),
                                      const SizedBox(width: 4),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        icon: const Icon(Icons.chevron_right, color: Colors.white70, size: 20),
                                        onPressed: () => _promoCtrl.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              Text(p['title'] as String, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900), maxLines: 1, overflow: TextOverflow.ellipsis),
                              Text(p['sub'] as String, style: const TextStyle(color: Colors.white70, fontSize: 11.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                              InkWell(
                                onTap: p['action'] as VoidCallback,
                                child: Text(p['cta'] as String, style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.w800, fontSize: 12.5)),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(promos.length, (i) => Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: _promoIndex == i ? 16 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: _promoIndex == i ? TutorSetuTheme.saffronOrange : Colors.grey.shade400,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    )),
                  ),
                  const SizedBox(height: 16),

                  // Explore Categories Section
                  Text(t('Explore Categories', 'श्रेणियाँ देखें'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _FeaturedGradientTile(
                          title: t('PREMIUM BATCH / COURSE', 'प्रीमियम बैच / कोर्स'),
                          badge: t('All Exams', 'सभी परीक्षाएं'),
                          icon: Icons.workspace_premium_rounded,
                          colors: const [Color(0xFF0B2D7A), Color(0xFF1652E6)],
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PremiumCatalogExplorerScreen(isTestSeries: false))),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _FeaturedGradientTile(
                          title: t('TEST SERIES', 'टेस्ट सीरीज'),
                          badge: t('Mock Tests & PYQs', 'मॉक टेस्ट और PYQs'),
                          icon: Icons.quiz_rounded,
                          colors: const [Color(0xFFFF6B00), Color(0xFFE04D00)],
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PremiumCatalogExplorerScreen(isTestSeries: true))),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(t('Browse by Exam & Class', 'परीक्षा और कक्षा के अनुसार चुनें'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 10),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.55,
                    children: [
                      _ExamCategoryBox(
                        title: t('School Classes', 'स्कूल कक्षाएं'),
                        subtitle: 'Class 6 to 12',
                        icon: Icons.menu_book_rounded,
                        color: const Color(0xFF0B2D7A),
                        onTap: () => _openSubCategorySheet(
                          t('School Classes (6–12)', 'स्कूल कक्षाएं (6–12)'),
                          'School Classes',
                          const ['Class 6', 'Class 7', 'Class 8', 'Class 9', 'Class 10', 'Class 11', 'Class 12'],
                          const Color(0xFF0B2D7A),
                        ),
                      ),
                      _ExamCategoryBox(
                        title: 'JEE Main',
                        subtitle: 'Engineering Prep',
                        icon: Icons.science_rounded,
                        color: const Color(0xFF1652E6),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoryBrowseScreen(title: 'JEE Main', category: 'JEE', subCategory: 'JEE Main'))),
                      ),
                      _ExamCategoryBox(
                        title: 'JEE Advanced',
                        subtitle: 'IIT JEE Target',
                        icon: Icons.engineering_rounded,
                        color: const Color(0xFF4F46E5),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoryBrowseScreen(title: 'JEE Advanced', category: 'JEE', subCategory: 'JEE Advanced'))),
                      ),
                      _ExamCategoryBox(
                        title: 'NEET',
                        subtitle: 'Medical UG',
                        icon: Icons.biotech_rounded,
                        color: const Color(0xFF14A44D),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoryBrowseScreen(title: 'NEET', category: 'NEET', subCategory: 'NEET'))),
                      ),
                      _ExamCategoryBox(
                        title: 'UPSC',
                        subtitle: 'IAS / PCS GS',
                        icon: Icons.account_balance_rounded,
                        color: const Color(0xFF7C3AED),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoryBrowseScreen(title: 'UPSC', category: 'UPSC', subCategory: 'UPSC'))),
                      ),
                      _ExamCategoryBox(
                        title: t('One Day Exams', 'वन-डे परीक्षाएं'),
                        subtitle: 'SSC, Police, Railway...',
                        icon: Icons.bolt_rounded,
                        color: TutorSetuTheme.saffronOrange,
                        onTap: () => _openSubCategorySheet(
                          t('One Day Exams', 'वन-डे परीक्षाएं'),
                          'One Day Exams',
                          const ['SSC CGL', 'SSC CHSL', 'SSC MTS', 'UP Police', 'Delhi Police', 'Railway NTPC', 'Banking', 'UPSSSC PET'],
                          TutorSetuTheme.saffronOrange,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.9,
                    children: [
                      _QuickGridTile(
                        title: t('POST REQUIREMENT', 'ज़रूरत पोस्ट करें'),
                        icon: Icons.auto_awesome,
                        accent: TutorSetuTheme.saffronOrange,
                        highlightBorder: true,
                        onTap: () => widget.onSwitchTab(3),
                      ),
                      _QuickGridTile(
                        title: t('MY TUITION', 'मेरा ट्यूशन'),
                        icon: Icons.school_outlined,
                        accent: const Color(0xFF14A44D),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ParentDashboardScreen())),
                      ),
                      _QuickGridTile(
                        title: t('MY BATCHES', 'मेरे बैच'),
                        icon: Icons.live_tv_rounded,
                        accent: const Color(0xFF1652E6),
                        onTap: () => widget.onSwitchTab(1),
                      ),
                      _QuickGridTile(
                        title: t('FIND TEACHER', 'शिक्षक खोजें'),
                        icon: Icons.map_outlined,
                        accent: TutorSetuTheme.saffronOrange,
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NearbyTutorsMapScreen())),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // LIVE CLASS NOW Featured Card
                  if (liveBatch != null)
                    Container(
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1A1D24) : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: TutorSetuTheme.saffronOrange.withValues(alpha: 0.45)),
                        boxShadow: TutorSetuTheme.softShadow,
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: Colors.red.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                            child: const Icon(Icons.podcasts, color: Colors.red, size: 24),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(t('LIVE CLASS NOW', 'लाइव क्लास जारी है'), style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Colors.red)),
                                Text((liveBatch['title'] ?? 'Live Batch').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
                                Text('${liveBatch['subject'] ?? ''} • ${liveBatch['teacherName'] ?? ''}', style: const TextStyle(fontSize: 11.5, color: TutorSetuTheme.textMuted)),
                              ],
                            ),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTheme.saffronOrange, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                            onPressed: () => widget.onSwitchTab(1),
                            child: Text(t('Join Live', 'जुड़ें'), style: const TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                    ),

                  // Tutor Discovery Search & Filters
                  Text(t('Find Verified Tutors', 'सत्यापित ट्यूटर खोजें'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: t('Search subjects, exams (Maths, JEE, SSC)...', 'विषय या परीक्षा खोजें...'),
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(icon: const Icon(Icons.tune), onPressed: _fetchTutors),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                    onSubmitted: (_) => _fetchTutors(),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _parentTiles.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final tile = _parentTiles[i];
                        final label = tile['label'] as String;
                        final selected = _selectedParentCat == label;
                        return ChoiceChip(
                          label: Text(AppLanguageController.isHindi ? tile['hi'] as String : label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          selected: selected,
                          selectedColor: TutorSetuTheme.saffronOrange,
                          labelStyle: TextStyle(color: selected ? Colors.white : null),
                          onSelected: (_) => _onCategoryTileTap(label, tile['parent'] as String),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final m in const [('All', 'All Modes'), ('Offline', 'Home Tuition'), ('Online', 'Online')])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(m.$2, style: const TextStyle(fontSize: 11.5)),
                            selected: _selectedMode == m.$1,
                            onSelected: (_) {
                              setState(() => _selectedMode = m.$1);
                              _fetchTutors();
                            },
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (_loading)
                    const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
                  else if (_tutors.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Center(child: Text(t('No tutors found. Try clearing filters or post a requirement!', 'कोई ट्यूटर नहीं मिला। फ़िल्टर हटाएँ या ज़रूरत पोस्ट करें!'))),
                      ),
                    )
                  else
                    ..._tutors.map((tutorRaw) {
                      final tutor = Map<String, dynamic>.from(tutorRaw as Map);
                      final tid = (tutor['id'] ?? tutor['teacherId'] ?? 0) as int;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: TutorProfileCard(
                          tutor: tutor,
                          isSelectedForCompare: _compareIds.contains(tid),
                          onMatchTap: () => _showMatchBreakdownDialog(tutor),
                          onCompareChanged: (v) {
                            setState(() {
                              if (v == true && _compareIds.length < 5) {
                                _compareIds.add(tid);
                              } else {
                                _compareIds.remove(tid);
                              }
                            });
                          },
                        ),
                      );
                    }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeaturedGradientTile extends StatelessWidget {
  final String title;
  final String badge;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback onTap;

  const _FeaturedGradientTile({required this.title, required this.badge, required this.icon, required this.colors, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: colors.first.withValues(alpha: 0.25), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, color: Colors.white, size: 30),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(8)),
                  child: Text(badge, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
          ],
        ),
      ),
    );
  }
}

class _ExamCategoryBox extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ExamCategoryBox({required this.title, required this.subtitle, required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 1.5,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: color.withValues(alpha: 0.25), width: 1.3),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: color.withValues(alpha: 0.14),
                    child: Icon(icon, color: color, size: 24),
                  ),
                  Icon(Icons.arrow_forward_ios_rounded, size: 15, color: color),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(subtitle, style: const TextStyle(fontSize: 11.5, color: TutorSetuTheme.textMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickGridTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color accent;
  final bool highlightBorder;
  final VoidCallback onTap;

  const _QuickGridTile({required this.title, required this.icon, required this.accent, this.highlightBorder = false, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Card(
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: highlightBorder ? BorderSide(color: accent, width: 1.6) : BorderSide.none,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: accent.withValues(alpha: 0.14),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5), maxLines: 2, overflow: TextOverflow.ellipsis)),
            ],
          ),
        ),
      ),
    );
  }
}
