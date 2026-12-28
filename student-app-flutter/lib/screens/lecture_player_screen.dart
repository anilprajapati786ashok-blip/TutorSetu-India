import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/safe_youtube_player.dart';

class LecturePlayerScreen extends StatefulWidget {
  final String title;
  final String videoUrlOrId;
  final String teacherName;
  final String? teacherPhotoUrl;
  final int teacherId;
  final int batchId;
  final String notesPdfUrl;
  final List<Map<String, dynamic>> playlistItems;
  final int initialIndex;

  const LecturePlayerScreen({
    super.key,
    required this.title,
    required this.videoUrlOrId,
    this.teacherName = 'TutorSetu Faculty',
    this.teacherPhotoUrl,
    this.teacherId = 0,
    this.batchId = 0,
    this.notesPdfUrl = '',
    this.playlistItems = const [],
    this.initialIndex = 0,
  });

  @override
  State<LecturePlayerScreen> createState() => _LecturePlayerScreenState();
}

class _LecturePlayerScreenState extends State<LecturePlayerScreen> {
  late int _currentIndex;
  late String _activeTitle;
  late String _activeVideo;
  late String _activePdf;
  bool _isTheaterMode = false;
  Set<String> _completedKeys = {};

  final _doubtCtrl = TextEditingController();
  String? _doubtPhotoUrl;
  bool _uploadingDoubtPhoto = false;
  bool _submittingDoubt = false;

