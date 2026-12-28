import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import '../widgets/safe_youtube_player.dart';
import '../widgets/comments_sheet.dart';
import '../widgets/upi_payment_sheet.dart';
import 'batch_detail_screen.dart';
import 'lecture_player_screen.dart';
import 'tutor_detail_screen.dart';

class LiveBatchesScreen extends StatefulWidget {
  const LiveBatchesScreen({super.key});

  @override
  State<LiveBatchesScreen> createState() => _LiveBatchesScreenState();
}

class _LiveBatchesScreenState extends State<LiveBatchesScreen> {
  bool _loading = false;
  List<dynamic> _batches = [];
  final Set<int> _enrolledBatchIds = {};

  String _selectedCat = 'All';
  String _selectedMode = 'All'; // All, Nearby, Online
  final TextEditingController _subjectSearchCtrl = TextEditingController();

  static const List<String> _catFilters = ['All', 'Class 1-12', 'JEE', 'NEET', 'UPSC', 'One-Day Exams'];

  @override
  void initState() {
    super.initState();
    _loadBatches();
  }

  @override
  void dispose() {
    _subjectSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadBatches() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ApiService.getActiveBatches(),
        ApiService.getMySubscriptions(),
      ]);
      final data = results[0];
      final subs = results[1];
      final enrolled = <int>{};
      for (final s in subs) {
        if (s is Map && (s['itemType'] ?? '') == 'Batch' && s['itemId'] != null) {
          enrolled.add((s['itemId'] as num).toInt());
        }
      }
      if (mounted) {
        setState(() {
          _batches = data;
          _enrolledBatchIds
            ..clear()
            ..addAll(enrolled);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _batches = []);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<dynamic> get _filteredBatches {
    return _batches.where((b) {
      final hay = '${b['title'] ?? ''} ${b['subject'] ?? ''} ${b['classGrade'] ?? ''}'.toLowerCase();
      final subSearch = _subjectSearchCtrl.text.trim().toLowerCase();
      if (subSearch.isNotEmpty && !hay.contains(subSearch)) return false;

      if (_selectedCat != 'All') {
        if (_selectedCat == 'Class 1-12') {
          if (!hay.contains('class')) return false;
        } else if (_selectedCat == 'One-Day Exams') {
          if (!(hay.contains('ssc') || hay.contains('police') || hay.contains('one-day'))) return false;
        } else if (!hay.contains(_selectedCat.toLowerCase())) {
          return false;
        }
      }

      if (_selectedMode == 'Nearby') {
        final city = (b['teacherCity'] ?? '').toString().toLowerCase();
        if (city.isNotEmpty && !city.contains('kanpur')) return false;
      }
      return true;
    }).toList();
  }

  void _handleEnroll(Map<String, dynamic> b) async {
    final batchId = ((b['id'] ?? 1) as num).toInt();
    final teacherId = (b['teacherId'] as num?)?.toInt();
    final fee = (b['monthlyFee'] as num?)?.toDouble() ?? 0.0;
    final isFreeBatch = fee <= 0 || b['isFree'] == true;

    if (isFreeBatch) {
      await ApiService.subscribeItem(
        itemType: 'Batch',
        itemId: batchId,
        teacherId: teacherId,
        itemTitle: (b['title'] ?? 'Batch').toString(),
        amountPaid: 0,
      );
      if (mounted) {
        setState(() => _enrolledBatchIds.add(batchId));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: TutorSetuTheme.successGreen, content: Text('Enrolled for Free in ${b['title']}!')),
        );
      }
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buy Batch Subscription', style: TextStyle(color: TutorSetuTheme.navyBlue, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text((b['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('Instructor: ${b['teacherName']}'),
            Text('Monthly Fee: ₹$fee'),
            const SizedBox(height: 12),
            const Text('Pay directly to Teacher via UPI / QR and upload screenshot for approval.'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await showUpiPaymentSheet(
                context,
                payeeType: teacherId != null ? 'Teacher' : 'Admin',
                payeeTeacherId: teacherId,
                itemType: 'Batch',
                itemId: batchId,
                itemTitle: (b['title'] ?? 'Batch').toString(),
                amount: fee,
              );
            },
            child: const Text('Pay via UPI / QR'),
          ),
        ],
      ),
    );
  }

  Future<void> _openPreviewPlayer(Map<String, dynamic> b) async {
    final bid = ((b['id'] ?? 1) as num).toInt();
    String videoId = (b['youtubeVideoId'] ?? '').toString().trim();
    List<Map<String, dynamic>> playlist = [];

    if (videoId.isEmpty) {
      final detail = await ApiService.getBatchDetail(bid);
      final folders = (detail['folders'] as List<dynamic>?) ?? [];
      for (final f in folders) {
        final fItems = (f['items'] as List<dynamic>?) ?? [];
        for (final it in fItems) {
          final m = Map<String, dynamic>.from(it as Map);
          final yt = (m['youtubeUrl'] ?? '').toString().trim();
          final fu = (m['fileUrl'] ?? '').toString().trim();
          if (yt.isNotEmpty || isDirectVideoStream(fu)) {
            playlist.add({
              'title': m['title'] ?? 'Lecture',
              'youtubeUnlistedUrl': yt.isNotEmpty ? yt : ApiService.resolveMediaUrl(fu),
              'thumbnailUrl': m['thumbnailUrl'] ?? f['thumbnailUrl'],
              'durationMinutes': m['durationMinutes'] ?? 45,
            });
          }
        }
      }
      if (playlist.isNotEmpty) {
        videoId = (playlist.first['youtubeUnlistedUrl'] ?? '').toString();
      }
    }

    if (!mounted) return;
    if (videoId.isEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => BatchDetailScreen(batchId: bid, initialBatch: b)),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LecturePlayerScreen(
          title: (playlist.isNotEmpty ? playlist.first['title'] : (b['activeSessionTitle'] ?? b['title'] ?? 'Lecture')).toString(),
          videoUrlOrId: videoId,
          teacherName: (b['teacherName'] ?? 'Verified Tutor').toString(),
          teacherPhotoUrl: b['teacherPhotoUrl']?.toString(),
          teacherId: ((b['teacherId'] ?? 0) as num).toInt(),
          batchId: bid,
          playlistItems: playlist,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredBatches;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Live Batches & Classes'),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _loadBatches)],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              children: [
                TextField(
                  controller: _subjectSearchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Filter by subject (Maths, Physics, Aptitude)...',
                    prefixIcon: Icon(Icons.search, size: 20),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _catFilters.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (_, idx) {
                      final f = _catFilters[idx];
                      final sel = _selectedCat == f;
                      return ChoiceChip(
                        label: Text(f, style: TextStyle(fontSize: 11.5, color: sel ? Colors.white : TutorSetuTheme.navyBlue, fontWeight: FontWeight.w700)),
                        selected: sel,
                        selectedColor: TutorSetuTheme.navyBlue,
                        onSelected: (_) => setState(() => _selectedCat = f),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Text('Distance / Mode: ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: TutorSetuTheme.textMuted)),
                    const SizedBox(width: 6),
                    ...['All', 'Nearby', 'Online'].map((m) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(m, style: const TextStyle(fontSize: 11.5)),
                            selected: _selectedMode == m,
                            onSelected: (_) => setState(() => _selectedMode = m),
                          ),
                        )),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Padding(padding: EdgeInsets.all(16), child: ShimmerListPlaceholder(count: 3))
                : items.isEmpty
                    ? const EmptyStateIllustration(
                        icon: Icons.live_tv_outlined,
                        title: 'No Live Batches Match Filter',
                        subtitle: 'Try switching category or clearing the subject filter.',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(14),
                        itemCount: items.length,
                        itemBuilder: (_, i) {
                          final b = Map<String, dynamic>.from(items[i] as Map);
                          final bid = ((b['id'] ?? 1) as num).toInt();
                          final teacherId = ((b['teacherId'] ?? 2) as num).toInt();
                          final isEnrolled = _enrolledBatchIds.contains(bid);
                          final videoId = (b['youtubeVideoId'] ?? '').toString().trim();
                          final thumbUrl = ApiService.resolveMediaUrl(b['thumbnailUrl']?.toString());

                          return Card(
                            margin: const EdgeInsets.only(bottom: 14),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Thumbnail header
                                GestureDetector(
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => BatchDetailScreen(batchId: bid, initialBatch: b)),
                                  ),
                                  child: Stack(
                                    children: [
                                      AspectRatio(
                                        aspectRatio: 16 / 8,
                                        child: thumbUrl.isNotEmpty
                                            ? Image.network(
                                                thumbUrl,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) => _batchGradientBanner(b),
                                              )
                                            : (videoId.isNotEmpty
                                                ? Image.network(
                                                    'https://img.youtube.com/vi/$videoId/hqdefault.jpg',
                                                    fit: BoxFit.cover,
                                                    errorBuilder: (_, __, ___) => _batchGradientBanner(b),
                                                  )
                                                : _batchGradientBanner(b)),
                                      ),
                                      if (b['isLive'] == true)
                                        Positioned(
                                          top: 10,
                                          left: 10,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                            decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(12)),
                                            child: const Text('🔴 LIVE NOW', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                                          ),
                                        ),
                                      const Positioned.fill(
                                        child: Center(
                                          child: CircleAvatar(
                                            radius: 24,
                                            backgroundColor: Colors.black54,
                                            child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 32),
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
                                      Text((b['title'] ?? '').toString(), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue)),
                                      const SizedBox(height: 6),
                                      InkWell(
                                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TutorDetailScreen(teacherId: teacherId))),
                                        child: Row(
                                          children: [
                                            TutorAvatar(
                                              name: (b['teacherName'] ?? 'T').toString(),
                                              photoUrl: b['teacherPhotoUrl']?.toString(),
                                              radius: 16,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                '${b['teacherName'] ?? 'Verified Tutor'} • ${b['teacherCity'] ?? 'Online'} (Tap to view profile)',
                                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: TutorSetuTheme.saffronOrange),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text('${b['subject']} • ${b['classGrade']} • ${b['scheduleText'] ?? b['schedule'] ?? ''}', style: const TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted)),
                                      const Divider(height: 18),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        alignment: WrapAlignment.spaceBetween,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          Builder(
                                            builder: (_) {
                                              final fee = ((b['monthlyFee'] ?? 0) as num).toDouble();
                                              final isFreeBatch = fee <= 0 || b['isFree'] == true;
                                              return Text(
                                                isFreeBatch ? 'FREE' : '₹${fee.toStringAsFixed(0)}/mo',
                                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: isFreeBatch ? TutorSetuTheme.successGreen : TutorSetuTheme.navyBlue),
                                              );
                                            },
                                          ),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              OutlinedButton(
                                                onPressed: () {
                                                  final fee = ((b['monthlyFee'] ?? 0) as num).toDouble();
                                                  final isFreeBatch = fee <= 0 || b['isFree'] == true;
                                                  if (!isFreeBatch && !isEnrolled && b['isFreePreview'] != true) {
                                                    _handleEnroll(b);
                                                    return;
                                                  }
                                                  _openPreviewPlayer(b);
                                                },
                                                child: Text((((b['monthlyFee'] ?? 0) as num).toDouble() <= 0 || isEnrolled || b['isFreePreview'] == true) ? 'Watch' : 'Locked 🔒'),
                                              ),
                                              const SizedBox(width: 6),
                                              IconButton(
                                                icon: const Icon(Icons.comment_outlined, color: TutorSetuTheme.navyBlue),
                                                tooltip: 'Comments',
                                                onPressed: () => showCommentsBottomSheet(context, itemType: 'Batch', itemId: bid, title: (b['title'] ?? 'Batch').toString()),
                                              ),
                                              if (((b['monthlyFee'] ?? 0) as num).toDouble() <= 0 || isEnrolled)
                                                IconButton(
                                                  icon: const Icon(Icons.download_for_offline_outlined, color: TutorSetuTheme.successGreen),
                                                  tooltip: 'Save Video In-App',
                                                  onPressed: () async {
                                                    await ApiService.saveInAppDownload(
                                                      category: 'Videos',
                                                      title: (b['title'] ?? 'Batch Video').toString(),
                                                      fileUrl: 'https://www.youtube.com/watch?v=$videoId',
                                                      teacherName: b['teacherName']?.toString(),
                                                    );
                                                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Video saved to In-App Downloads!')));
                                                  },
                                                ),
                                              ElevatedButton(
                                                onPressed: isEnrolled ? null : () => _handleEnroll(b),
                                                child: Text(isEnrolled ? 'Enrolled ✓' : (((b['monthlyFee'] ?? 0) as num).toDouble() <= 0 || b['isFree'] == true ? 'Enroll Free' : 'Buy')),
                                              ),
                                            ],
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
          ),
        ],
      ),
    );
  }

  Widget _batchGradientBanner(Map<String, dynamic> b) {
    final title = (b['title'] ?? 'Course Batch').toString();
    final subject = (b['subject'] ?? 'All Subjects').toString();
    final cls = (b['targetClassOrExam'] ?? b['categoryName'] ?? 'Live Batch').toString();
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [TutorSetuTheme.navyBlue, Color(0xFF1652E6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.menu_book_rounded, color: Colors.white, size: 30),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: TutorSetuTheme.saffronOrange, borderRadius: BorderRadius.circular(8)),
                      child: Text(subject, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(8)),
                      child: Text(cls, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w600)),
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
