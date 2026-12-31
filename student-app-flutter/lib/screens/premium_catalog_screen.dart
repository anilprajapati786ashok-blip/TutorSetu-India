import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/safe_youtube_player.dart';
import '../widgets/upi_payment_sheet.dart';
import 'mock_test_quiz_screen.dart';
import 'lecture_player_screen.dart';

class PremiumCatalogScreen extends StatefulWidget {
  final int initialTab; // 0 = Premium Batches, 1 = Premium Test Series
  const PremiumCatalogScreen({super.key, this.initialTab = 0});

  @override
  State<PremiumCatalogScreen> createState() => _PremiumCatalogScreenState();
}

class _PremiumCatalogScreenState extends State<PremiumCatalogScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  bool _loading = true;
  List<dynamic> _batches = [];
  List<dynamic> _tests = [];
  final Set<String> _unlockedKeys = {};

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this, initialIndex: widget.initialTab);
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
      ApiService.getPremiumBatches(audience: 'student'),
      ApiService.getPremiumMockTests(audience: 'student'),
      ApiService.getMySubscriptions(),
    ]);
    if (!mounted) return;
    final subs = res[2];
    _unlockedKeys.clear();
    for (final s in subs) {
      _unlockedKeys.add('${s['itemType']}_${s['itemId']}');
    }
    setState(() {
      _batches = res[0];
      _tests = res[1];
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: Scaffold(
        appBar: AppBar(
          title: Text(AppLanguageController.t('Premium Catalog', 'प्रीमियम कैटलॉग')),
          bottom: TabBar(
            controller: _tabCtrl,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: TutorSetuTheme.saffronOrange,
            tabs: [
              Tab(text: AppLanguageController.t('Premium Batches', 'प्रीमियम बैच')),
              Tab(text: AppLanguageController.t('Test Series', 'टेस्ट सीरीज')),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                controller: _tabCtrl,
                children: [
                  _buildBatchesList(),
                  _buildTestsList(),
                ],
              ),
      ),
    );
  }

  Widget _buildBatchesList() {
    if (_batches.isEmpty) {
      return Center(child: Text(AppLanguageController.t('No Premium Batches published yet.', 'अभी कोई प्रीमियम बैच उपलब्ध नहीं है।')));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(14),
        itemCount: _batches.length,
        itemBuilder: (_, i) {
          final b = Map<String, dynamic>.from(_batches[i] as Map);
          final bid = ((b['id'] ?? 0) as num).toInt();
          final fee = ((b['monthlyFee'] ?? 0) as num).toDouble();
          final isFree = fee <= 0;
          final unlocked = isFree || _unlockedKeys.contains('Batch_$bid');
          final folders = (b['folders'] as List?) ?? [];
          final thumbUrl = ApiService.resolveMediaUrl(b['thumbnailUrl']?.toString());

          return Card(
            margin: const EdgeInsets.only(bottom: 14),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: thumbUrl.isNotEmpty
                      ? Image.network(
                          thumbUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            decoration: const BoxDecoration(gradient: TutorSetuTheme.heroGradient),
                            child: Center(child: Icon(Icons.workspace_premium_rounded, color: Colors.white.withValues(alpha: 0.9), size: 42)),
                          ),
                        )
                      : Container(
                          decoration: const BoxDecoration(gradient: TutorSetuTheme.heroGradient),
                          child: Center(child: Icon(Icons.workspace_premium_rounded, color: Colors.white.withValues(alpha: 0.9), size: 42)),
                        ),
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
                        decoration: BoxDecoration(
                          color: const Color(0xFF1652E6).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text('${b['categoryName'] ?? 'Premium'} • ${b['subject']}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF1652E6))),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: (isFree ? TutorSetuTheme.successGreen : TutorSetuTheme.saffronOrange).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(isFree ? 'FREE' : '₹${fee.toStringAsFixed(0)}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: isFree ? TutorSetuTheme.successGreen : TutorSetuTheme.saffronOrange)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text((b['title'] ?? '').toString(), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                  Text('${b['teacherName'] ?? 'TutorSetu'} • ${b['scheduleText'] ?? ''}', style: const TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted)),
                  if (folders.isNotEmpty) ...[
                    const Divider(),
                    ...folders.map((f) {
                      final items = (f['items'] as List?) ?? [];
                      final firstYt = items.isNotEmpty ? (items.first['youtubeUrl'] ?? '').toString() : null;
                      return ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        leading: TutorSetuThumbBox(
                          customThumb: f['thumbnailUrl']?.toString(),
                          videoUrl: firstYt,
                          width: 80,
                          height: 45,
                          fallbackIcon: Icons.folder_rounded,
                          showPlayOverlay: false,
                          badgeText: '${items.length}',
                        ),
                        title: Text((f['folderName'] ?? 'Folder').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                        children: items.map((it) {
                          final canPlay = unlocked || it['isFreePreview'] == true;
                          return ListTile(
                            dense: true,
                            leading: TutorSetuThumbBox(
                              customThumb: it['thumbnailUrl']?.toString(),
                              videoUrl: it['youtubeUrl']?.toString(),
                              width: 80,
                              height: 45,
                              fallbackIcon: canPlay ? Icons.play_circle_outline : Icons.lock_outline,
                              showPlayOverlay: canPlay && (it['youtubeUrl'] ?? '').toString().isNotEmpty,
                            ),
                            title: Text((it['title'] ?? '').toString(), style: const TextStyle(fontSize: 12.5)),
                            onTap: () {
                              if (!canPlay) {
                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please buy batch to unlock this lecture.')));
                                return;
                              }
                              final yt = (it['youtubeUrl'] ?? '').toString();
                              final fileUrl = (it['fileUrl'] ?? '').toString();
                              if (yt.isNotEmpty) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => LecturePlayerScreen(
                                      title: (it['title'] ?? 'Lecture').toString(),
                                      videoUrlOrId: yt,
                                      teacherName: (b['teacherName'] ?? 'TutorSetu Faculty').toString(),
                                      teacherPhotoUrl: b['teacherPhotoUrl']?.toString(),
                                      teacherId: ((b['teacherId'] ?? 0) as num).toInt(),
                                      batchId: ((b['id'] ?? 0) as num).toInt(),
                                      notesPdfUrl: fileUrl,
                                    ),
                                  ),
                                );
                              } else if (fileUrl.isNotEmpty) {
                                showInAppPdfDialog(context, url: ApiService.resolveMediaUrl(fileUrl), title: (it['title'] ?? 'Notes').toString());
                              }
                            },
                          );
                        }).toList(),
                      );
                    }),
                  ],
                  const SizedBox(height: 10),
                  if (!unlocked)
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final ok = await showUpiPaymentSheet(
                            context,
                            payeeType: 'Admin',
                            payeeTeacherId: (b['teacherId'] as num?)?.toInt(),
                            itemType: 'Batch',
                            itemId: bid,
                            itemTitle: (b['title'] ?? 'Premium Batch').toString(),
                            amount: fee,
                          );
                          if (ok) _load();
                        },
                        icon: const Icon(Icons.qr_code_2, size: 18),
                        label: Text('Buy Batch ₹${fee.toStringAsFixed(0)}'),
                      ),
                    )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: TutorSetuTheme.successGreen.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                        child: const Text('✓ Enrolled & Unlocked', style: TextStyle(color: TutorSetuTheme.successGreen, fontWeight: FontWeight.w800)),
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

  Widget _buildTestsList() {
    if (_tests.isEmpty) {
      return Center(child: Text(AppLanguageController.t('No Premium Test Series published yet.', 'अभी कोई प्रीमियम टेस्ट सीरीज उपलब्ध नहीं है।')));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(14),
        itemCount: _tests.length,
        itemBuilder: (_, i) {
          final t = Map<String, dynamic>.from(_tests[i] as Map);
          final tid = ((t['id'] ?? 0) as num).toInt();
          final price = ((t['price'] ?? 0) as num).toDouble();
          final isFree = t['isFree'] == true || price <= 0;
          final unlocked = isFree || _unlockedKeys.contains('MockTest_$tid');

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              title: Text((t['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${t['subject']} • ${t['durationMinutes']} mins • ${t['questionCount'] ?? 0} MCQs • ${isFree ? 'FREE' : '₹${price.toStringAsFixed(0)}'}'),
              trailing: ElevatedButton(
                onPressed: () async {
                  if (unlocked) {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => MockTestQuizScreen(testId: tid, title: (t['title'] ?? 'Test').toString(), durationMinutes: ((t['durationMinutes'] ?? 30) as num).toInt())));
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
                    if (ok) _load();
                  }
                },
                child: Text(unlocked ? 'Start Test' : 'Buy ₹${price.toStringAsFixed(0)}'),
              ),
            ),
          );
        },
      ),
    );
  }
}
