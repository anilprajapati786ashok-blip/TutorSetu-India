import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/safe_youtube_player.dart';
import '../widgets/upi_payment_sheet.dart';
import 'digital_classroom_screen.dart';
import 'lecture_player_screen.dart';

class BatchDetailScreen extends StatefulWidget {
  final int batchId;
  final Map<String, dynamic>? initialBatch;

  const BatchDetailScreen({
    super.key,
    required this.batchId,
    this.initialBatch,
  });

  @override
  State<BatchDetailScreen> createState() => _BatchDetailScreenState();
}

class _BatchDetailScreenState extends State<BatchDetailScreen> {
  bool _loading = true;
  Map<String, dynamic> _batch = {};
  bool _isEnrolled = false;
  List<dynamic> _folders = [];
  List<dynamic> _sessions = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialBatch != null) {
      _batch = Map<String, dynamic>.from(widget.initialBatch!);
    }
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() => _loading = true);
    final res = await ApiService.getBatchDetail(widget.batchId);
    if (!mounted) return;
    setState(() {
      if (res['batch'] is Map) _batch = Map<String, dynamic>.from(res['batch'] as Map);
      _isEnrolled = res['isEnrolled'] == true;
      _folders = (res['folders'] as List<dynamic>?) ?? [];
      _sessions = (res['sessions'] as List<dynamic>?) ?? [];
      _loading = false;
    });
  }

  Future<void> _enrollOrBuy() async {
    final fee = ((_batch['monthlyFee'] ?? 0) as num).toDouble();
    final isFree = fee <= 0 || _batch['isFree'] == true;
    final title = (_batch['title'] ?? 'Course Batch').toString();
    final tid = ((_batch['teacherId'] ?? 0) as num).toInt();

    if (isFree) {
      final res = await ApiService.enrollBatch(widget.batchId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: TutorSetuTheme.successGreen,
          content: Text((res['message'] ?? 'Enrolled in batch!').toString()),
        ),
      );
      _loadDetail();
      return;
    }

    final ok = await showUpiPaymentSheet(
      context,
      payeeType: 'Teacher',
      payeeTeacherId: tid > 0 ? tid : null,
      itemType: 'Batch',
      itemId: widget.batchId,
      itemTitle: title,
      amount: fee,
    );
    if (ok) _loadDetail();
  }

  List<Map<String, dynamic>> get _allVideoItems {
    final list = <Map<String, dynamic>>[];
    for (final f in _folders) {
      final items = (f['items'] as List<dynamic>?) ?? [];
      for (final it in items) {
        final m = Map<String, dynamic>.from(it as Map);
        final yt = (m['youtubeUrl'] ?? '').toString().trim();
        final fu = (m['fileUrl'] ?? '').toString().trim();
        if (yt.isNotEmpty || isDirectVideoStream(fu)) {
          list.add({
            'title': m['title'] ?? 'Lecture',
            'youtubeUnlistedUrl': yt.isNotEmpty ? yt : fu,
            'notesPdfUrl': m['itemType'] == 'PDF' ? fu : '',
          });
        }
      }
    }
    return list;
  }

  void _openLecture(Map<String, dynamic> item) {
    final fee = ((_batch['monthlyFee'] ?? 0) as num).toDouble();
    final isFree = fee <= 0 || _batch['isFree'] == true;
    final unlocked = isFree || _isEnrolled || item['isFreePreview'] == true;
    if (!unlocked) {
      _enrollOrBuy();
      return;
    }

    final yt = (item['youtubeUrl'] ?? '').toString().trim();
    final fileUrl = (item['fileUrl'] ?? '').toString().trim();
    final itemTitle = (item['title'] ?? 'Lecture').toString();

    if (yt.isNotEmpty || isDirectVideoStream(fileUrl)) {
      final videoTarget = yt.isNotEmpty ? yt : ApiService.resolveMediaUrl(fileUrl);
      final playlist = _allVideoItems;
      final idx = playlist.indexWhere((p) => p['title'] == itemTitle && p['youtubeUnlistedUrl'] == (yt.isNotEmpty ? yt : fileUrl));
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => LecturePlayerScreen(
            title: itemTitle,
            videoUrlOrId: videoTarget,
            teacherName: (_batch['teacherName'] ?? 'TutorSetu Faculty').toString(),
            teacherPhotoUrl: _batch['teacherPhotoUrl']?.toString(),
            teacherId: ((_batch['teacherId'] ?? 0) as num).toInt(),
            batchId: widget.batchId,
            playlistItems: playlist,
            initialIndex: idx >= 0 ? idx : 0,
          ),
        ),
      );
    } else if (fileUrl.isNotEmpty) {
      showInAppPdfDialog(context, url: ApiService.resolveMediaUrl(fileUrl), title: itemTitle);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = (_batch['title'] ?? 'Batch Details').toString();
    final subject = (_batch['subject'] ?? 'Subject').toString();
    final cls = (_batch['classGrade'] ?? 'All Classes').toString();
    final fee = ((_batch['monthlyFee'] ?? 0) as num).toDouble();
    final isFree = fee <= 0 || _batch['isFree'] == true;
    final thumbUrl = ApiService.resolveMediaUrl(_batch['thumbnailUrl']?.toString());
    final firstVideo = _allVideoItems.isNotEmpty ? _allVideoItems.first['youtubeUnlistedUrl']?.toString() : null;
    final bannerThumb = resolveVideoThumbnailUrl(thumbUrl, firstVideo);

    return Scaffold(
      appBar: AppBar(
        title: Text(title, overflow: TextOverflow.ellipsis),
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
                        const Text('Batch Access', style: TextStyle(fontSize: 11, color: TutorSetuTheme.textMuted)),
                        Text(
                          isFree ? 'FREE' : '₹${fee.toStringAsFixed(0)}/mo',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: isFree ? TutorSetuTheme.successGreen : TutorSetuTheme.navyBlue),
                        ),
                      ],
                    ),
                    const Spacer(),
                    if (_isEnrolled || isFree)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTheme.successGreen),
                        onPressed: _allVideoItems.isNotEmpty
                            ? () {
                                final first = _allVideoItems.first;
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => LecturePlayerScreen(
                                      title: (first['title'] ?? title).toString(),
                                      videoUrlOrId: (first['youtubeUnlistedUrl'] ?? '').toString(),
                                      teacherName: (_batch['teacherName'] ?? 'TutorSetu Faculty').toString(),
                                      teacherPhotoUrl: _batch['teacherPhotoUrl']?.toString(),
                                      teacherId: ((_batch['teacherId'] ?? 0) as num).toInt(),
                                      batchId: widget.batchId,
                                      playlistItems: _allVideoItems,
                                    ),
                                  ),
                                );
                              }
                            : (_isEnrolled ? null : _enrollOrBuy),
                        icon: const Icon(Icons.play_circle_fill_rounded, size: 18),
                        label: Text(_allVideoItems.isNotEmpty ? 'Start Learning' : 'Enrolled ✓'),
                      )
                    else
                      ElevatedButton.icon(
                        onPressed: _enrollOrBuy,
                        icon: const Icon(Icons.lock_open_rounded, size: 18),
                        label: Text('Buy Batch ₹${fee.toStringAsFixed(0)}'),
                      ),
                  ],
                ),
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : DefaultTabController(
              length: 3,
              child: NestedScrollView(
                headerSliverBuilder: (_, __) => [
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AspectRatio(
                          aspectRatio: 16 / 9,
                          child: bannerThumb != null && bannerThumb.isNotEmpty
                              ? Image.network(bannerThumb, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _bannerFallback(title, subject, cls))
                              : _bannerFallback(title, subject, cls),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue)),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  TutorAvatar(
                                    name: (_batch['teacherName'] ?? 'T').toString(),
                                    photoUrl: _batch['teacherPhotoUrl']?.toString(),
                                    radius: 16,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${_batch['teacherName'] ?? 'TutorSetu Faculty'} • $subject • $cls',
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: TutorSetuTheme.saffronOrange),
                                    ),
                                  ),
                                ],
                              ),
                              if ((_batch['scheduleText'] ?? '').toString().isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text('🕒 ${_batch['scheduleText']}', style: const TextStyle(fontSize: 12.5, color: TutorSetuTheme.textMuted)),
                              ],
                              if ((_batch['description'] ?? '').toString().isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(_batch['description'].toString(), style: const TextStyle(fontSize: 13)),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _TabHeaderDelegate(
                      Container(
                        color: TutorSetuTheme.navyBlue,
                        child: const TabBar(
                          labelColor: Colors.white,
                          unselectedLabelColor: Colors.white70,
                          indicatorColor: TutorSetuTheme.saffronOrange,
                          tabs: [
                            Tab(text: 'Lectures & Folders'),
                            Tab(text: 'Live Classes'),
                            Tab(text: 'Overview'),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                body: TabBarView(
                  children: [
                    // 1. Folders & Lectures
                    _folders.isEmpty
                        ? const Center(child: Text('No subject folders or lectures added yet.'))
                        : ListView.builder(
                            padding: const EdgeInsets.all(14),
                            itemCount: _folders.length,
                            itemBuilder: (_, idx) {
                              final f = Map<String, dynamic>.from(_folders[idx] as Map);
                              final items = (f['items'] as List<dynamic>?) ?? [];
                              final folderThumb = f['thumbnailUrl']?.toString();
                              final firstItemYt = items.isNotEmpty ? (items.first['youtubeUrl'] ?? '').toString() : null;
                              return Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                child: ExpansionTile(
                                  initiallyExpanded: idx == 0,
                                  leading: TutorSetuThumbBox(
                                    customThumb: folderThumb,
                                    videoUrl: firstItemYt,
                                    width: 80,
                                    height: 45,
                                    fallbackIcon: Icons.folder_rounded,
                                    showPlayOverlay: false,
                                    badgeText: '${items.length}',
                                  ),
                                  title: Text((f['folderName'] ?? 'Folder').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                                  subtitle: Text('${items.length} Lecture${items.length == 1 ? '' : 's'} / Notes', style: const TextStyle(fontSize: 12)),
                                  children: items.isEmpty
                                      ? [const Padding(padding: EdgeInsets.all(12), child: Text('No items in this folder yet.'))]
                                      : items.map((raw) {
                                          final it = Map<String, dynamic>.from(raw as Map);
                                          final unlocked = isFree || _isEnrolled || it['isFreePreview'] == true;
                                          final dur = (it['durationMinutes'] ?? 45).toString();
                                          final isPdf = (it['itemType'] ?? '').toString().toUpperCase() == 'PDF';
                                          return InkWell(
                                            onTap: () => _openLecture(it),
                                            child: Padding(
                                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                              child: Row(
                                                children: [
                                                  TutorSetuThumbBox(
                                                    customThumb: it['thumbnailUrl']?.toString(),
                                                    videoUrl: it['youtubeUrl']?.toString(),
                                                    width: 112,
                                                    height: 63,
                                                    fallbackIcon: isPdf ? Icons.picture_as_pdf : Icons.play_circle_fill_rounded,
                                                    showPlayOverlay: !isPdf && unlocked,
                                                    badgeText: isPdf ? 'PDF' : '$dur min',
                                                  ),
                                                  const SizedBox(width: 12),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        Text(
                                                          (it['title'] ?? 'Lecture').toString(),
                                                          maxLines: 2,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                                                        ),
                                                        const SizedBox(height: 4),
                                                        Text(
                                                          unlocked
                                                              ? (it['isFreePreview'] == true && !isFree && !_isEnrolled
                                                                  ? 'FREE PREVIEW • Tap to open'
                                                                  : (isPdf ? 'Tap to read PDF' : 'Tap to watch lecture'))
                                                              : 'Buy Batch to Unlock 🔒',
                                                          style: TextStyle(fontSize: 11.5, color: unlocked ? TutorSetuTheme.successGreen : TutorSetuTheme.saffronOrange, fontWeight: FontWeight.w600),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  Icon(unlocked ? Icons.play_circle_outline : Icons.lock_outline, color: unlocked ? TutorSetuTheme.navyBlue : Colors.grey),
                                                ],
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                ),
                              );
                            },
                          ),

                    // 2. Live Classes
                    _sessions.isEmpty
                        ? const Center(child: Text('No live classes scheduled for this batch yet.'))
                        : ListView.builder(
                            padding: const EdgeInsets.all(14),
                            itemCount: _sessions.length,
                            itemBuilder: (_, idx) {
                              final s = Map<String, dynamic>.from(_sessions[idx] as Map);
                              final liveNow = s['isLiveNow'] == true;
                              return Card(
                                margin: const EdgeInsets.only(bottom: 10),
                                child: ListTile(
                                  leading: TutorSetuThumbBox(
                                    customThumb: s['thumbnailUrl']?.toString(),
                                    videoUrl: s['youtubeUnlistedUrl']?.toString(),
                                    width: 72,
                                    height: 48,
                                    badgeText: liveNow ? 'LIVE' : '${s['durationMinutes'] ?? 60}m',
                                  ),
                                  title: Text((s['sessionTitle'] ?? 'Live Session').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                                  subtitle: Text('${s['meetingPlatform'] ?? 'InAppClassroom'} • ${liveNow ? 'LIVE NOW 🔴' : 'Scheduled'}', style: TextStyle(fontSize: 11.5, color: liveNow ? Colors.red : TutorSetuTheme.textMuted)),
                                  trailing: ElevatedButton(
                                    onPressed: (!isFree && !_isEnrolled)
                                        ? _enrollOrBuy
                                        : () => Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) => DigitalClassroomScreen(
                                                  sessionId: ((s['id'] ?? 1) as num).toInt(),
                                                  batchId: widget.batchId,
                                                  teacherId: ((_batch['teacherId'] ?? 1) as num).toInt(),
                                                  classTitle: (s['sessionTitle'] ?? title).toString(),
                                                  subject: subject,
                                                  meetingPlatform: (s['meetingPlatform'] ?? 'InAppClassroom').toString(),
                                                  zoomMeetingUrl: (s['zoomMeetingUrl'] ?? '').toString(),
                                                  zoomPasscode: (s['zoomPasscode'] ?? '').toString(),
                                                  youtubeUrl: (s['youtubeUnlistedUrl'] ?? '').toString(),
                                                  notesPdfUrl: (s['notesPdfUrl'] ?? '').toString(),
                                                ),
                                              ),
                                            ),
                                    child: Text(liveNow ? 'Join' : 'Open'),
                                  ),
                                ),
                              );
                            },
                          ),

                    // 3. Overview
                    ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        ListTile(leading: const Icon(Icons.book_outlined), title: const Text('Subject & Class'), subtitle: Text('$subject • $cls')),
                        ListTile(leading: const Icon(Icons.schedule), title: const Text('Schedule'), subtitle: Text((_batch['scheduleText'] ?? 'Flexible').toString())),
                        ListTile(leading: const Icon(Icons.people_outline), title: const Text('Enrolled Students'), subtitle: Text('${_batch['enrolledCount'] ?? 0} Students')),
                        ListTile(leading: const Icon(Icons.folder_copy_outlined), title: const Text('Content'), subtitle: Text('${_folders.length} Folders • ${_allVideoItems.length} Video Lectures')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _bannerFallback(String title, String subject, String cls) {
    return Container(
      decoration: const BoxDecoration(gradient: TutorSetuTheme.heroGradient),
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: TutorSetuTheme.saffronOrange, borderRadius: BorderRadius.circular(8)),
            child: Text('$subject • $cls', style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 8),
          Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }
}

class _TabHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  _TabHeaderDelegate(this.child);

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => child;

  @override
  double get maxExtent => 48;

  @override
  double get minExtent => 48;

  @override
  bool shouldRebuild(covariant _TabHeaderDelegate oldDelegate) => false;
}
