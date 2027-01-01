import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/upi_payment_sheet.dart';
import 'mock_test_quiz_screen.dart';

class TestSeriesDetailScreen extends StatefulWidget {
  final int seriesId;
  final Map<String, dynamic>? initialSeries;

  const TestSeriesDetailScreen({
    super.key,
    required this.seriesId,
    this.initialSeries,
  });

  @override
  State<TestSeriesDetailScreen> createState() => _TestSeriesDetailScreenState();
}

class _TestSeriesDetailScreenState extends State<TestSeriesDetailScreen> {
  bool _loading = true;
  Map<String, dynamic> _series = {};
  bool _isSubscribed = false;
  List<dynamic> _folders = [];
  List<dynamic> _standaloneTests = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialSeries != null) {
      _series = Map<String, dynamic>.from(widget.initialSeries!);
    }
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() => _loading = true);
    final res = await ApiService.getTestSeriesDetail(widget.seriesId);
    if (!mounted) return;
    setState(() {
      if (res['series'] is Map) _series = Map<String, dynamic>.from(res['series'] as Map);
      _isSubscribed = res['isSubscribed'] == true;
      _folders = (res['folders'] as List<dynamic>?) ?? [];
      _standaloneTests = (res['standaloneTests'] as List<dynamic>?) ?? [];
      _loading = false;
    });
  }

  Future<void> _subscribeOrUnlock() async {
    final price = ((_series['price'] ?? 0) as num).toDouble();
    final isFree = price <= 0 || _series['isFree'] == true;
    final title = (_series['title'] ?? 'Test Series').toString();
    final tid = (_series['teacherId'] as num?)?.toInt();

    if (isFree) {
      await ApiService.subscribeItem(
        itemType: 'MockTest',
        itemId: widget.seriesId,
        teacherId: tid,
        itemTitle: title,
        amountPaid: 0,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: TutorSetuTheme.successGreen, content: Text('Unlocked $title for Free!')),
      );
      _loadDetail();
      return;
    }

    final ok = await showUpiPaymentSheet(
      context,
      payeeType: _series['isPremium'] == true ? 'Admin' : 'Teacher',
      payeeTeacherId: tid,
      itemType: 'MockTest',
      itemId: widget.seriesId,
      itemTitle: title,
      amount: price,
    );
    if (ok) _loadDetail();
  }

  void _openTest(Map<String, dynamic> testMap, bool parentFree) {
    final unlocked = parentFree || _isSubscribed || testMap['isFree'] == true || testMap['isFreePreview'] == true;
    if (!unlocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(backgroundColor: TutorSetuTheme.saffronOrange, content: Text('Subscribe to this Test Series to unlock all tests.')),
      );
      _subscribeOrUnlock();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MockTestQuizScreen(
          testId: ((testMap['id'] ?? widget.seriesId) as num).toInt(),
          title: (testMap['title'] ?? 'Mock Test').toString(),
          durationMinutes: ((testMap['durationMinutes'] ?? 30) as num).toInt(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = (_series['title'] ?? 'Test Series').toString();
    final subject = (_series['subject'] ?? '').toString();
    final cls = (_series['subCategoryName'] ?? _series['classGrade'] ?? '').toString();
    final price = ((_series['price'] ?? 0) as num).toDouble();
    final isFree = price <= 0 || _series['isFree'] == true;
    final bannerThumb = ApiService.resolveMediaUrl(_series['thumbnailUrl']?.toString());
    final validityDays = (_series['validityDays'] ?? 180).toString();
    final langLabel = (_series['languageLabel'] ?? 'Bilingual (EN/HI)').toString();
    final standaloneMcqs = ((_series['questionCount'] ?? 0) as num).toInt();

    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _loadDetail)],
        ),
        bottomNavigationBar: _loading
            ? null
            : SafeArea(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 8)],
                  ),
                  child: Row(
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Test Series Access', style: TextStyle(fontSize: 11, color: TutorSetuTheme.textMuted)),
                          Text(
                            isFree ? 'FREE' : '₹${price.toStringAsFixed(0)}',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: isFree ? TutorSetuTheme.successGreen : TutorSetuTheme.navyBlue),
                          ),
                        ],
                      ),
                      const Spacer(),
                      if (_isSubscribed || isFree)
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTheme.successGreen),
                          onPressed: standaloneMcqs > 0 && _folders.isEmpty
                              ? () => _openTest(_series, isFree)
                              : (_isSubscribed ? null : _subscribeOrUnlock),
                          icon: const Icon(Icons.verified_rounded, size: 18),
                          label: Text(standaloneMcqs > 0 && _folders.isEmpty ? 'Start Test' : 'Unlocked ✓'),
                        )
                      else
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTheme.saffronOrange),
                          onPressed: _subscribeOrUnlock,
                          icon: const Icon(Icons.lock_open_rounded, size: 18),
                          label: Text('Subscribe ₹${price.toStringAsFixed(0)}'),
                        ),
                    ],
                  ),
                ),
              ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : DefaultTabController(
                length: 2,
                child: NestedScrollView(
                  headerSliverBuilder: (_, __) => [
                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AspectRatio(
                            aspectRatio: 16 / 9,
                            child: bannerThumb.isNotEmpty
                                ? Image.network(bannerThumb, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _bannerFallback(title, subject, cls))
                                : _bannerFallback(title, subject, cls),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    TutorAvatar(
                                      name: (_series['teacherName'] ?? 'T').toString(),
                                      photoUrl: _series['teacherPhotoUrl']?.toString(),
                                      radius: 16,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '${_series['teacherName'] ?? 'TutorSetu Faculty'} • $subject • $cls',
                                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: TutorSetuTheme.saffronOrange),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    _pill('Validity: $validityDays days'),
                                    _pill(langLabel),
                                    _pill('${_folders.length} Folders'),
                                  ],
                                ),
                                if ((_series['syllabusSummary'] ?? '').toString().isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(_series['syllabusSummary'].toString(), style: const TextStyle(fontSize: 13)),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _TsTabHeaderDelegate(
                        Container(
                          color: TutorSetuTheme.navyBlue,
                          child: const TabBar(
                            labelColor: Colors.white,
                            unselectedLabelColor: Colors.white70,
                            indicatorColor: TutorSetuTheme.saffronOrange,
                            tabs: [
                              Tab(text: 'Folders & Tests'),
                              Tab(text: 'Overview'),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  body: TabBarView(
                    children: [
                      _buildFoldersAndTests(isFree, standaloneMcqs),
                      ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Text('Exam Path: ${_series['taxonomyPath'] ?? _series['categoryName'] ?? cls}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          Text('Subject: $subject'),
                          const SizedBox(height: 6),
                          Text('Language: $langLabel'),
                          const SizedBox(height: 6),
                          Text('Validity: $validityDays days'),
                          if ((_series['syllabusSummary'] ?? '').toString().isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(_series['syllabusSummary'].toString()),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildFoldersAndTests(bool isFree, int standaloneMcqs) {
    if (_folders.isEmpty && _standaloneTests.isEmpty) {
      if (standaloneMcqs > 0 || (_series['testPdfUrl'] ?? '').toString().isNotEmpty) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _testTile(_series, isFree),
          ],
        );
      }
      return const Center(child: Text('No folders or mock tests added in this series yet.'));
    }

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        ..._folders.asMap().entries.map((entry) {
          final idx = entry.key;
          final f = Map<String, dynamic>.from(entry.value as Map);
          final tests = (f['tests'] as List<dynamic>?) ?? [];
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ExpansionTile(
              initiallyExpanded: idx == 0,
              leading: TutorSetuThumbBox(
                customThumb: f['thumbnailUrl']?.toString(),
                width: 80,
                height: 45,
                fallbackIcon: Icons.folder_rounded,
                showPlayOverlay: false,
                badgeText: '${tests.length}',
              ),
              title: Text((f['folderName'] ?? 'Folder').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
              subtitle: Text('${tests.length} Test${tests.length == 1 ? '' : 's'}', style: const TextStyle(fontSize: 12)),
              children: tests.isEmpty
                  ? [const Padding(padding: EdgeInsets.all(12), child: Text('No tests in this folder yet.'))]
                  : tests.map((raw) => _testTile(Map<String, dynamic>.from(raw as Map), isFree)).toList(),
            ),
          );
        }),
        ..._standaloneTests.map((raw) => _testTile(Map<String, dynamic>.from(raw as Map), isFree)),
      ],
    );
  }

  Widget _testTile(Map<String, dynamic> it, bool parentFree) {
    final unlocked = parentFree || _isSubscribed || it['isFree'] == true || it['isFreePreview'] == true;
    final dur = (it['durationMinutes'] ?? 30).toString();
    final mcqs = ((it['questionCount'] ?? 0) as num).toInt();
    final hasPdf = (it['testPdfUrl'] ?? '').toString().isNotEmpty;

    return InkWell(
      onTap: () => _openTest(it, parentFree),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            TutorSetuThumbBox(
              customThumb: it['thumbnailUrl']?.toString(),
              width: 104,
              height: 58,
              fallbackIcon: Icons.quiz_rounded,
              showPlayOverlay: false,
              badgeText: '$dur min',
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text((it['title'] ?? 'Mock Test').toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  const SizedBox(height: 4),
                  Text(
                    '$mcqs MCQs${hasPdf ? ' • PDF' : ''} • ${it['isFree'] == true || parentFree ? 'FREE' : (it['isFreePreview'] == true ? 'FREE PREVIEW' : (unlocked ? 'Unlocked ✓' : 'Paid 🔒'))}',
                    style: TextStyle(fontSize: 11.5, color: unlocked ? TutorSetuTheme.successGreen : TutorSetuTheme.saffronOrange, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            Icon(unlocked ? Icons.play_circle_fill_rounded : Icons.lock_outline, color: unlocked ? TutorSetuTheme.navyBlue : Colors.grey),
          ],
        ),
      ),
    );
  }

  Widget _pill(String txt) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: TutorSetuTheme.navyBlue.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(6)),
      child: Text(txt, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }

  Widget _bannerFallback(String title, String subject, String cls) {
    return Container(
      decoration: const BoxDecoration(gradient: TutorSetuTheme.heroGradient),
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.quiz_rounded, color: Colors.white, size: 40),
            const SizedBox(height: 6),
            Text(subject, style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.w800)),
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
          ],
        ),
      ),
    );
  }
}

class _TsTabHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  _TsTabHeaderDelegate(this.child);

  @override
  double get minExtent => 48;
  @override
  double get maxExtent => 48;
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => child;
  @override
  bool shouldRebuild(covariant _TsTabHeaderDelegate oldDelegate) => false;
}
