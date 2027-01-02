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
  List<DynamicTaxonomyNode> _rootTabs = DynamicTaxonomyNode.fallbackTree();
  int _tabIndex = 0;
  List<DynamicTaxonomyNode> _drillPath = [];

  final TextEditingController _searchCtrl = TextEditingController();
  bool _loading = true;
  String? _error;
  String _selectedTestCategory = 'All';
  List<Map<String, dynamic>> _allBatches = [];
  List<Map<String, dynamic>> _allTests = [];
  final Set<int> _enrolledBatchIds = {};
  final Set<String> _unlockedKeys = {};

  @override
  void initState() {
    super.initState();
    _applyInitialSelection();
    _loadData();
  }

  void _applyInitialSelection() {
    if (_rootTabs.isEmpty) return;
    _tabIndex = widget.initialTabIndex.clamp(0, _rootTabs.length - 1);
    final path = <DynamicTaxonomyNode>[];
    final root = _rootTabs[_tabIndex];
    if (widget.initialL1Index != null && widget.initialL1Index! < root.children.length) {
      final l1 = root.children[widget.initialL1Index!];
      path.add(l1);
      if (widget.initialL2Index != null && widget.initialL2Index! < l1.children.length) {
        path.add(l1.children[widget.initialL2Index!]);
      }
    }
    _drillPath = path;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<DynamicTaxonomyNode> _rebindDrillPath(List<DynamicTaxonomyNode> roots, int tabIdx, List<DynamicTaxonomyNode> oldPath) {
    if (roots.isEmpty || oldPath.isEmpty) return const [];
    DynamicTaxonomyNode cur = roots[tabIdx.clamp(0, roots.length - 1)];
    final rebound = <DynamicTaxonomyNode>[];
    for (final oldNode in oldPath) {
      final match = cur.children.where((c) => c.id == oldNode.id || c.name.toLowerCase() == oldNode.name.toLowerCase()).toList();
      if (match.isEmpty) break;
      rebound.add(match.first);
      cur = match.first;
    }
    return rebound;
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // Strictly fetch Admin-only Official Premium Catalog (never regular teacher batches/tests)
      final res = await Future.wait([
        ApiService.getPremiumBatches(audience: 'student'),
        ApiService.getPremiumMockTests(audience: 'student'),
        ApiService.getMySubscriptions(),
        ApiService.getCatalogTaxonomyTree(scope: widget.isTestSeries ? 'TEST_SERIES' : 'BATCH'),
      ]);
      if (!mounted) return;

      final bMap = <int, Map<String, dynamic>>{};
      for (final raw in res[0]) {
        if (raw is Map) {
          final m = Map<String, dynamic>.from(raw);
          final id = ((m['id'] ?? 0) as num).toInt();
          if (id > 0) bMap[id] = m;
        }
      }
      final tMap = <int, Map<String, dynamic>>{};
      for (final raw in res[1]) {
        if (raw is Map) {
          final m = Map<String, dynamic>.from(raw);
          final id = ((m['id'] ?? 0) as num).toInt();
          if (id > 0) tMap[id] = m;
        }
      }

      _enrolledBatchIds.clear();
      _unlockedKeys.clear();
      for (final s in res[2]) {
        if (s is Map) {
          final typ = (s['itemType'] ?? '').toString();
          final iid = ((s['itemId'] ?? 0) as num).toInt();
          _unlockedKeys.add('${typ}_$iid');
          if (typ == 'Batch' && iid > 0) _enrolledBatchIds.add(iid);
        }
      }

      final liveTree = DynamicTaxonomyNode.fromApiTree(res[3]);
      final nextRoots = liveTree.isNotEmpty ? liveTree : DynamicTaxonomyNode.fallbackTree();
      final nextTabIdx = _tabIndex.clamp(0, nextRoots.length - 1);
      final nextPath = _rebindDrillPath(nextRoots, nextTabIdx, _drillPath);

      setState(() {
        _rootTabs = nextRoots;
        _tabIndex = nextTabIdx;
        _drillPath = nextPath;
        _allBatches = bMap.values.toList();
        _allTests = tMap.values.toList();
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Failed to load — Tap to retry');
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  DynamicTaxonomyNode get _curRoot => _rootTabs[_tabIndex.clamp(0, _rootTabs.length - 1)];
  DynamicTaxonomyNode get _curNode => _drillPath.isEmpty ? _curRoot : _drillPath.last;
  bool get _isLeafReached => _drillPath.isNotEmpty && _curNode.children.isEmpty;

  void _selectTab(int idx) {
    setState(() {
      _tabIndex = idx.clamp(0, _rootTabs.length - 1);
      _drillPath = [];
      _selectedTestCategory = 'All';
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
      payeeType: 'Admin',
      payeeTeacherId: tid,
      itemType: 'Batch',
      itemId: bid,
      itemTitle: (b['title'] ?? 'Premium Batch').toString(),
      amount: fee,
    );
    if (ok) _loadData();
  }

  ({String label, Color color}) _testTypeBadgeInfo(String? raw) {
    switch (normalizeTestTypeCode(raw)) {
      case 'SUBJECT_WISE_TEST':
        return (label: 'SUBJECT WISE TEST', color: const Color(0xFF7C3AED));
      case 'PYQ_TEST':
        return (label: 'PYQ TEST', color: TutorSetuTheme.saffronOrange);
      default:
        return (label: 'MOCK TEST', color: const Color(0xFF1652E6));
    }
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
                  t('Official TutorSetu Catalog', 'आधिकारिक ट्यूटरसेतु कैटलॉग'),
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
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1A1D24) : const Color(0xFFE9EEF7),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: _rootTabs.length <= 3
                      ? Row(
                          children: List.generate(_rootTabs.length, (i) => Expanded(child: _buildRootTabChip(i, isDark))),
                        )
                      : SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: List.generate(
                              _rootTabs.length,
                              (i) => Padding(
                                padding: const EdgeInsets.only(right: 4),
                                child: _buildRootTabChip(i, isDark, fixedPadding: true),
                              ),
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: 12),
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
                _buildBreadcrumbBar(),
                const SizedBox(height: 12),
                if (_error != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        children: [
                          const Icon(Icons.wifi_off_rounded, size: 36, color: TutorSetuTheme.saffronOrange),
                          const SizedBox(height: 8),
                          Text(_error!, style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 10),
                          ElevatedButton.icon(onPressed: _loadData, icon: const Icon(Icons.refresh), label: const Text('Tap to Retry')),
                        ],
                      ),
                    ),
                  )
                else if (searchQuery.isNotEmpty)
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

  Widget _buildRootTabChip(int i, bool isDark, {bool fixedPadding = false}) {
    final active = _tabIndex == i;
    return GestureDetector(
      onTap: () => _selectTab(i),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(vertical: 10, horizontal: fixedPadding ? 12 : 6),
        decoration: BoxDecoration(
          color: active ? TutorSetuTheme.saffronOrange : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          _rootTabs[i].name,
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
    );
  }

  Widget _buildBreadcrumbBar() {
    final crumbs = <({String label, VoidCallback onTap})>[
      (
        label: _curRoot.name,
        onTap: () => setState(() {
          _drillPath = [];
          _selectedTestCategory = 'All';
        }),
      ),
      for (int i = 0; i < _drillPath.length; i++)
        (
          label: _drillPath[i].name,
          onTap: () => setState(() {
            _drillPath = _drillPath.sublist(0, i + 1);
            _selectedTestCategory = 'All';
          }),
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

  Color _folderColorForDepth(int depth) {
    if (depth == 0) return TutorSetuTheme.saffronOrange;
    if (depth == 1) return const Color(0xFF1652E6);
    return TutorSetuTheme.successGreen;
  }

  IconData _folderIconForDepth(int depth) {
    if (depth == 0) return Icons.folder_copy_rounded;
    if (depth == 1) return Icons.folder_rounded;
    return Icons.layers_rounded;
  }

  List<Widget> _buildFolderLevel() {
    final depth = _drillPath.length;
    final children = _curNode.children;
    final folderWidgets = children.map((node) {
      final accent = _folderColorForDepth(depth);
      final thumbUrl = ApiService.resolveMediaUrl(node.thumbnailUrl);
      final subCount = node.children.length;
      final subText = subCount > 0
          ? '$subCount Sub-folders${node.itemCount > 0 ? ' • ${node.itemCount} items' : ''}'
          : (node.itemCount > 0 ? '${node.itemCount} available • Tap to explore' : 'Tap to explore');

      return Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          leading: thumbUrl.isNotEmpty
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    thumbUrl,
                    width: 46,
                    height: 46,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _defaultFolderAvatar(accent, depth),
                  ),
                )
              : _defaultFolderAvatar(accent, depth),
          title: Text(node.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          subtitle: Text(subText, style: const TextStyle(fontSize: 12)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => setState(() {
            _drillPath = [..._drillPath, node];
            _selectedTestCategory = 'All';
          }),
        ),
      );
    }).toList();

    final directMatches = _drillPath.isEmpty
        ? const <Map<String, dynamic>>[]
        : (widget.isTestSeries ? _allTests : _allBatches)
            .where((it) => (it['taxonomyPath'] ?? '').toString().trim().toLowerCase() == _curNode.fullPath.trim().toLowerCase())
            .toList();

    if (folderWidgets.isEmpty && directMatches.isEmpty) {
      return _buildLeafListings();
    }

    return [
      ...folderWidgets,
      if (directMatches.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(
          'Direct ${widget.isTestSeries ? 'Test Series' : 'Batches'} in ${_curNode.name}',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
        ),
        const SizedBox(height: 8),
        ...directMatches.map((it) => widget.isTestSeries ? _buildTestCard(it) : _buildBatchCard(it)),
      ],
    ];
  }

  Widget _defaultFolderAvatar(Color accent, int depth) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(_folderIconForDepth(depth), color: accent),
    );
  }

  List<Widget> _buildSearchResults(String q) {
    final hits = searchDynamicTaxonomy(_rootTabs, q);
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
                  _tabIndex = h.rootIndex;
                  _drillPath = List<DynamicTaxonomyNode>.from(h.drillPath);
                  _selectedTestCategory = 'All';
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
        const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No matching official courses or tests found.')))
      else
        ...matchingItems.map((it) => widget.isTestSeries ? _buildTestCard(it) : _buildBatchCard(it)),
    ];
  }

  List<Widget> _buildLeafListings() {
    if (_loading) {
      return [const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))];
    }

    var list = (widget.isTestSeries ? _allTests : _allBatches)
        .where((it) => itemMatchesDynamicPath(it, _curRoot, _drillPath))
        .toList();

    if (widget.isTestSeries && _selectedTestCategory != 'All') {
      list = list.where((t) => normalizeTestTypeCode(t['testType']?.toString()) == _selectedTestCategory).toList();
    }

    const filterChips = [
      (key: 'All', label: 'All'),
      (key: 'MOCK_TEST', label: 'MOCK TEST'),
      (key: 'SUBJECT_WISE_TEST', label: 'SUBJECT WISE TEST'),
      (key: 'PYQ_TEST', label: 'PYQ TEST'),
    ];

    return [
      if (widget.isTestSeries) ...[
        SizedBox(
          height: 42,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: filterChips.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, idx) {
              final c = filterChips[idx];
              final selected = _selectedTestCategory == c.key;
              return ChoiceChip(
                label: Text(c.label),
                selected: selected,
                selectedColor: TutorSetuTheme.navyBlue,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : (Theme.of(context).brightness == Brightness.dark ? Colors.white70 : TutorSetuTheme.navyBlue),
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
                onSelected: (_) => setState(() => _selectedTestCategory = c.key),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
      ],
      if (list.isEmpty)
        EmptyStateIllustration(
          icon: widget.isTestSeries ? Icons.quiz_outlined : Icons.live_tv_outlined,
          title: widget.isTestSeries ? 'No test series found yet' : 'No batches found yet',
          subtitle: 'Check again soon for official courses under ${_curNode.name}.',
        )
      else
        ...list.map((it) => widget.isTestSeries ? _buildTestCard(it) : _buildBatchCard(it)),
    ];
  }

  Widget _buildBatchCard(Map<String, dynamic> b) {
    final bid = ((b['id'] ?? 0) as num).toInt();
    final fee = ((b['monthlyFee'] ?? 0) as num).toDouble();
    final origPrice = (b['originalPrice'] as num?)?.toDouble();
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
                    child: const Text('OFFICIAL PREMIUM', style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w900)),
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(color: isFree ? TutorSetuTheme.successGreen : TutorSetuTheme.saffronOrange, borderRadius: BorderRadius.circular(8)),
                    child: Text(
                      isFree ? 'FREE' : '₹${fee.toStringAsFixed(0)}',
                      style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w900),
                    ),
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
                        '${b['teacherName'] ?? 'TutorSetu Official'} • ${b['subject'] ?? ''} • ${b['scheduleText'] ?? 'Flexible'}',
                        style: const TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                if (!isFree && origPrice != null && origPrice > fee) ...[
                  const SizedBox(height: 4),
                  Text(
                    'MRP ₹${origPrice.toStringAsFixed(0)}  ->  ₹${fee.toStringAsFixed(0)}',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: TutorSetuTheme.successGreen),
                  ),
                ],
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
    final origPrice = (t['originalPrice'] as num?)?.toDouble();
    final isFree = t['isFree'] == true || price <= 0;
    final unlocked = isFree || _unlockedKeys.contains('MockTest_$tid');
    final thumbUrl = ApiService.resolveMediaUrl(t['thumbnailUrl']?.toString());
    final folderCnt = ((t['folderCount'] ?? 0) as num).toInt();
    final testCnt = ((t['testCount'] ?? 0) as num).toInt();
    final mcqCnt = ((t['questionCount'] ?? 0) as num).toInt();
    final validityDays = (t['validityDays'] ?? 180).toString();
    final langLabel = (t['languageLabel'] ?? 'Bilingual (EN/HI)').toString();
    final hasFolders = folderCnt > 0 || testCnt > 0 || mcqCnt == 0;
    final badge = _testTypeBadgeInfo(t['testType']?.toString());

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
                    decoration: BoxDecoration(color: badge.color, borderRadius: BorderRadius.circular(8)),
                    child: Text(badge.label, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w900)),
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
                        '${t['teacherName'] ?? 'TutorSetu Official'} • ${t['subject'] ?? ''} • $validityDays d • $langLabel',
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
                if (!isFree && origPrice != null && origPrice > price)
                  Text(
                    'MRP ₹${origPrice.toStringAsFixed(0)}  ->  ₹${price.toStringAsFixed(0)}',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: TutorSetuTheme.successGreen),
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
                              payeeType: 'Admin',
                              payeeTeacherId: (t['teacherId'] as num?)?.toInt(),
                              itemType: 'MockTest',
                              itemId: tid,
                              itemTitle: (t['title'] ?? 'Test Series').toString(),
                              amount: price,
                            );
                            if (ok) _loadData();
                          }
                        },
                        child: Text(unlocked ? (hasFolders ? 'Open Free' : 'Start Test') : 'Buy ₹${price.toStringAsFixed(0)}'),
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
