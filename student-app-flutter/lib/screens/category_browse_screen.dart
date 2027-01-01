import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/upi_payment_sheet.dart';
import 'batch_detail_screen.dart';
import 'mock_test_quiz_screen.dart';
import 'test_series_detail_screen.dart';

class CategoryBrowseScreen extends StatefulWidget {
  final String title;
  final String category;
  final String? subCategory;

  const CategoryBrowseScreen({
    super.key,
    required this.title,
    required this.category,
    this.subCategory,
  });

  @override
  State<CategoryBrowseScreen> createState() => _CategoryBrowseScreenState();
}

class _CategoryBrowseScreenState extends State<CategoryBrowseScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  bool _loading = true;
  List<Map<String, dynamic>> _batches = [];
  List<Map<String, dynamic>> _tests = [];
  final Set<int> _enrolledBatchIds = {};
  final Set<String> _unlockedKeys = {};

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await Future.wait([
      ApiService.getActiveBatches(category: widget.category, subCategory: widget.subCategory),
      ApiService.getPremiumBatches(audience: 'student', category: widget.category, subCategory: widget.subCategory),
      ApiService.getMockTests(category: widget.category, subCategory: widget.subCategory),
      ApiService.getPremiumMockTests(audience: 'student', category: widget.category, subCategory: widget.subCategory),
      ApiService.getMySubscriptions(),
    ]);
    if (!mounted) return;

    final batchMap = <int, Map<String, dynamic>>{};
    for (final raw in [...(res[1]), ...(res[0])]) {
      if (raw is Map) {
        final m = Map<String, dynamic>.from(raw);
        final id = ((m['id'] ?? 0) as num).toInt();
        if (id > 0) batchMap[id] = m;
      }
    }

    final testMap = <int, Map<String, dynamic>>{};
    for (final raw in [...(res[3]), ...(res[2])]) {
      if (raw is Map) {
        final m = Map<String, dynamic>.from(raw);
        final id = ((m['id'] ?? 0) as num).toInt();
        if (id > 0) testMap[id] = m;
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
      _batches = batchMap.values.toList();
      _tests = testMap.values.toList();
      _loading = false;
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
      _load();
      return;
    }

    final ok = await showUpiPaymentSheet(
      context,
      payeeType: b['isPremium'] == true ? 'Admin' : 'Teacher',
      payeeTeacherId: tid,
      itemType: 'Batch',
      itemId: bid,
      itemTitle: (b['title'] ?? 'Course Batch').toString(),
      amount: fee,
    );
    if (ok) _load();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLanguageController.t;
    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          bottom: TabBar(
            controller: _tabCtrl,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: TutorSetuTheme.saffronOrange,
            tabs: [
              Tab(text: '${t('Batches & Courses', 'बैच और कोर्स')} (${_batches.length})'),
              Tab(text: '${t('Test Series', 'टेस्ट सीरीज')} (${_tests.length})'),
            ],
          ),
        ),
        body: _loading
            ? const Padding(padding: EdgeInsets.all(16), child: ShimmerListPlaceholder(count: 3))
            : TabBarView(
                controller: _tabCtrl,
                children: [
                  _buildBatchesTab(),
                  _buildTestsTab(),
                ],
              ),
      ),
    );
  }

  Widget _buildBatchesTab() {
    if (_batches.isEmpty) {
      return EmptyStateIllustration(
        icon: Icons.live_tv_outlined,
        title: 'No Batches Found for ${widget.title}',
        subtitle: 'Teachers are adding batches for ${widget.title} soon.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(14),
        itemCount: _batches.length,
        itemBuilder: (_, i) {
          final b = _batches[i];
          final bid = ((b['id'] ?? 0) as num).toInt();
          final fee = ((b['monthlyFee'] ?? 0) as num).toDouble();
          final isFree = fee <= 0 || b['isFree'] == true;
          final enrolled = isFree || _enrolledBatchIds.contains(bid) || _unlockedKeys.contains('Batch_$bid');
          final customThumb = ApiService.resolveMediaUrl(b['thumbnailUrl']?.toString());
          final ytFallback = resolveVideoThumbnailUrl(null, b['youtubeVideoId']?.toString());
          final displayThumb = customThumb.isNotEmpty ? customThumb : (ytFallback ?? '');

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
                        child: displayThumb.isNotEmpty
                            ? Image.network(displayThumb, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _batchFallback(b))
                            : _batchFallback(b),
                      ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: isFree ? TutorSetuTheme.successGreen : TutorSetuTheme.saffronOrange,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(isFree ? 'FREE' : '₹${fee.toStringAsFixed(0)}/mo', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12)),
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
                      Text((b['title'] ?? '').toString(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          TutorAvatar(name: (b['teacherName'] ?? 'T').toString(), photoUrl: b['teacherPhotoUrl']?.toString(), radius: 14),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${b['teacherName'] ?? 'Verified Teacher'} • ${b['subject'] ?? ''} • ${b['subCategoryName'] ?? b['classGrade'] ?? ''}',
                              style: const TextStyle(fontSize: 12.5, color: TutorSetuTheme.textMuted, fontWeight: FontWeight.w600),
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
                              style: ElevatedButton.styleFrom(backgroundColor: enrolled ? TutorSetuTheme.successGreen : TutorSetuTheme.saffronOrange),
                              onPressed: enrolled
                                  ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => BatchDetailScreen(batchId: bid, initialBatch: b)))
                                  : () => _enrollOrBuyBatch(b),
                              child: Text(enrolled ? (isFree ? 'Open Free Batch' : 'Enrolled ✓') : 'Buy ₹${fee.toStringAsFixed(0)}'),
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
        },
      ),
    );
  }

  Widget _buildTestsTab() {
    if (_tests.isEmpty) {
      return EmptyStateIllustration(
        icon: Icons.quiz_outlined,
        title: 'No Test Series Found for ${widget.title}',
        subtitle: 'Check again soon for new mock tests & PYQs in ${widget.title}.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(14),
        itemCount: _tests.length,
        itemBuilder: (_, i) {
          final t = _tests[i];
          final tid = ((t['id'] ?? 0) as num).toInt();
          final price = ((t['price'] ?? 0) as num).toDouble();
          final isFree = t['isFree'] == true || price <= 0;
          final unlocked = isFree || _unlockedKeys.contains('MockTest_$tid');
          final thumb = ApiService.resolveMediaUrl(t['thumbnailUrl']?.toString());

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (thumb.isNotEmpty)
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.network(thumb, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox()),
                  ),
                ListTile(
                  contentPadding: const EdgeInsets.all(14),
                  title: Text((t['title'] ?? 'Mock Test').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  subtitle: Text('${t['subject'] ?? ''} • ${t['subCategoryName'] ?? t['classGrade'] ?? ''} • ${t['durationMinutes'] ?? 30} mins • ${isFree ? 'FREE' : '₹${price.toStringAsFixed(0)}'}'),
                  trailing: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: unlocked ? TutorSetuTheme.successGreen : TutorSetuTheme.saffronOrange),
                    onPressed: () async {
                      if (unlocked) {
                        final hasFolders = ((t['folderCount'] ?? 0) as num) > 0 || ((t['testCount'] ?? 0) as num) > 0 || ((t['questionCount'] ?? 0) as num) == 0;
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => hasFolders
                                ? TestSeriesDetailScreen(seriesId: tid, initialSeries: t)
                                : MockTestQuizScreen(
                                    testId: tid,
                                    title: (t['title'] ?? 'Test').toString(),
                                    durationMinutes: ((t['durationMinutes'] ?? 30) as num).toInt(),
                                  ),
                          ),
                        );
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
                        if (ok) _load();
                      }
                    },
                    child: Text(unlocked ? 'Start Test' : 'Buy ₹${price.toStringAsFixed(0)}'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _batchFallback(Map<String, dynamic> b) {
    return Container(
      decoration: const BoxDecoration(gradient: TutorSetuTheme.heroGradient),
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cast_for_education_rounded, color: Colors.white, size: 38),
            const SizedBox(height: 6),
            Text((b['subject'] ?? widget.title).toString(), style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.w800, fontSize: 13)),
            Text((b['title'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
          ],
        ),
      ),
    );
  }
}
