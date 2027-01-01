import 'package:flutter/material.dart';
import '../data/exam_taxonomy.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/upi_payment_sheet.dart';
import 'batch_detail_screen.dart';
import 'mock_test_quiz_screen.dart';
import 'test_series_detail_screen.dart';

class PremiumCatalogExplorerScreen extends StatefulWidget {
  final bool isTestSeries;
  final int initialTabIndex;
  final int? initialL1Index;
  final int? initialL2Index;

  const PremiumCatalogExplorerScreen({
    super.key,
    this.isTestSeries = false,
    this.initialTabIndex = 0,
    this.initialL1Index,
    this.initialL2Index,
  });

  @override
  State<PremiumCatalogExplorerScreen> createState() => _PremiumCatalogExplorerScreenState();
}

class _PremiumCatalogExplorerScreenState extends State<PremiumCatalogExplorerScreen> {
  late int _tabIndex;
  int? _l1Index;
  int? _l2Index;
  String? _stage;

  final TextEditingController _searchCtrl = TextEditingController();
  bool _loading = true;
  List<Map<String, dynamic>> _allBatches = [];
  List<Map<String, dynamic>> _allTests = [];
  final Set<int> _enrolledBatchIds = {};
  final Set<String> _unlockedKeys = {};

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTabIndex.clamp(0, kExamTaxonomy.length - 1);
    _l1Index = widget.initialL1Index;
    _l2Index = widget.initialL2Index;
    _loadData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    final res = await Future.wait([
      ApiService.getPremiumBatches(audience: 'student'),
      ApiService.getActiveBatches(),
      ApiService.getPremiumMockTests(audience: 'student'),
      ApiService.getMockTests(),
      ApiService.getMySubscriptions(),
    ]);
    if (!mounted) return;

    final bMap = <int, Map<String, dynamic>>{};
    for (final raw in [...res[0], ...res[1]]) {
      if (raw is Map) {
        final m = Map<String, dynamic>.from(raw);
        final id = ((m['id'] ?? 0) as num).toInt();
        if (id > 0) bMap[id] = m;
      }
    }
    final tMap = <int, Map<String, dynamic>>{};
    for (final raw in [...res[2], ...res[3]]) {
      if (raw is Map) {
        final m = Map<String, dynamic>.from(raw);
        final id = ((m['id'] ?? 0) as num).toInt();
        if (id > 0) tMap[id] = m;
      }
    }

    _enrolledBatchIds.clear();
    _unlockedKeys.clear();
    for (final s in res[4]) {
      if (s is Map) {
        final typ = (s['itemType'] ?? '').toString();
        final iid = ((s['itemId'] ?? 0) as num).toInt();
        _unlockedKeys.add('${typ}_$iid');
        if (typ == 'Batch' && iid > 0) _enrolledBatchIds.add(iid);
      }
    }

