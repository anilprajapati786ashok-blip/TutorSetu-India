import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/safe_youtube_player.dart';
import '../widgets/web_iframe_stub.dart' if (dart.library.html) '../widgets/web_iframe_web.dart';

enum _BoardTool { pen, eraser, line, rect, circle, text }

class _BoardAction {
  final _BoardTool tool;
  final Color color;
  final double strokeWidth;
  final List<Offset> points;
  final String? text;
  _BoardAction({
    required this.tool,
    required this.color,
    required this.strokeWidth,
    required this.points,
    this.text,
  });
}

class _WhiteboardPainter extends CustomPainter {
  final List<_BoardAction> actions;
  final _BoardAction? active;
  _WhiteboardPainter(this.actions, this.active);

  @override
  void paint(Canvas canvas, Size size) {
    final all = active != null ? [...actions, active!] : actions;
    for (final a in all) {
      final paint = Paint()
        ..color = a.tool == _BoardTool.eraser ? Colors.white : a.color
        ..strokeWidth = a.tool == _BoardTool.eraser ? 18.0 : a.strokeWidth
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      if (a.tool == _BoardTool.pen || a.tool == _BoardTool.eraser) {
        for (int i = 0; i < a.points.length - 1; i++) {
          canvas.drawLine(a.points[i], a.points[i + 1], paint);
        }
      } else if (a.tool == _BoardTool.line && a.points.length >= 2) {
        canvas.drawLine(a.points.first, a.points.last, paint);
      } else if (a.tool == _BoardTool.rect && a.points.length >= 2) {
        canvas.drawRect(Rect.fromPoints(a.points.first, a.points.last), paint);
      } else if (a.tool == _BoardTool.circle && a.points.length >= 2) {
        final center = a.points.first;
        final radius = (a.points.last - center).distance;
        canvas.drawCircle(center, radius, paint);
      } else if (a.tool == _BoardTool.text && a.points.isNotEmpty && (a.text ?? '').isNotEmpty) {
        final tp = TextPainter(
          text: TextSpan(text: a.text!, style: TextStyle(color: a.color, fontSize: 16, fontWeight: FontWeight.w700)),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: size.width - a.points.first.dx);
        tp.paint(canvas, a.points.first);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WhiteboardPainter oldDelegate) => true;
}

class DigitalClassroomScreen extends StatefulWidget {
  final int sessionId;
  final int batchId;
  final int teacherId;
  final String classTitle;
  final String subject;
  final String meetingPlatform;
  final String zoomMeetingUrl;
  final String zoomPasscode;
  final String youtubeUrl;
  final String notesPdfUrl;

  const DigitalClassroomScreen({
    super.key,
    required this.sessionId,
    required this.batchId,
    required this.teacherId,
    required this.classTitle,
    this.subject = 'Live Class',
    this.meetingPlatform = 'InAppClassroom',
    this.zoomMeetingUrl = '',
    this.zoomPasscode = '',
    this.youtubeUrl = '',
    this.notesPdfUrl = '',
  });

  @override
  State<DigitalClassroomScreen> createState() => _DigitalClassroomScreenState();
}

class _DigitalClassroomScreenState extends State<DigitalClassroomScreen> {
  Timer? _timer;
  int _elapsedSec = 0;
  bool _showVideoView = true;
  bool _micOn = false;
  bool _camOn = false;
  bool _handRaised = false;
  bool _boardFullscreen = false;
  final int _participantCount = 1;

  _BoardTool _tool = _BoardTool.pen;
  Color _color = TutorSetuTheme.navyBlue;
  final List<_BoardAction> _actions = [];
  _BoardAction? _activeAction;

  final TextEditingController _chatCtrl = TextEditingController();
  final TextEditingController _doubtCtrl = TextEditingController();
  final List<Map<String, String>> _chatMessages = [];
  List<dynamic> _myDoubts = [];
  String? _doubtPhotoUrl;
  String? _doubtPhotoName;
  bool _uploadingDoubt = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSec++);
    });
    ApiService.markLiveAttendance(batchSessionId: widget.sessionId);
    _loadDoubts();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _chatCtrl.dispose();
    _doubtCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDoubts() async {
    final list = await ApiService.getPhotoDoubts(liveSessionId: widget.sessionId);
    if (mounted) setState(() => _myDoubts = list);
  }

  String _formatTimer(int sec) {
    final h = (sec ~/ 3600).toString().padLeft(2, '0');
    final m = ((sec % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  Widget _buildWhiteboard() {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          color: const Color(0xFFF4F7FC),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ChoiceChip(
                label: const Text('Pen', style: TextStyle(fontSize: 11.5)),
                selected: _tool == _BoardTool.pen,
                onSelected: (_) => setState(() => _tool = _BoardTool.pen),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Eraser', style: TextStyle(fontSize: 11.5)),
                selected: _tool == _BoardTool.eraser,
                onSelected: (_) => setState(() => _tool = _BoardTool.eraser),
              ),
              const SizedBox(width: 8),
              ...[TutorSetuTheme.navyBlue, TutorSetuTheme.saffronOrange, Colors.red, Colors.black].map((c) => GestureDetector(
                    onTap: () => setState(() {
                      _color = c;
                      _tool = _BoardTool.pen;
                    }),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(color: _color == c ? Colors.amber : Colors.grey.shade300, width: _color == c ? 2.5 : 1),
                      ),
                    ),
                  )),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.delete_outline, size: 19, color: Colors.red),
                tooltip: 'Clear Scratchpad',
                onPressed: () => setState(() => _actions.clear()),
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: TutorSetuTheme.navyBlue.withValues(alpha: 0.15)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: GestureDetector(
                onPanStart: (d) => setState(() {
                  _activeAction = _BoardAction(tool: _tool, color: _color, strokeWidth: 3.0, points: [d.localPosition]);
                }),
                onPanUpdate: (d) {
                  if (_activeAction != null) setState(() => _activeAction!.points.add(d.localPosition));
                },
                onPanEnd: (_) {
                  if (_activeAction == null) return;
                  setState(() {
                    _actions.add(_activeAction!);
                    _activeAction = null;
                  });
                },
                child: CustomPaint(
                  painter: _WhiteboardPainter(_actions, _activeAction),
                  size: Size.infinite,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVideoView() {
    if (widget.meetingPlatform == 'Zoom' && widget.zoomMeetingUrl.isNotEmpty) {
      return Center(
        child: Card(
          margin: const EdgeInsets.all(20),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.videocam_rounded, size: 48, color: Color(0xFF2D8CFF)),
                const SizedBox(height: 10),
                const Text('Zoom Live Class', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue)),
                if (widget.zoomPasscode.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  SelectableText('Passcode: ${widget.zoomPasscode}', style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: () => launchUrl(Uri.parse(widget.zoomMeetingUrl), mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Join Zoom Meeting'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (widget.meetingPlatform == 'YouTube' && widget.youtubeUrl.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.all(8),
        child: SafeYoutubePlayerBox(videoUrlOrId: widget.youtubeUrl, title: widget.classTitle),
      );
    }

    final jitsiUrl = 'https://meet.jit.si/TutorSetu_${widget.sessionId}';
    if (kIsWeb) {
      return Padding(
        padding: const EdgeInsets.all(8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: WebIframeBox(embedUrl: jitsiUrl, aspectRatio: 16 / 9),
        ),
      );
    }
    return Center(
      child: ElevatedButton.icon(
        onPressed: () => launchUrl(Uri.parse(jitsiUrl), mode: LaunchMode.externalApplication),
        icon: const Icon(Icons.video_call),
        label: const Text('Join Live Classroom Video'),
      ),
    );
  }

  Widget _buildSidePanel() {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Container(
            color: TutorSetuTheme.navyBlue,
            child: const TabBar(
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              indicatorColor: TutorSetuTheme.saffronOrange,
              tabs: [
                Tab(text: 'Chat'),
                Tab(text: 'Ask Doubt'),
                Tab(text: 'Notes'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                Column(
                  children: [
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(10),
                        itemCount: _chatMessages.length,
                        itemBuilder: (_, i) => ListTile(
                          dense: true,
                          title: Text(_chatMessages[i]['sender']!, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          subtitle: Text(_chatMessages[i]['text']!),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        children: [
                          Expanded(child: TextField(controller: _chatCtrl, decoration: const InputDecoration(hintText: 'Ask in chat...', isDense: true))),
                          IconButton(
                            icon: const Icon(Icons.send, color: TutorSetuTheme.saffronOrange),
                            onPressed: () {
                              if (_chatCtrl.text.trim().isEmpty) return;
                              setState(() {
                                _chatMessages.add({'sender': 'You', 'text': _chatCtrl.text.trim()});
                                _chatCtrl.clear();
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                SingleChildScrollView(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _doubtCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(hintText: 'Type your doubt...', isDense: true),
                      ),
                      const SizedBox(height: 6),
                      OutlinedButton.icon(
                        onPressed: _uploadingDoubt
                            ? null
                            : () async {
                                final picked = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
                                if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                                setState(() => _uploadingDoubt = true);
                                final f = picked.files.first;
                                final res = await ApiService.uploadFile(f.bytes!, f.name, 'doubts');
                                setState(() {
                                  _doubtPhotoUrl = res['url']?.toString();
                                  _doubtPhotoName = f.name;
                                  _uploadingDoubt = false;
                                });
                              },
                        icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                        label: Text(_uploadingDoubt ? 'Uploading...' : (_doubtPhotoName ?? 'Attach Doubt Photo')),
                      ),
                      const SizedBox(height: 6),
                      ElevatedButton(
                        onPressed: () async {
                          if (_doubtCtrl.text.trim().isEmpty) return;
                          await ApiService.postPhotoDoubt(
                            teacherId: widget.teacherId,
                            batchId: widget.batchId,
                            liveSessionId: widget.sessionId,
                            questionText: _doubtCtrl.text.trim(),
                            photoUrl: _doubtPhotoUrl,
                          );
                          _doubtCtrl.clear();
                          setState(() {
                            _doubtPhotoUrl = null;
                            _doubtPhotoName = null;
                          });
                          _loadDoubts();
                        },
                        child: const Text('Ask Doubt (Photo)'),
                      ),
                      const SizedBox(height: 8),
                      ..._myDoubts.map((d) => Card(
                            child: ListTile(
                              dense: true,
                              title: Text((d['questionText'] ?? '').toString(), style: const TextStyle(fontSize: 12)),
                              subtitle: Text((d['teacherReply'] ?? 'Waiting for reply').toString(), style: const TextStyle(fontSize: 11.5)),
                            ),
                          )),
                    ],
                  ),
                ),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: widget.notesPdfUrl.isNotEmpty
                        ? ElevatedButton.icon(
                            onPressed: () => showInAppPdfDialog(
                              context,
                              url: ApiService.resolveMediaUrl(widget.notesPdfUrl),
                              title: '${widget.classTitle} Notes',
                            ),
                            icon: const Icon(Icons.picture_as_pdf),
                            label: const Text('Open Attached Notes PDF'),
                          )
                        : const Text('No PDF notes attached to this session.'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 900;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TutorSetuTheme.navyBlue,
        foregroundColor: Colors.white,
        titleSpacing: 6,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.classTitle, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(4)),
                  child: Text('LIVE ${_formatTimer(_elapsedSec)}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white)),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
                  child: Text('👥 $_participantCount', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white)),
                ),
                const SizedBox(width: 6),
                Flexible(child: Text(widget.subject, style: const TextStyle(fontSize: 11, color: Colors.white70), overflow: TextOverflow.ellipsis)),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _boardFullscreen ? 'Exit Fullscreen' : 'Fullscreen View',
            onPressed: () => setState(() => _boardFullscreen = !_boardFullscreen),
            icon: Icon(_boardFullscreen ? Icons.fullscreen_exit : Icons.fullscreen, color: Colors.white, size: 22),
          ),
          IconButton(
            tooltip: _showVideoView ? 'Scratchpad' : 'Video / Zoom',
            onPressed: () {
              if (widget.zoomPasscode.isNotEmpty) {
                Clipboard.setData(ClipboardData(text: widget.zoomPasscode));
              }
              setState(() => _showVideoView = !_showVideoView);
            },
            icon: Icon(_showVideoView ? Icons.edit_note : Icons.videocam, color: Colors.white, size: 22),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
              onPressed: () => Navigator.pop(context),
              child: const Text('Leave', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
      body: _boardFullscreen
          ? (_showVideoView ? _buildVideoView() : _buildWhiteboard())
          : (isWide
              ? Row(
                  children: [
                    Expanded(flex: 3, child: _showVideoView ? _buildVideoView() : _buildWhiteboard()),
                    SizedBox(width: 330, child: _buildSidePanel()),
                  ],
                )
              : Column(
                  children: [
                    Expanded(flex: 3, child: _showVideoView ? _buildVideoView() : _buildWhiteboard()),
                    Expanded(flex: 2, child: _buildSidePanel()),
                  ],
                )),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          color: TutorSetuTheme.navyDark,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              IconButton(
                icon: Icon(_micOn ? Icons.mic : Icons.mic_off, color: _micOn ? Colors.white : Colors.redAccent),
                onPressed: () => setState(() => _micOn = !_micOn),
              ),
              IconButton(
                icon: Icon(_camOn ? Icons.videocam : Icons.videocam_off, color: _camOn ? Colors.white : Colors.redAccent),
                onPressed: () => setState(() => _camOn = !_camOn),
              ),
              IconButton(
                tooltip: _handRaised ? 'Lower Hand' : 'Raise Hand',
                icon: Icon(Icons.pan_tool_rounded, color: _handRaised ? TutorSetuTheme.saffronOrange : Colors.white70),
                onPressed: () {
                  setState(() => _handRaised = !_handRaised);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(_handRaised ? 'Hand raised! Teacher notified.' : 'Hand lowered.')),
                  );
                },
              ),
              const Chip(
                label: Text('Attendance Marked ✓', style: TextStyle(fontSize: 11, color: Colors.white)),
                backgroundColor: TutorSetuTheme.successGreen,
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
                onPressed: () {
                  if (widget.notesPdfUrl.isNotEmpty) {
                    showInAppPdfDialog(context, url: ApiService.resolveMediaUrl(widget.notesPdfUrl), title: '${widget.classTitle} Notes');
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
