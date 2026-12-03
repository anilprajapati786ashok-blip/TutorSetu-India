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
import 'class_calendar_screen.dart';
import 'policy_pages_screen.dart';
import 'student_profile_screen.dart';

class StudentHomeScreen extends StatefulWidget {
  const StudentHomeScreen({super.key});

  @override
  State<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends State<StudentHomeScreen> {
  int _selectedIndex = 0;

  final List<Widget> _pages = const [
    _DiscoverTutorsTab(),
    RequirementFormScreen(),
    LearningHubScreen(),
    LiveBatchesScreen(),
    ParentDashboardScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: Scaffold(
        body: _pages[_selectedIndex],
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          indicatorColor: TutorSetuTheme.orangeLight,
          onDestinationSelected: (i) => setState(() => _selectedIndex = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home, color: TutorSetuTheme.saffronOrange),
              label: 'Tutors',
            ),
            NavigationDestination(
              icon: Icon(Icons.auto_awesome_outlined),
              selectedIcon: Icon(Icons.auto_awesome, color: TutorSetuTheme.saffronOrange),
              label: 'Smart Match',
            ),
            NavigationDestination(
              icon: Icon(Icons.school_outlined),
              selectedIcon: Icon(Icons.school, color: TutorSetuTheme.saffronOrange),
              label: 'Learning Hub',
            ),
            NavigationDestination(
              icon: Icon(Icons.live_tv_outlined),
              selectedIcon: Icon(Icons.live_tv, color: TutorSetuTheme.saffronOrange),
              label: 'Live Batches',
            ),
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard, color: TutorSetuTheme.saffronOrange),
              label: 'Student Hub',
            ),
          ],
        ),
      ),
    );
  }
}

class _DiscoverTutorsTab extends StatefulWidget {
  const _DiscoverTutorsTab();

  @override
  State<_DiscoverTutorsTab> createState() => _DiscoverTutorsTabState();
}

class _DiscoverTutorsTabState extends State<_DiscoverTutorsTab> {
  final Set<int> _compareIds = {};
  bool _loading = false;
  List<dynamic> _tutors = [];
  List<dynamic> _catalogCategories = [];
  Map<String, dynamic> _studentProfile = {};

  String _selectedParentCat = 'All';
  String? _selectedSubCat;
  String _selectedMode = 'All';
  final TextEditingController _searchCtrl = TextEditingController();

  static const List<Map<String, dynamic>> _parentTiles = [
    {'label': 'All', 'parent': 'All', 'icon': Icons.apps_rounded},
    {'label': 'Class 1–12', 'parent': 'Class 1-12', 'icon': Icons.menu_book_rounded},
    {'label': 'JEE', 'parent': 'JEE', 'icon': Icons.science_rounded},
    {'label': 'NEET', 'parent': 'NEET', 'icon': Icons.biotech_rounded},
    {'label': 'UPSC', 'parent': 'UPSC', 'icon': Icons.account_balance_rounded},
    {'label': 'One-Day Exams', 'parent': 'One-Day Exams', 'icon': Icons.bolt_rounded},
  ];

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  Future<void> _loadInitial() async {
    _catalogCategories = await ApiService.getCatalogCategories();
    _studentProfile = await ApiService.getStudentProfile();
    await _fetchTutors();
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
        if (data.isNotEmpty) {
          setState(() => _tutors = _applyClientModeFilter(data));
        } else {
          setState(() => _tutors = _applyClientModeFilter(_fallbackTutors()));
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => _tutors = _applyClientModeFilter(_fallbackTutors()));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<dynamic> _fallbackTutors() => [
        {
          'id': 2,
          'name': 'Ananya Sharma',
          'qualification': 'M.Sc. Mathematics, B.Ed.',
          'exp': '6 yrs',
          'subjects': 'Maths, Science, Physics (Class 1-12)',
          'fee': '₹2,500/mo',
          'mode': 'Both',
          'locality': 'Swaroop Nagar, Kanpur',
          'rating': 4.85,
          'match': 96,
          'badges': ['Mobile', 'ID', 'Qualification', 'Background'],
        },
        {
          'id': 3,
          'name': 'Rajesh Verma',
          'qualification': 'B.Tech IIT Kanpur',
          'exp': '8 yrs',
          'subjects': 'Physics, Maths, JEE Mains & Advanced',
          'fee': '₹3,000/mo',
          'mode': 'Online',
          'locality': 'Kakadeo, Kanpur',
          'rating': 4.92,
          'match': 91,
          'badges': ['Mobile', 'ID', 'Qualification'],
        },
        {
          'id': 4,
          'name': 'Priya Mishra',
          'qualification': 'M.A. English, CTET Qualified',
          'exp': '4.5 yrs',
          'subjects': 'Biology, NEET UG, Class 9-12 Science',
          'fee': '₹1,800/mo',
          'mode': 'Offline',
          'locality': 'Kalyanpur, Kanpur',
          'rating': 4.70,
          'match': 86,
          'badges': ['Mobile', 'ID', 'Qualification'],
        },
      ];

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
              Text('Select $label Track', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue)),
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
                    labelStyle: TextStyle(color: selected ? Colors.white : TutorSetuTheme.navyBlue, fontWeight: FontWeight.w700),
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