    setState(() {
      _allBatches = bMap.values.toList();
      _allTests = tMap.values.toList();
      _loading = false;
    });
  }

  ExamTopTab get _curTab => kExamTaxonomy[_tabIndex];
  ExamLevel1Folder? get _curL1 => (_l1Index != null && _l1Index! < _curTab.folders.length) ? _curTab.folders[_l1Index!] : null;
  ExamLevel2Folder? get _curL2 => (_curL1 != null && _l2Index != null && _l2Index! < _curL1!.subFolders.length) ? _curL1!.subFolders[_l2Index!] : null;

  bool get _isLeafReached {
    if (_curL2 == null) return false;
    if (_curL2!.stages.isEmpty) return true;
    return _stage != null;
  }

  void _selectTab(int idx) {
    setState(() {
      _tabIndex = idx;
      _l1Index = null;
      _l2Index = null;
      _stage = null;
    });
  }

  Future<void> _enrollOrBuyBatch(Map<String, dynamic> b) async {
    final bid = ((b['id'] ?? 0) as num).toInt();
    final tid = (b['teacherId'] as num?)?.toInt();
    final fee = ((b['monthlyFee'] ?? 0) as num).toDouble();
    final isFree = fee <= 0 || b['isFree'] == true;
    if (isFree) {
      await ApiService.enrollBatch(bid);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: TutorSetuTheme.successGreen, content: Text('Enrolled for Free in ${b['title']}!')),
      );
      _loadData();
      return;
    }
    final ok = await showUpiPaymentSheet(
      context,
      payeeType: b['isPremium'] == true ? 'Admin' : 'Teacher',
      payeeTeacherId: tid,
      itemType: 'Batch',
      itemId: bid,
      itemTitle: (b['title'] ?? 'Premium Batch').toString(),
      amount: fee,
    );
    if (ok) _loadData();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLanguageController.t;
    final isDark = AppThemeController.isDark;
    final searchQuery = _searchCtrl.text.trim();

    return ValueListenableBuilder<String>(
      valueListenable: AppLanguageController.lang,
      builder: (_, __, ___) => ResponsiveWebContainer(
        allowWideGrid: true,
        child: Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.isTestSeries
                      ? t('Premium Test Series', 'प्रीमियम टेस्ट सीरीज')
                      : t('Premium Batch / Course', 'प्रीमियम बैच / कोर्स'),
                  style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                ),
                Text(
                  t('3-Level Exam & Class Folder Explorer', '3-स्तरीय परीक्षा और कक्षा फ़ोल्डर एक्सप्लोरर'),
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: AppLanguageController.toggle,
                child: Text(AppLanguageController.isHindi ? 'हिं/EN' : 'EN/हिं', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
              ),
              IconButton(
                onPressed: AppThemeController.toggle,
                icon: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: Colors.amberAccent, size: 20),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: _loadData,
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                // 3-Segment Pill Tab Switcher
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1A1D24) : const Color(0xFFE9EEF7),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: List.generate(kExamTaxonomy.length, (i) {
                      final active = _tabIndex == i;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => _selectTab(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                            decoration: BoxDecoration(
                              color: active ? TutorSetuTheme.saffronOrange : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              kExamTaxonomy[i].title,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: active ? Colors.white : (isDark ? Colors.white70 : TutorSetuTheme.navyBlue),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 12),

                // Global Search Bar
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: t('Search Class 10, JEE, NEET, UPSC, SSC, RRB...', 'कक्षा 10, JEE, NEET, UPSC, SSC खोजें...'),
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: searchQuery.isNotEmpty
                        ? IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => _searchCtrl.clear()))
                        : null,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                ),
                const SizedBox(height: 12),

                // Clickable Orange Breadcrumb Trail
                _buildBreadcrumbBar(),
                const SizedBox(height: 12),

                if (searchQuery.isNotEmpty)
                  ..._buildSearchResults(searchQuery)
                else if (_isLeafReached)
                  ..._buildLeafListings()
                else
                  ..._buildFolderLevel(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBreadcrumbBar() {
    final crumbs = <({String label, VoidCallback onTap})>[
      (
        label: _curTab.title,
        onTap: () => setState(() {
          _l1Index = null;
          _l2Index = null;
          _stage = null;
        }),
      ),
      if (_curL1 != null)
        (
          label: _curL1!.title,
          onTap: () => setState(() {
            _l2Index = null;
            _stage = null;
          }),
        ),
      if (_curL2 != null)
        (
          label: _curL2!.title,
          onTap: () => setState(() {
            _stage = null;
          }),
        ),
      if (_stage != null)
        (
          label: _stage!,
          onTap: () {},
        ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (int i = 0; i < crumbs.length; i++) ...[
            if (i > 0)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Icon(Icons.chevron_right_rounded, size: 18, color: TutorSetuTheme.saffronOrange),
              ),
            InkWell(
              onTap: crumbs[i].onTap,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: i == crumbs.length - 1
                      ? TutorSetuTheme.saffronOrange
                      : TutorSetuTheme.saffronOrange.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  crumbs[i].label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: i == crumbs.length - 1 ? Colors.white : TutorSetuTheme.saffronOrange,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildFolderLevel() {
    // Level 3: Stages inside L2
    if (_curL2 != null && _curL2!.stages.isNotEmpty) {
      return _curL2!.stages.map((st) {
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            leading: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: TutorSetuTheme.successGreen.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.layers_rounded, color: TutorSetuTheme.successGreen),
            ),
            title: Text(st, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            subtitle: Text('${_curL2!.title} • Tap to explore', style: const TextStyle(fontSize: 12)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => setState(() => _stage = st),
          ),
        );
      }).toList();
    }

    // Level 2: Sub-folders inside L1 (Blue folder icon box)
    if (_curL1 != null) {
      return _curL1!.subFolders.asMap().entries.map((e) {
        final idx = e.key;
        final f2 = e.value;
        final subCount = f2.stages.length;
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            leading: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFF1652E6).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.folder_rounded, color: Color(0xFF1652E6)),
            ),
            title: Text(f2.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            subtitle: Text(
              subCount > 0 ? '$subCount Sub-categories / Stages' : 'View Batches & Test Series',
              style: const TextStyle(fontSize: 12),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => setState(() {
              _l2Index = idx;
              _stage = null;
            }),
          ),
        );
      }).toList();
    }

    // Level 1: Top Folders inside Tab (Orange folder icon box)
    return _curTab.folders.asMap().entries.map((e) {
      final idx = e.key;
      final f1 = e.value;
      return Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          leading: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: TutorSetuTheme.saffronOrange.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.folder_copy_rounded, color: TutorSetuTheme.saffronOrange),
          ),
          title: Text(f1.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
          subtitle: Text('${f1.subFolders.length} Exam Folders', style: const TextStyle(fontSize: 12)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => setState(() {
            _l1Index = idx;
            _l2Index = null;
            _stage = null;
          }),
        ),
      );
    }).toList();
  }

  List<Widget> _buildSearchResults(String q) {
    final hits = searchExamTaxonomy(q);
    final ql = q.toLowerCase();
    final matchingItems = (widget.isTestSeries ? _allTests : _allBatches).where((it) {
      final hay = '${it['title'] ?? ''} ${it['subject'] ?? ''} ${it['classGrade'] ?? ''} ${it['categoryName'] ?? ''} ${it['subCategoryName'] ?? ''} ${it['taxonomyPath'] ?? ''} ${it['teacherName'] ?? ''}'.toLowerCase();
      return hay.contains(ql);
    }).toList();

    return [
      if (hits.isNotEmpty) ...[
        Text('Matching Folders (${hits.length})', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
        const SizedBox(height: 8),
        ...hits.take(15).map((h) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFFFEDE0),
                  child: Icon(Icons.folder_open_rounded, color: TutorSetuTheme.saffronOrange, size: 20),
                ),
                title: Text(h.label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                subtitle: Text(h.breadcrumb, style: const TextStyle(fontSize: 11.5)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => setState(() {
                  _searchCtrl.clear();
                  _tabIndex = h.tabIndex;
                  _l1Index = h.l1Index;
                  _l2Index = h.l2Index;
                  _stage = h.stage;
                }),
              ),
            )),
        const SizedBox(height: 12),
      ],
      Text(
        '${widget.isTestSeries ? 'Matching Test Series' : 'Matching Batches'} (${matchingItems.length})',
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
      ),
      const SizedBox(height: 8),
      if (_loading)
        const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
      else if (matchingItems.isEmpty)
        const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No matching live courses or tests found.')))
      else
        ...matchingItems.map((it) => widget.isTestSeries ? _buildTestCard(it) : _buildBatchCard(it)),
    ];
  }

  List<Widget> _buildLeafListings() {
    if (_loading) {
      return [const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))];
    }

    final list = (widget.isTestSeries ? _allTests : _allBatches)
        .where((it) => itemMatchesTaxonomySelection(
              it,
              tabTitle: _curTab.title,
              l1Title: _curL1?.title,
              l2Title: _curL2?.title,
              stageTitle: _stage,
            ))
        .toList();

    if (list.isEmpty) {
      return [
        EmptyStateIllustration(
          icon: widget.isTestSeries ? Icons.quiz_outlined : Icons.live_tv_outlined,
          title: 'No ${widget.isTestSeries ? 'Test Series' : 'Batches'} Here Yet',
          subtitle: 'Check again soon for new courses under ${_stage ?? _curL2?.title ?? _curTab.title}.',
        ),
      ];
    }

    return list.map((it) => widget.isTestSeries ? _buildTestCard(it) : _buildBatchCard(it)).toList();
  }

  Widget _buildBatchCard(Map<String, dynamic> b) {
    final bid = ((b['id'] ?? 0) as num).toInt();
    final fee = ((b['monthlyFee'] ?? 0) as num).toDouble();
    final isFree = fee <= 0 || b['isFree'] == true;
    final unlocked = isFree || _enrolledBatchIds.contains(bid) || _unlockedKeys.contains('Batch_$bid');
    final customThumb = ApiService.resolveMediaUrl(b['thumbnailUrl']?.toString());
    final ytThumb = resolveVideoThumbnailUrl(null, b['youtubeVideoId']?.toString());
    final imgUrl = customThumb.isNotEmpty ? customThumb : (ytThumb ?? '');

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BatchDetailScreen(batchId: bid, initialBatch: b))),
            child: Stack(
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: imgUrl.isNotEmpty
                      ? Image.network(imgUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _gradFallback(b))
                      : _gradFallback(b),
                ),
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(color: const Color(0xFF1652E6), borderRadius: BorderRadius.circular(8)),
                    child: Text(b['isPremium'] == true ? 'PREMIUM BATCH' : 'COURSE BATCH', style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w900)),
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(color: isFree ? TutorSetuTheme.successGreen : TutorSetuTheme.saffronOrange, borderRadius: BorderRadius.circular(8)),
                    child: Text(isFree ? 'FREE' : '₹${fee.toStringAsFixed(0)}', style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w900)),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text((b['title'] ?? '').toString(), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    TutorAvatar(name: (b['teacherName'] ?? 'T').toString(), photoUrl: b['teacherPhotoUrl']?.toString(), radius: 13),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${b['teacherName'] ?? 'TutorSetu'} • ${b['subject'] ?? ''} • ${b['scheduleText'] ?? 'Flexible'}',
                        style: const TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BatchDetailScreen(batchId: bid, initialBatch: b))),
                        child: const Text('Explore Syllabus'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: unlocked ? TutorSetuTheme.successGreen : TutorSetuTheme.saffronOrange),
                        onPressed: unlocked
                            ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => BatchDetailScreen(batchId: bid, initialBatch: b)))
                            : () => _enrollOrBuyBatch(b),
                        child: Text(unlocked ? (isFree ? 'Open Free' : 'Enrolled ✓') : 'Enroll ₹${fee.toStringAsFixed(0)}'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTestCard(Map<String, dynamic> t) {
    final tid = ((t['id'] ?? 0) as num).toInt();
    final price = ((t['price'] ?? 0) as num).toDouble();
    final isFree = t['isFree'] == true || price <= 0;
    final unlocked = isFree || _unlockedKeys.contains('MockTest_$tid');
    final thumbUrl = ApiService.resolveMediaUrl(t['thumbnailUrl']?.toString());
    final folderCnt = ((t['folderCount'] ?? 0) as num).toInt();
    final testCnt = ((t['testCount'] ?? 0) as num).toInt();
    final mcqCnt = ((t['questionCount'] ?? 0) as num).toInt();
    final validityDays = (t['validityDays'] ?? 180).toString();
    final langLabel = (t['languageLabel'] ?? 'Bilingual (EN/HI)').toString();
    final hasFolders = folderCnt > 0 || testCnt > 0 || mcqCnt == 0;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TestSeriesDetailScreen(seriesId: tid, initialSeries: t))),
            child: Stack(
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: thumbUrl.isNotEmpty
                      ? Image.network(thumbUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _gradFallback(t))
                      : _gradFallback(t),
                ),
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(color: TutorSetuTheme.saffronOrange, borderRadius: BorderRadius.circular(8)),
                    child: const Text('TEST SERIES', style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w900)),
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(color: isFree ? TutorSetuTheme.successGreen : TutorSetuTheme.navyBlue, borderRadius: BorderRadius.circular(8)),
                    child: Text(isFree ? 'FREE' : '₹${price.toStringAsFixed(0)}', style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w900)),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text((t['title'] ?? 'Test Series').toString(), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    TutorAvatar(name: (t['teacherName'] ?? 'T').toString(), photoUrl: t['teacherPhotoUrl']?.toString(), radius: 13),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${t['teacherName'] ?? 'TutorSetu'} • ${t['subject'] ?? ''} • $validityDays d • $langLabel',
                        style: const TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  folderCnt > 0 || testCnt > 0
                      ? '$folderCnt Folders • $testCnt Tests'
                      : '$mcqCnt MCQs • ${t['durationMinutes'] ?? 30} mins',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF1652E6)),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TestSeriesDetailScreen(seriesId: tid, initialSeries: t))),
                        child: const Text('Explore Folders'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: unlocked ? TutorSetuTheme.successGreen : TutorSetuTheme.saffronOrange),
                        onPressed: () async {
                          if (unlocked) {
                            if (hasFolders) {
                              Navigator.push(context, MaterialPageRoute(builder: (_) => TestSeriesDetailScreen(seriesId: tid, initialSeries: t)));
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => MockTestQuizScreen(
                                    testId: tid,
                                    title: (t['title'] ?? 'Test').toString(),
                                    durationMinutes: ((t['durationMinutes'] ?? 30) as num).toInt(),
                                  ),
                                ),
                              );
                            }
                          } else {
                            final ok = await showUpiPaymentSheet(
                              context,
                              payeeType: t['isPremium'] == true ? 'Admin' : 'Teacher',
                              payeeTeacherId: (t['teacherId'] as num?)?.toInt(),
                              itemType: 'MockTest',
                              itemId: tid,
                              itemTitle: (t['title'] ?? 'Test Series').toString(),
                              amount: price,
                            );
                            if (ok) _loadData();
                          }
                        },
                        child: Text(unlocked ? (hasFolders ? 'Open Series' : 'Start Test') : 'Buy ₹${price.toStringAsFixed(0)}'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _gradFallback(Map<String, dynamic> b) {
    return Container(
      decoration: const BoxDecoration(gradient: TutorSetuTheme.heroGradient),
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 36),
            const SizedBox(height: 6),
            Text((b['subject'] ?? '').toString(), style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.w800, fontSize: 13)),
            Text((b['title'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
          ],
        ),
      ),
    );
  }
}
