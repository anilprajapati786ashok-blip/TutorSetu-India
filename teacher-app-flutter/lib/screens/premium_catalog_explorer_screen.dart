import 'package:flutter/material.dart';
import '../data/exam_taxonomy.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class PremiumCatalogExplorerScreen extends StatefulWidget {
  final bool isTestSeries;
  final int initialTabIndex;

  const PremiumCatalogExplorerScreen({
    super.key,
    this.isTestSeries = false,
    this.initialTabIndex = 0,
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
  List<Map<String, dynamic>> _batches = [];
  List<Map<String, dynamic>> _tests = [];

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTabIndex.clamp(0, _rootTabs.length - 1);
    _loadData();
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
      // Strictly browse Admin-only official Premium Catalog (Read-Only mode in Teacher App)
      final res = await Future.wait([
        TeacherApiService.getPremiumBatches(audience: 'teacher'),
        TeacherApiService.getPremiumMockTests(audience: 'teacher'),
        TeacherApiService.getCatalogTaxonomyTree(scope: widget.isTestSeries ? 'TEST_SERIES' : 'BATCH'),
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

      final liveTree = DynamicTaxonomyNode.fromApiTree(res[2]);
      final nextRoots = liveTree.isNotEmpty ? liveTree : DynamicTaxonomyNode.fallbackTree();
      final nextTabIdx = _tabIndex.clamp(0, nextRoots.length - 1);
      final nextPath = _rebindDrillPath(nextRoots, nextTabIdx, _drillPath);

      setState(() {
        _rootTabs = nextRoots;
        _tabIndex = nextTabIdx;
        _drillPath = nextPath;
        _batches = bMap.values.toList();
        _tests = tMap.values.toList();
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

  String get _fullTaxonomyPath => [_curRoot.name, ..._drillPath.map((n) => n.name)].join(' > ');

  void _showReadOnlyStudySheet(Map<String, dynamic> it) {
    final folders = (it['folders'] as List<dynamic>?) ?? [];
    final fee = ((it['monthlyFee'] ?? it['price'] ?? 0) as num).toDouble();
    final isFree = fee <= 0 || it['isFree'] == true;
    final thumbUrl = TeacherApiService.resolveFileUrl(it['thumbnailUrl']?.toString());

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.all(18),
            children: [
              if (thumbUrl.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.network(thumbUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox()),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(color: TutorSetuTeacherTheme.navyBlue.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                    child: const Text('OFFICIAL ADMIN CATALOG • READ-ONLY', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: (isFree ? TutorSetuTeacherTheme.successGreen : TutorSetuTeacherTheme.saffronOrange).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      isFree ? 'FREE' : '₹${fee.toStringAsFixed(0)}',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: isFree ? TutorSetuTeacherTheme.successGreen : TutorSetuTeacherTheme.saffronOrange),
                    ),
                  ),
                  if (widget.isTestSeries)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(color: const Color(0xFF1652E6).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                      child: Text(formatTestTypeLabel(it['testType']?.toString()), style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF1652E6))),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text((it['title'] ?? '').toString(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                '${it['subject'] ?? ''} • ${it['taxonomyPath'] ?? it['subCategoryName'] ?? it['classGrade'] ?? ''}',
                style: const TextStyle(fontSize: 12.5, color: TutorSetuTeacherTheme.textMuted),
              ),
              if ((it['description'] ?? it['syllabusSummary'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text((it['description'] ?? it['syllabusSummary']).toString(), style: const TextStyle(fontSize: 13)),
              ],
              const Divider(height: 22),
              Text(
                widget.isTestSeries ? 'Folders & Tests (${folders.length})' : 'Subject Folders & Syllabus (${folders.length})',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
              ),
              const SizedBox(height: 8),
              if (folders.isEmpty)
                const Text('Syllabus folders will appear here once published by Admin.', style: TextStyle(fontSize: 12.5, color: TutorSetuTeacherTheme.textMuted))
              else
                ...folders.map((raw) {
                  final f = Map<String, dynamic>.from(raw as Map);
                  final children = ((widget.isTestSeries ? f['tests'] : f['items']) as List<dynamic>?) ?? [];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ExpansionTile(
                      title: Text((f['folderName'] ?? 'Folder').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                      subtitle: Text('${children.length} ${widget.isTestSeries ? 'Tests' : 'Classes / PDFs'}', style: const TextStyle(fontSize: 12)),
                      children: children.isEmpty
                          ? [const Padding(padding: EdgeInsets.all(10), child: Text('Empty folder'))]
                          : children.map((c) {
                              final cm = Map<String, dynamic>.from(c as Map);
                              return ListTile(
                                dense: true,
                                leading: Icon(
                                  widget.isTestSeries ? Icons.quiz_outlined : (cm['itemType'] == 'PDF' ? Icons.picture_as_pdf : Icons.play_circle_outline),
                                  size: 18,
                                  color: TutorSetuTeacherTheme.saffronOrange,
                                ),
                                title: Text((cm['title'] ?? '').toString(), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                subtitle: Text(
                                  widget.isTestSeries
                                      ? '${formatTestTypeLabel(cm['testType']?.toString())} • ${cm['durationMinutes'] ?? 30}m • ${cm['questionCount'] ?? 0} MCQs'
                                      : '${cm['itemType'] ?? 'Video'} • ${cm['durationMinutes'] ?? 45}m',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              );
                            }).toList(),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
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
                  t('Official Admin Catalog (Browse & Study)', 'आधिकारिक एडमिन कैटलॉग (केवल अध्ययन हेतु)'),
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
                          const Icon(Icons.wifi_off_rounded, size: 36, color: TutorSetuTeacherTheme.saffronOrange),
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
      onTap: () => setState(() {
        _tabIndex = i;
        _drillPath = [];
        _selectedTestCategory = 'All';
      }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(vertical: 10, horizontal: fixedPadding ? 12 : 6),
        decoration: BoxDecoration(
          color: active ? TutorSetuTeacherTheme.saffronOrange : Colors.transparent,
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
            color: active ? Colors.white : (isDark ? Colors.white70 : TutorSetuTeacherTheme.navyBlue),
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
                child: Icon(Icons.chevron_right_rounded, size: 18, color: TutorSetuTeacherTheme.saffronOrange),
              ),
            InkWell(
              onTap: crumbs[i].onTap,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: i == crumbs.length - 1
                      ? TutorSetuTeacherTheme.saffronOrange
                      : TutorSetuTeacherTheme.saffronOrange.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  crumbs[i].label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: i == crumbs.length - 1 ? Colors.white : TutorSetuTeacherTheme.saffronOrange,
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
    if (depth == 0) return TutorSetuTeacherTheme.saffronOrange;
    if (depth == 1) return const Color(0xFF1652E6);
    return TutorSetuTeacherTheme.successGreen;
  }

  IconData _folderIconForDepth(int depth) {
    if (depth == 0) return Icons.folder_copy_rounded;
    if (depth == 1) return Icons.folder_rounded;
    return Icons.layers_rounded;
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

  List<Widget> _buildFolderLevel() {
    final depth = _drillPath.length;
    final children = _curNode.children;
    final folderWidgets = children.map((node) {
      final accent = _folderColorForDepth(depth);
      final thumbUrl = TeacherApiService.resolveFileUrl(node.thumbnailUrl);
      final subCount = node.children.length;
      final subText = subCount > 0
          ? '$subCount Sub-folders${node.itemCount > 0 ? ' • ${node.itemCount} items' : ''}'
          : 'Browse official catalog';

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

    if (folderWidgets.isEmpty) {
      return _buildLeafListings();
    }
    return folderWidgets;
  }

  List<Widget> _buildSearchResults(String q) {
    final hits = searchDynamicTaxonomy(_rootTabs, q);
    final ql = q.toLowerCase();
    final matchingItems = (widget.isTestSeries ? _tests : _batches).where((it) {
      final hay = '${it['title'] ?? ''} ${it['subject'] ?? ''} ${it['classGrade'] ?? ''} ${it['categoryName'] ?? ''} ${it['subCategoryName'] ?? ''} ${it['taxonomyPath'] ?? ''}'.toLowerCase();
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
                  child: Icon(Icons.folder_open_rounded, color: TutorSetuTeacherTheme.saffronOrange, size: 20),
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
      Text('${widget.isTestSeries ? 'Official Test Series' : 'Official Batches'} (${matchingItems.length})', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
      const SizedBox(height: 8),
      if (matchingItems.isEmpty)
        const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No matching official courses or tests found.')))
      else
        ...matchingItems.map(_buildReadOnlyCard),
    ];
  }

  List<Widget> _buildLeafListings() {
    if (_loading) {
      return [const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))];
    }
    var matching = (widget.isTestSeries ? _tests : _batches)
        .where((it) => itemMatchesDynamicPath(it, _curRoot, _drillPath))
        .toList();

    if (widget.isTestSeries && _selectedTestCategory != 'All') {
      matching = matching.where((t) => normalizeTestTypeCode(t['testType']?.toString()) == _selectedTestCategory).toList();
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
                selectedColor: TutorSetuTeacherTheme.navyBlue,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : (Theme.of(context).brightness == Brightness.dark ? Colors.white70 : TutorSetuTeacherTheme.navyBlue),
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
      if (matching.isEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Text(
              'No official ${widget.isTestSeries ? 'test series' : 'batches'} in "$_fullTaxonomyPath" yet. Check back soon or publish your own in My Batches / Content Studio.',
              style: const TextStyle(fontSize: 13),
            ),
          ),
        )
      else
        ...matching.map(_buildReadOnlyCard),
    ];
  }

  Widget _buildReadOnlyCard(Map<String, dynamic> it) {
    final fee = ((it['monthlyFee'] ?? it['price'] ?? 0) as num).toDouble();
    final isFree = fee <= 0 || it['isFree'] == true;
    final thumbUrl = TeacherApiService.resolveFileUrl(it['thumbnailUrl']?.toString());

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (thumbUrl.isNotEmpty)
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.network(thumbUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox()),
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: const Color(0xFF1652E6).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
                      child: Text(
                        widget.isTestSeries ? formatTestTypeLabel(it['testType']?.toString()) : 'OFFICIAL PREMIUM BATCH',
                        style: const TextStyle(color: Color(0xFF1652E6), fontSize: 10.5, fontWeight: FontWeight.w900),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: (isFree ? TutorSetuTeacherTheme.successGreen : TutorSetuTeacherTheme.saffronOrange).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isFree ? 'FREE' : '₹${fee.toStringAsFixed(0)}',
                        style: TextStyle(
                          color: isFree ? TutorSetuTeacherTheme.successGreen : TutorSetuTeacherTheme.saffronOrange,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text((it['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                const SizedBox(height: 4),
                Text(
                  widget.isTestSeries
                      ? '${it['subject'] ?? ''} • ${isFree ? 'FREE' : '₹${fee.toStringAsFixed(0)}'} • ${it['validityDays'] ?? 180}d • ${it['languageLabel'] ?? 'Bilingual'} • ${it['folderCount'] ?? 0} Folders (${it['testCount'] ?? 0} Tests)'
                      : '${it['subject'] ?? ''} • ${isFree ? 'FREE' : '₹${fee.toStringAsFixed(0)}'} • ${it['taxonomyPath'] ?? it['subCategoryName'] ?? it['classGrade'] ?? ''}',
                  style: const TextStyle(fontSize: 12, color: TutorSetuTeacherTheme.textMuted),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _showReadOnlyStudySheet(it),
                    icon: const Icon(Icons.visibility_outlined, size: 17),
                    label: Text(widget.isTestSeries ? 'Browse Folders & Syllabus (Read-Only)' : 'Explore Batch Syllabus (Read-Only)'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
