import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../data/exam_taxonomy.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'manage_test_series_folders_screen.dart';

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
    setState(() => _loading = true);
    final res = await Future.wait([
      TeacherApiService.getMyBatches(),
      TeacherApiService.getPremiumBatches(audience: 'teacher'),
      TeacherApiService.getMyMockTests(),
      TeacherApiService.getPremiumMockTests(audience: 'teacher'),
      TeacherApiService.getCatalogTaxonomyTree(scope: widget.isTestSeries ? 'TEST_SERIES' : 'BATCH'),
    ]);
    if (!mounted) return;

    final bMap = <int, Map<String, dynamic>>{};
    for (final raw in [...(res[1] as List), ...(res[0] as List)]) {
      if (raw is Map) {
        final m = Map<String, dynamic>.from(raw);
        final id = ((m['id'] ?? 0) as num).toInt();
        if (id > 0) bMap[id] = m;
      }
    }
    final tMap = <int, Map<String, dynamic>>{};
    for (final raw in [...(res[3] as List), ...(res[2] as List)]) {
      if (raw is Map) {
        final m = Map<String, dynamic>.from(raw);
        final id = ((m['id'] ?? 0) as num).toInt();
        if (id > 0) tMap[id] = m;
      }
    }

    final liveTree = DynamicTaxonomyNode.fromApiTree(res[4] as List);
    final nextRoots = liveTree.isNotEmpty ? liveTree : DynamicTaxonomyNode.fallbackTree();
    final nextTabIdx = _tabIndex.clamp(0, nextRoots.length - 1);
    final nextPath = _rebindDrillPath(nextRoots, nextTabIdx, _drillPath);

    setState(() {
      _rootTabs = nextRoots;
      _tabIndex = nextTabIdx;
      _drillPath = nextPath;
      _batches = bMap.values.toList();
      _tests = tMap.values.toList();
      _loading = false;
    });
  }

  DynamicTaxonomyNode get _curRoot => _rootTabs[_tabIndex.clamp(0, _rootTabs.length - 1)];
  DynamicTaxonomyNode get _curNode => _drillPath.isEmpty ? _curRoot : _drillPath.last;
  bool get _isLeafReached => _drillPath.isNotEmpty && _curNode.children.isEmpty;

  String get _fullTaxonomyPath => [_curRoot.name, ..._drillPath.map((n) => n.name)].join(' > ');

  void _openSubmitProposalModal() {
    final l1Title = _drillPath.isNotEmpty ? _drillPath[0].name : _curRoot.name;
    final l2Title = _drillPath.length >= 2 ? _drillPath[1].name : _curNode.name;
    final stageTitle = _curNode.name;
    final fullPath = _fullTaxonomyPath;

    final titleCtrl = TextEditingController();
    final subjCtrl = TextEditingController(text: 'General');
    final feeCtrl = TextEditingController(text: widget.isTestSeries ? '199' : '499');
    final schedCtrl = TextEditingController(text: widget.isTestSeries ? 'Bilingual (EN/HI)' : 'Daily 7 PM Live + Notes');
    final validityCtrl = TextEditingController(text: '180');
    final thumbCtrl = TextEditingController();
    String testType = 'FULL_LENGTH_MOCK';
    bool isFree = false;
    bool submitting = false;
    String? thumbName;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.isTestSeries ? 'Submit Premium Test Series Proposal' : 'Submit Premium Batch Proposal',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: TutorSetuTeacherTheme.saffronOrange.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('Folder: $fullPath', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: TutorSetuTeacherTheme.saffronOrange)),
                  ),
                  const SizedBox(height: 12),
                  TextField(controller: titleCtrl, decoration: InputDecoration(labelText: widget.isTestSeries ? 'Test Series Title *' : 'Batch Title *')),
                  const SizedBox(height: 10),
                  if (widget.isTestSeries) ...[
                    DropdownButtonFormField<String>(
                      initialValue: testType,
                      decoration: const InputDecoration(labelText: 'Test Type'),
                      items: const [
                        DropdownMenuItem(value: 'FULL_LENGTH_MOCK', child: Text('Full-Length Mock Test')),
                        DropdownMenuItem(value: 'CHAPTER_WISE', child: Text('Chapter-wise Test')),
                        DropdownMenuItem(value: 'PYQ', child: Text('Previous Year (PYQ)')),
                        DropdownMenuItem(value: 'WEEKLY_TEST', child: Text('Weekly Test')),
                      ],
                      onChanged: (v) => setModalState(() => testType = v ?? 'FULL_LENGTH_MOCK'),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(controller: subjCtrl, decoration: const InputDecoration(labelText: 'Subject *')),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Offer for FREE (₹0)', style: TextStyle(fontWeight: FontWeight.w700)),
                    value: isFree,
                    activeThumbColor: TutorSetuTeacherTheme.successGreen,
                    onChanged: (v) => setModalState(() {
                      isFree = v;
                      if (v) feeCtrl.text = '0';
                    }),
                  ),
                  if (!isFree) ...[
                    TextField(controller: feeCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.isTestSeries ? 'Price (₹)' : 'Monthly Fee (₹)')),
                    const SizedBox(height: 10),
                  ],
                  if (widget.isTestSeries) ...[
                    TextField(controller: validityCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Validity (Days)')),
                    const SizedBox(height: 10),
                    TextField(controller: schedCtrl, decoration: const InputDecoration(labelText: 'Language (e.g. Bilingual EN/HI)')),
                  ] else
                    TextField(controller: schedCtrl, decoration: const InputDecoration(labelText: 'Schedule / Validity')),
                  const SizedBox(height: 10),
                  TextField(controller: thumbCtrl, decoration: const InputDecoration(labelText: 'Custom 16:9 Thumbnail URL (optional)')),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png'], withData: true);
                      if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                      final f = picked.files.first;
                      final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'materials');
                      setModalState(() {
                        thumbCtrl.text = (res['url'] ?? '').toString();
                        thumbName = f.name;
                      });
                    },
                    icon: const Icon(Icons.image_outlined),
                    label: Text(thumbName ?? 'Upload 16:9 Thumbnail Image'),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.saffronOrange),
                    onPressed: submitting
                        ? null
                        : () async {
                            if (titleCtrl.text.trim().isEmpty) return;
                            setModalState(() => submitting = true);
                            final priceVal = isFree ? 0.0 : (double.tryParse(feeCtrl.text.trim()) ?? 0.0);
                            if (widget.isTestSeries) {
                              await TeacherApiService.createMockTest({
                                'title': titleCtrl.text.trim(),
                                'subject': subjCtrl.text.trim(),
                                'classGrade': stageTitle,
                                'categoryName': l1Title,
                                'subCategoryName': l2Title,
                                'taxonomyPath': fullPath,
                                'testType': testType,
                                'durationMinutes': 30,
                                'totalMarks': 50,
                                'validityDays': int.tryParse(validityCtrl.text.trim()) ?? 180,
                                'languageLabel': schedCtrl.text.trim().isNotEmpty ? schedCtrl.text.trim() : 'Bilingual (EN/HI)',
                                'price': priceVal,
                                'isFree': isFree || priceVal <= 0,
                                'thumbnailUrl': thumbCtrl.text.trim().isNotEmpty ? thumbCtrl.text.trim() : null,
                                'syllabusSummary': schedCtrl.text.trim(),
                                'requestPremium': true,
                              });
                            } else {
                              await TeacherApiService.createBatch({
                                'title': titleCtrl.text.trim(),
                                'subject': subjCtrl.text.trim(),
                                'classGrade': stageTitle,
                                'categoryName': l1Title,
                                'subCategoryName': l2Title,
                                'taxonomyPath': fullPath,
                                'monthlyFee': priceVal,
                                'isFree': isFree || priceVal <= 0,
                                'scheduleText': schedCtrl.text.trim(),
                                'maxStudents': 100,
                                'thumbnailUrl': thumbCtrl.text.trim().isNotEmpty ? thumbCtrl.text.trim() : null,
                                'requestPremium': true,
                              });
                            }
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            _loadData();
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(backgroundColor: TutorSetuTeacherTheme.successGreen, content: Text('Premium proposal submitted for Admin approval!')),
                              );
                            }
                          },
                    child: Text(submitting ? 'Submitting...' : 'Submit for Admin Approval'),
                  ),
                ],
              ),
            ),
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
                  t('Exam & Class Folder Explorer', 'परीक्षा और कक्षा फ़ोल्डर एक्सप्लोरर'),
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
                // Segment Pill Tab Switcher (Dynamic Root Tabs)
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

  Widget _buildRootTabChip(int i, bool isDark, {bool fixedPadding = false}) {
    final active = _tabIndex == i;
    return GestureDetector(
      onTap: () => setState(() {
        _tabIndex = i;
        _drillPath = [];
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
        onTap: () => setState(() => _drillPath = []),
      ),
      for (int i = 0; i < _drillPath.length; i++)
        (
          label: _drillPath[i].name,
          onTap: () => setState(() => _drillPath = _drillPath.sublist(0, i + 1)),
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
          : 'View or submit proposals';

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
          onTap: () => setState(() => _drillPath = [..._drillPath, node]),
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
                }),
              ),
            )),
        const SizedBox(height: 12),
      ],
      Text('${widget.isTestSeries ? 'Test Series' : 'Batches'} (${matchingItems.length})', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
      const SizedBox(height: 8),
      ...matchingItems.map(_buildProposalCard),
    ];
  }

  List<Widget> _buildLeafListings() {
    final matching = (widget.isTestSeries ? _tests : _batches)
        .where((it) => itemMatchesDynamicPath(it, _curRoot, _drillPath))
        .toList();

    return [
      SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: TutorSetuTeacherTheme.saffronOrange,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onPressed: _openSubmitProposalModal,
          child: Text(
            widget.isTestSeries ? '+ Submit New Premium Test Series' : '+ Submit New Premium Batch Proposal',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5),
          ),
        ),
      ),
      const SizedBox(height: 14),
      if (_loading)
        const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
      else if (matching.isEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Text(
              'No ${widget.isTestSeries ? 'test series' : 'batches'} in "$_fullTaxonomyPath" yet. Tap the orange button above to submit one!',
              style: const TextStyle(fontSize: 13),
            ),
          ),
        )
      else
        ...matching.map(_buildProposalCard),
    ];
  }

  Widget _buildProposalCard(Map<String, dynamic> it) {
    final id = ((it['id'] ?? 0) as num).toInt();
    final isApproved = it['isPremium'] == true || it['promotionStatus'] == 'approved';
    final isPending = !isApproved && it['promotionStatus'] == 'pending';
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
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: const Color(0xFF1652E6).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
                      child: Text(
                        widget.isTestSeries ? 'TEST SERIES' : 'PREMIUM BATCH',
                        style: const TextStyle(color: Color(0xFF1652E6), fontSize: 10.5, fontWeight: FontWeight.w900),
                      ),
                    ),
                    const SizedBox(width: 6),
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
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: isApproved
                            ? TutorSetuTeacherTheme.successGreen.withValues(alpha: 0.14)
                            : isPending
                                ? TutorSetuTeacherTheme.saffronOrange.withValues(alpha: 0.14)
                                : Colors.grey.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isApproved ? 'Admin Approved ✓' : isPending ? 'Pending Review' : 'Standard',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: isApproved ? TutorSetuTeacherTheme.successGreen : isPending ? TutorSetuTeacherTheme.saffronOrange : Colors.grey,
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
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (widget.isTestSeries && id > 0)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.navyBlue),
                        onPressed: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => ManageTestSeriesFoldersScreen(seriesId: id, initialSeries: it)),
                          );
                          _loadData();
                        },
                        icon: const Icon(Icons.folder_copy_outlined, size: 16),
                        label: const Text('Manage Folders & Tests', style: TextStyle(fontSize: 12.5)),
                      ),
                    if (!isApproved && !isPending && id > 0)
                      OutlinedButton.icon(
                        onPressed: () async {
                          final res = await TeacherApiService.requestPremiumListing(widget.isTestSeries ? 'mocktest' : 'batch', id);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text((res['message'] ?? 'Requested!').toString())));
                            _loadData();
                          }
                        },
                        icon: const Icon(Icons.workspace_premium_outlined, size: 17),
                        label: const Text('Submit for Admin Premium Approval'),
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
}