  void _openComparisonScreen() {
    if (_compareIds.length < 2) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => TutorCompareScreen(tutorIds: _compareIds.toList())),
    );
  }

  void _showMatchBreakdownDialog(Map<String, dynamic> tutor) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Smart Match: ${tutor['name'] ?? tutor['fullName']}',
          style: const TextStyle(fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue, fontSize: 16),
        ),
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
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => TutorDetailScreen(teacherId: (tutor['id'] ?? tutor['teacherId'] ?? 2) as int)),
              );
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

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: AppLang.current,
      builder: (context, _, __) {
        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset('assets/images/logo.jpeg', height: 32, width: 32, fit: BoxFit.cover),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text('TutorSetu India', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17), overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
            actions: [
              if (_compareIds.length >= 2)
                TextButton.icon(
                  onPressed: _openComparisonScreen,
                  icon: const Icon(Icons.compare_arrows, color: TutorSetuTheme.saffronOrange),
                  label: Text('Compare (${_compareIds.length})', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              IconButton(
                icon: const Icon(Icons.calendar_month_outlined),
                tooltip: 'Class Timetable',
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ClassCalendarScreen())),
              ),
              IconButton(
                icon: const Icon(Icons.policy_outlined),
                tooltip: 'Policies & Safety',
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PolicyPagesScreen())),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 10, left: 4),
                child: GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StudentProfileScreen())),
                  child: Tooltip(
                    message: 'My Profile, Subscriptions & Downloads',
                    child: TutorAvatar(
                      name: (_studentProfile['fullName'] ?? 'Aarav Gupta').toString(),
                      photoUrl: _studentProfile['profilePhotoUrl']?.toString(),
                      radius: 17,
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: _fetchTutors,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Hero Banner
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: TutorSetuTheme.heroGradient,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: TutorSetuTheme.softShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              AppLang.t('Find Verified Home & Online Tutors', 'सत्यापित होम और ऑनलाइन ट्यूटर खोजें'),
                              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(gradient: TutorSetuTheme.saffronGradient, borderRadius: BorderRadius.circular(20)),
                            child: const Text('FREE DEMO', style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        AppLang.t(
                          '100% Aadhaar & Qualification Verified • 14-Day Free Replacement Guarantee',
                          '100% आधार व योग्यता सत्यापित • 14-दिन निःशुल्क रिप्लेसमेंट गारंटी',
                        ),
                        style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ElevatedButton.icon(
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NearbyTutorsMapScreen())),
                            icon: const Icon(Icons.map_outlined, size: 17),
                            label: const Text('Nearby Tutor Map'),
                            style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10)),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ClassCalendarScreen())),
                            icon: const Icon(Icons.event_note, size: 17, color: Colors.white),
                            label: const Text('Timetable', style: TextStyle(color: Colors.white)),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Colors.white54),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Search Bar
                TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: AppLang.t('Search subjects, exams (Maths, Class 10, JEE, SSC CGL)...', 'विषय या परीक्षा खोजें (Maths, JEE, SSC CGL)...'),
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(icon: const Icon(Icons.tune), onPressed: _fetchTutors),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                  onSubmitted: (_) => _fetchTutors(),
                ),
                const SizedBox(height: 14),

                // Admin-Controlled Exam & Class Category Tiles
                SizedBox(
                  height: 82,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _parentTiles.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, idx) {
                      final tile = _parentTiles[idx];
                      final label = tile['label'] as String;
                      final parentKey = tile['parent'] as String;
                      final selected = _selectedParentCat == label;
                      return GestureDetector(
                        onTap: () => _onCategoryTileTap(label, parentKey),
                        child: Container(
                          width: 96,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: selected ? TutorSetuTheme.navyBlue : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: TutorSetuTheme.softShadow,
                            border: Border.all(color: selected ? TutorSetuTheme.navyBlue : Colors.grey.shade200),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(tile['icon'] as IconData, color: selected ? TutorSetuTheme.saffronOrange : TutorSetuTheme.navyBlue, size: 24),
                              const SizedBox(height: 6),
                              Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: selected ? Colors.white : TutorSetuTheme.navyBlue),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                if (_selectedSubCat != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Chip(
                        label: Text('Track: $_selectedSubCat', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        deleteIcon: const Icon(Icons.close, size: 16),
                        onDeleted: () {
                          setState(() {
                            _selectedParentCat = 'All';
                            _selectedSubCat = null;
                          });
                          _fetchTutors();
                        },
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),

                // Teaching Mode Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: const Text('All Modes'),
                        selected: _selectedMode == 'All',
                        onSelected: (_) {
                          setState(() => _selectedMode = 'All');
                          _fetchTutors();
                        },
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Home Tuition (Offline)'),
                        selected: _selectedMode == 'Offline',
                        onSelected: (_) {
                          setState(() => _selectedMode = 'Offline');
                          _fetchTutors();
                        },
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Online 1-on-1'),
                        selected: _selectedMode == 'Online',
                        onSelected: (_) {
                          setState(() => _selectedMode = 'Online');
                          _fetchTutors();
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                if (_loading && _tutors.isEmpty)
                  const ShimmerListPlaceholder(count: 3)
                else if (_tutors.isEmpty)
                  EmptyStateIllustration(
                    icon: Icons.person_search_rounded,
                    title: 'No Tutors Match Your Filter',
                    subtitle: 'Try clearing the search keyword or switching between Home & Online mode.',
                    actionLabel: 'Reset Filters',
                    onAction: () {
                      _searchCtrl.clear();
                      setState(() {
                        _selectedParentCat = 'All';
                        _selectedSubCat = null;
                        _selectedMode = 'All';
                      });
                      _fetchTutors();
                    },
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 760;
                      if (!isWide) {
                        return Column(
                          children: _tutors.map((t) {
                            final map = Map<String, dynamic>.from(t as Map);
                            final tid = ((map['id'] ?? map['teacherId'] ?? 2) as num).toInt();
                            return TutorProfileCard(
                              tutor: map,
                              isSelectedForCompare: _compareIds.contains(tid),
                              onMatchTap: () => _showMatchBreakdownDialog(map),
                              onCompareChanged: (v) {
                                setState(() {
                                  if (v == true && _compareIds.length < 5) {
                                    _compareIds.add(tid);
                                  } else {
                                    _compareIds.remove(tid);
                                  }
                                });
                              },
                            );
                          }).toList(),
                        );
                      }
                      final rows = <Widget>[];
                      for (int i = 0; i < _tutors.length; i += 2) {
                        final m1 = Map<String, dynamic>.from(_tutors[i] as Map);
                        final tid1 = ((m1['id'] ?? m1['teacherId'] ?? 2) as num).toInt();
                        final m2 = i + 1 < _tutors.length ? Map<String, dynamic>.from(_tutors[i + 1] as Map) : null;
                        final tid2 = m2 != null ? ((m2['id'] ?? m2['teacherId'] ?? 2) as num).toInt() : 0;
                        rows.add(
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: TutorProfileCard(
                                  tutor: m1,
                                  isSelectedForCompare: _compareIds.contains(tid1),
                                  onMatchTap: () => _showMatchBreakdownDialog(m1),
                                  onCompareChanged: (v) {
                                    setState(() {
                                      if (v == true && _compareIds.length < 5) {
                                        _compareIds.add(tid1);
                                      } else {
                                        _compareIds.remove(tid1);
                                      }
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: m2 != null
                                    ? TutorProfileCard(
                                        tutor: m2,
                                        isSelectedForCompare: _compareIds.contains(tid2),
                                        onMatchTap: () => _showMatchBreakdownDialog(m2),
                                        onCompareChanged: (v) {
                                          setState(() {
                                            if (v == true && _compareIds.length < 5) {
                                              _compareIds.add(tid2);
                                            } else {
                                              _compareIds.remove(tid2);
                                            }
                                          });
                                        },
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ),
                        );
                      }
                      return Column(children: rows);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