  final _commentCtrl = TextEditingController();
  List<dynamic> _comments = [];
  bool _loadingComments = false;
  bool _postingComment = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(
      0,
      widget.playlistItems.isEmpty ? 0 : widget.playlistItems.length - 1,
    );
    if (widget.playlistItems.isNotEmpty) {
      final item = widget.playlistItems[_currentIndex];
      _activeTitle = (item['title'] ?? widget.title).toString();
      _activeVideo = (item['youtubeUnlistedUrl'] ?? item['videoUrl'] ?? widget.videoUrlOrId).toString();
      _activePdf = (item['notesPdfUrl'] ?? item['pdfUrl'] ?? widget.notesPdfUrl).toString();
    } else {
      _activeTitle = widget.title;
      _activeVideo = widget.videoUrlOrId;
      _activePdf = widget.notesPdfUrl;
    }
    _loadCompleted();
    if (widget.batchId > 0) _loadComments();
  }

  @override
  void dispose() {
    _doubtCtrl.dispose();
    _commentCtrl.dispose();
    super.dispose();
  }

  String get _completionKey => '${widget.batchId}_${_activeTitle}_$_activeVideo';

  Future<void> _loadCompleted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList('completed_lectures_v1') ?? [];
      if (mounted) setState(() => _completedKeys = list.toSet());
    } catch (_) {}
  }

  Future<void> _toggleCompleted() async {
    final next = Set<String>.from(_completedKeys);
    if (next.contains(_completionKey)) {
      next.remove(_completionKey);
    } else {
      next.add(_completionKey);
    }
    setState(() => _completedKeys = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('completed_lectures_v1', next.toList());
    } catch (_) {}
  }

  void _selectPlaylistIndex(int idx) {
    if (idx < 0 || idx >= widget.playlistItems.length) return;
    final item = widget.playlistItems[idx];
    setState(() {
      _currentIndex = idx;
      _activeTitle = (item['title'] ?? 'Lecture ${idx + 1}').toString();
      _activeVideo = (item['youtubeUnlistedUrl'] ?? item['videoUrl'] ?? '').toString();
      _activePdf = (item['notesPdfUrl'] ?? item['pdfUrl'] ?? widget.notesPdfUrl).toString();
    });
  }

  Future<void> _loadComments() async {
    setState(() => _loadingComments = true);
    try {
      final list = await ApiService.getComments('Batch', widget.batchId);
      if (mounted) setState(() => _comments = list);
    } catch (_) {}
    if (mounted) setState(() => _loadingComments = false);
  }

  Future<void> _postComment() async {
    final txt = _commentCtrl.text.trim();
    if (txt.isEmpty || widget.batchId <= 0) return;
    setState(() => _postingComment = true);
    try {
      await ApiService.postComment('Batch', widget.batchId, txt);
      _commentCtrl.clear();
      await _loadComments();
    } catch (_) {}
    if (mounted) setState(() => _postingComment = false);
  }

  Future<void> _pickDoubtPhoto() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    if (res == null || res.files.isEmpty || res.files.first.bytes == null) return;
    setState(() => _uploadingDoubtPhoto = true);
    try {
      final f = res.files.first;
      final up = await ApiService.uploadFile(f.bytes!, f.name, 'doubts');
      if (mounted && up['url'] != null) {
        setState(() => _doubtPhotoUrl = up['url'].toString());
      }
    } catch (_) {}
    if (mounted) setState(() => _uploadingDoubtPhoto = false);
  }

  Future<void> _submitDoubt() async {
    final txt = _doubtCtrl.text.trim();
    if (txt.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please type your doubt question.')));
      return;
    }
    setState(() => _submittingDoubt = true);
    try {
      final res = await ApiService.submitDoubt(
        widget.teacherId > 0 ? widget.teacherId : 1,
        _activeTitle,
        txt,
        _doubtPhotoUrl,
      );
      if (mounted) {
        _doubtCtrl.clear();
        setState(() => _doubtPhotoUrl = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: TutorSetuTheme.successGreen,
            content: Text((res['message'] ?? 'Doubt sent to teacher!').toString()),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not send doubt: $e')));
      }
    }
    if (mounted) setState(() => _submittingDoubt = false);
  }

  @override
  Widget build(BuildContext context) {
    final isDone = _completedKeys.contains(_completionKey);
    final hasPlaylist = widget.playlistItems.length > 1;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(_activeTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: _isTheaterMode ? 'Normal View' : 'Expand Player',
            icon: Icon(_isTheaterMode ? Icons.fullscreen_exit : Icons.fullscreen),
            onPressed: () => setState(() => _isTheaterMode = !_isTheaterMode),
          ),
        ],
      ),
      body: Column(
        children: [
          // Full-Width 16:9 Embedded Player + Custom Controls
          Container(
            color: Colors.black,
            width: double.infinity,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: _isTheaterMode ? 960 : 540),
                child: _activeVideo.trim().isNotEmpty
                    ? SafeYoutubePlayerBox(
                        key: ValueKey(_activeVideo),
                        videoUrlOrId: _activeVideo,
                        title: _activeTitle,
                        onToggleExpand: () => setState(() => _isTheaterMode = !_isTheaterMode),
                      )
                    : const AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.play_disabled_rounded, color: Colors.white54, size: 44),
                              SizedBox(height: 8),
                              Text('Video URL not attached for this lecture', style: TextStyle(color: Colors.white70)),
                            ],
                          ),
                        ),
                      ),
              ),
            ),
          ),

          // Lecture Info + Teacher DP + Prev/Next + Mark Completed
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              border: Border(bottom: BorderSide(color: Colors.grey.withValues(alpha: 0.2))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_activeTitle, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    TutorAvatar(name: widget.teacherName, photoUrl: widget.teacherPhotoUrl, radius: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.teacherName,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: TutorSetuTheme.saffronOrange),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _toggleCompleted,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: isDone ? TutorSetuTheme.successGreen : TutorSetuTheme.navyBlue,
                        side: BorderSide(color: isDone ? TutorSetuTheme.successGreen : TutorSetuTheme.navyBlue),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      ),
                      icon: Icon(isDone ? Icons.check_circle : Icons.check_circle_outline, size: 16),
                      label: Text(isDone ? 'Completed' : 'Mark Done', style: const TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
                if (hasPlaylist) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _currentIndex > 0 ? () => _selectPlaylistIndex(_currentIndex - 1) : null,
                          icon: const Icon(Icons.skip_previous_rounded, size: 18),
                          label: const Text('Prev Lecture'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _currentIndex < widget.playlistItems.length - 1
                              ? () => _selectPlaylistIndex(_currentIndex + 1)
                              : null,
                          icon: const Icon(Icons.skip_next_rounded, size: 18),
                          label: const Text('Next Lecture'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          // Tabs: Batch Playlist | PDF Notes | Ask Photo Doubt | Comments
          Expanded(
            child: DefaultTabController(
              length: 4,
              child: Column(
                children: [
                  Container(
                    color: TutorSetuTheme.navyBlue,
                    child: const TabBar(
                      isScrollable: true,
                      labelColor: Colors.white,
                      unselectedLabelColor: Colors.white70,
                      indicatorColor: TutorSetuTheme.saffronOrange,
                      tabs: [
                        Tab(text: 'Batch Playlist'),
                        Tab(text: 'PDF Notes'),
                        Tab(text: 'Ask Photo Doubt'),
                        Tab(text: 'Comments'),
                      ],
                    ),
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        // 1. Batch Playlist
                        widget.playlistItems.isEmpty
                            ? const Center(child: Text('Single lecture — no other playlist items.'))
                            : ListView.builder(
                                padding: const EdgeInsets.all(12),
                                itemCount: widget.playlistItems.length,
                                itemBuilder: (_, i) {
                                  final item = widget.playlistItems[i];
                                  final active = i == _currentIndex;
                                  final t = (item['title'] ?? 'Lecture ${i + 1}').toString();
                                  final itemVid = (item['youtubeUnlistedUrl'] ?? item['youtubeUrl'] ?? item['videoUrl'] ?? '').toString();
                                  final itemKey = '${widget.batchId}_${t}_$itemVid';
                                  final itemDone = _completedKeys.contains(itemKey);
                                  final dur = (item['durationMinutes'] ?? 45).toString();
                                  return Card(
                                    color: active ? TutorSetuTheme.saffronOrange.withValues(alpha: 0.1) : null,
                                    child: ListTile(
                                      leading: TutorSetuThumbBox(
                                        customThumb: item['thumbnailUrl']?.toString(),
                                        videoUrl: itemVid,
                                        width: 82,
                                        height: 48,
                                        badgeText: '${dur}m',
                                      ),
                                      title: Text(t, style: TextStyle(fontWeight: active ? FontWeight.w800 : FontWeight.w600, fontSize: 13.5)),
                                      subtitle: Text(active ? 'Now Playing • Lecture ${i + 1}' : 'Lecture ${i + 1}', style: TextStyle(fontSize: 11.5, color: active ? TutorSetuTheme.saffronOrange : null)),
                                      trailing: itemDone ? const Icon(Icons.check_circle, color: TutorSetuTheme.successGreen, size: 18) : null,
                                      onTap: () => _selectPlaylistIndex(i),
                                    ),
                                  );
                                },
                              ),

                        // 2. PDF Notes
                        _activePdf.trim().isEmpty
                            ? const Center(child: Text('No PDF notes attached to this lecture.'))
                            : Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Card(
                                      child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const Row(
                                              children: [
                                                Icon(Icons.picture_as_pdf, color: TutorSetuTheme.saffronOrange, size: 28),
                                                SizedBox(width: 10),
                                                Expanded(child: Text('Lecture Notes & Class PDF', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                                              ],
                                            ),
                                            const SizedBox(height: 12),
                                            Wrap(
                                              spacing: 10,
                                              runSpacing: 8,
                                              children: [
                                                ElevatedButton.icon(
                                                  onPressed: () => showInAppPdfDialog(
                                                    context,
                                                    url: ApiService.resolveMediaUrl(_activePdf),
                                                    title: '$_activeTitle — Notes',
                                                  ),
                                                  icon: const Icon(Icons.visibility, size: 18),
                                                  label: const Text('Read PDF In-App'),
                                                ),
                                                OutlinedButton.icon(
                                                  onPressed: () => launchUrl(
                                                    Uri.parse(ApiService.resolveMediaUrl(_activePdf)),
                                                    mode: LaunchMode.externalApplication,
                                                  ),
                                                  icon: const Icon(Icons.download_rounded, size: 18),
                                                  label: const Text('Download'),
                                                ),
                                                OutlinedButton.icon(
                                                  onPressed: () async {
                                                    await ApiService.saveInAppDownload(
                                                      category: 'Notes',
                                                      title: '$_activeTitle — Notes',
                                                      fileUrl: ApiService.resolveMediaUrl(_activePdf),
                                                      teacherName: widget.teacherName,
                                                    );
                                                    if (mounted) {
                                                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Notes saved to My Downloads!')));
                                                    }
                                                  },
                                                  icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                                                  label: const Text('Save Offline'),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                        // 3. Ask Photo Doubt
                        SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextField(
                                controller: _doubtCtrl,
                                maxLines: 3,
                                decoration: const InputDecoration(
                                  labelText: 'Ask your doubt from this lecture',
                                  hintText: 'Explain where you got stuck...',
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: _uploadingDoubtPhoto ? null : _pickDoubtPhoto,
                                    icon: _uploadingDoubtPhoto
                                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                        : const Icon(Icons.add_a_photo_outlined, size: 18),
                                    label: Text(_doubtPhotoUrl == null ? 'Attach Photo' : 'Photo Attached ✓'),
                                  ),
                                  const Spacer(),
                                  ElevatedButton.icon(
                                    onPressed: _submittingDoubt ? null : _submitDoubt,
                                    icon: const Icon(Icons.send, size: 18),
                                    label: Text(_submittingDoubt ? 'Sending...' : 'Send Doubt'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        // 4. Comments
                        Column(
                          children: [
                            Expanded(
                              child: widget.batchId <= 0
                                  ? const Center(child: Text('Comments are available inside batch lectures.'))
                                  : _loadingComments
                                      ? const Center(child: CircularProgressIndicator())
                                      : _comments.isEmpty
                                          ? const Center(child: Text('No comments yet. Start the discussion!'))
                                          : ListView.builder(
                                              padding: const EdgeInsets.all(12),
                                              itemCount: _comments.length,
                                              itemBuilder: (_, i) {
                                                final c = _comments[i];
                                                return ListTile(
                                                  leading: const CircleAvatar(child: Icon(Icons.person, size: 18)),
                                                  title: Text((c['userName'] ?? 'Student').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                                  subtitle: Text((c['commentText'] ?? '').toString(), style: const TextStyle(fontSize: 12.5)),
                                                );
                                              },
                                            ),
                            ),
                            if (widget.batchId > 0)
                              Padding(
                                padding: const EdgeInsets.all(10),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _commentCtrl,
                                        decoration: const InputDecoration(hintText: 'Write a comment...', isDense: true),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    IconButton(
                                      onPressed: _postingComment ? null : _postComment,
                                      icon: const Icon(Icons.send, color: TutorSetuTheme.saffronOrange),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
