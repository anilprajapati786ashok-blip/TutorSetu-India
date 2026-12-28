import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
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
  final String classTitle;
  final String subject;
  final String meetingPlatform;
  final String zoomMeetingUrl;
  final String zoomPasscode;
  final String notesPdfUrl;

  const DigitalClassroomScreen({
    super.key,
    required this.sessionId,
    required this.batchId,
    required this.classTitle,
    this.subject = 'Live Class',
    this.meetingPlatform = 'InAppClassroom',
    this.zoomMeetingUrl = '',
    this.zoomPasscode = '',
    this.notesPdfUrl = '',
  });

  @override
  State<DigitalClassroomScreen> createState() => _DigitalClassroomScreenState();
}

class _DigitalClassroomScreenState extends State<DigitalClassroomScreen> {
  Timer? _timer;
  int _elapsedSec = 0;
  bool _showVideoView = false;
  bool _micOn = true;
  bool _camOn = true;
  bool _screenSharing = false;
  bool _boardFullscreen = false;
  int _presentCount = 0;

  _BoardTool _tool = _BoardTool.pen;
  Color _color = TutorSetuTeacherTheme.navyBlue;
  final List<_BoardAction> _actions = [];
  final List<_BoardAction> _redoStack = [];
  _BoardAction? _activeAction;

  final TextEditingController _chatCtrl = TextEditingController();
  final List<Map<String, String>> _chatMessages = [];
  List<dynamic> _doubts = [];

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSec++);
    });
    _loadClassroomData();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _chatCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadClassroomData() async {
    final att = await TeacherApiService.getSessionAttendance(widget.sessionId);
    final doubts = await TeacherApiService.getPhotoDoubts();
    if (mounted) {
      setState(() {
        _presentCount = ((att['presentCount'] ?? 0) as num).toInt();
        _doubts = doubts;
      });
    }
  }

  String _formatTimer(int sec) {
    final h = (sec ~/ 3600).toString().padLeft(2, '0');
    final m = ((sec % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  void _addTextAnnotation(Offset pos) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Notepad Text'),
        content: TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(hintText: 'Type formula or note...')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) {
                setState(() {
                  _actions.add(_BoardAction(tool: _BoardTool.text, color: _color, strokeWidth: 3, points: [pos], text: ctrl.text.trim()));
                  _redoStack.clear();
                });
              }
              Navigator.pop(ctx);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Widget _buildWhiteboard() {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          color: const Color(0xFFF4F7FC),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 4,
                runSpacing: 4,
                alignment: WrapAlignment.center,
                children: [
                  _toolBtn(_BoardTool.pen, Icons.edit, 'Pen'),
                  _toolBtn(_BoardTool.eraser, Icons.auto_fix_normal, 'Eraser'),
                  _toolBtn(_BoardTool.line, Icons.show_chart, 'Line'),
                  _toolBtn(_BoardTool.rect, Icons.crop_square, 'Rect'),
                  _toolBtn(_BoardTool.circle, Icons.circle_outlined, 'Circle'),
                  _toolBtn(_BoardTool.text, Icons.text_fields, 'Text'),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ...[
                    TutorSetuTeacherTheme.navyBlue,
                    TutorSetuTeacherTheme.saffronOrange,
                    Colors.red,
                    TutorSetuTeacherTheme.successGreen,
                    Colors.black,
                  ].map((c) => GestureDetector(
                        onTap: () => setState(() => _color = c),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(color: _color == c ? Colors.amber : Colors.grey.shade300, width: _color == c ? 2.5 : 1),
                          ),
                        ),
                      )),
                  const SizedBox(width: 8),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.undo, size: 20),
                    tooltip: 'Undo',
                    onPressed: _actions.isEmpty
                        ? null
                        : () => setState(() => _redoStack.add(_actions.removeLast())),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.redo, size: 20),
                    tooltip: 'Redo',
                    onPressed: _redoStack.isEmpty
                        ? null
                        : () => setState(() => _actions.add(_redoStack.removeLast())),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.delete_outline, size: 20, color: Colors.red),
                    tooltip: 'Clear',
                    onPressed: () => setState(() {
                      _actions.clear();
                      _redoStack.clear();
                    }),
                  ),
                ],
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
              border: Border.all(color: TutorSetuTeacherTheme.navyBlue.withValues(alpha: 0.15)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: GestureDetector(
                onTapUp: (d) {
                  if (_tool == _BoardTool.text) _addTextAnnotation(d.localPosition);
                },
                onPanStart: (d) {
                  if (_tool == _BoardTool.text) return;
                  setState(() {
                    _activeAction = _BoardAction(tool: _tool, color: _color, strokeWidth: 3.0, points: [d.localPosition]);
                  });
                },
                onPanUpdate: (d) {
                  if (_activeAction == null) return;
                  setState(() => _activeAction!.points.add(d.localPosition));
                },
                onPanEnd: (_) {
                  if (_activeAction == null) return;
                  setState(() {
                    _actions.add(_activeAction!);
                    _activeAction = null;
                    _redoStack.clear();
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

  Widget _toolBtn(_BoardTool t, IconData icon, String tip) {
    final active = _tool == t;
    return IconButton(
      icon: Icon(icon, size: 20, color: active ? TutorSetuTeacherTheme.saffronOrange : TutorSetuTeacherTheme.navyBlue),
      tooltip: tip,
      onPressed: () => setState(() => _tool = t),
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
                const Text('Zoom Live Meeting Ready', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
                if (widget.zoomPasscode.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  SelectableText('Passcode: ${widget.zoomPasscode}', style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: () => launchUrl(Uri.parse(widget.zoomMeetingUrl), mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Start / Join Zoom Meeting'),
                ),
              ],
            ),
          ),
        ),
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
        label: const Text('Open Live Video Room'),
      ),
    );
  }

  Widget _buildSidePanel() {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Container(
            color: TutorSetuTeacherTheme.navyBlue,
            child: const TabBar(
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              indicatorColor: TutorSetuTeacherTheme.saffronOrange,
              tabs: [
                Tab(text: 'Chat'),
                Tab(text: 'Doubts'),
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
                          Expanded(child: TextField(controller: _chatCtrl, decoration: const InputDecoration(hintText: 'Message class...', isDense: true))),
                          IconButton(
                            icon: const Icon(Icons.send, color: TutorSetuTeacherTheme.saffronOrange),
                            onPressed: () {
                              if (_chatCtrl.text.trim().isEmpty) return;
                              setState(() {
                                _chatMessages.add({'sender': 'Teacher', 'text': _chatCtrl.text.trim()});
                                _chatCtrl.clear();
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                ListView.builder(
                  padding: const EdgeInsets.all(10),
                  itemCount: _doubts.length,
                  itemBuilder: (_, i) {
                    final d = _doubts[i] as Map;
                    return Card(
                      child: ListTile(
                        title: Text((d['studentName'] ?? 'Student').toString(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                        subtitle: Text((d['questionText'] ?? '').toString(), style: const TextStyle(fontSize: 12)),
                        trailing: (d['photoUrl'] ?? '').toString().isNotEmpty
                            ? const Icon(Icons.image, color: TutorSetuTeacherTheme.saffronOrange)
                            : null,
                      ),
                    );
                  },
                ),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: widget.notesPdfUrl.isNotEmpty
                        ? ElevatedButton.icon(
                            onPressed: () => launchUrl(Uri.parse(widget.notesPdfUrl), mode: LaunchMode.externalApplication),
                            icon: const Icon(Icons.picture_as_pdf),
                            label: const Text('Open Attached Batch Notes PDF'),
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
        backgroundColor: TutorSetuTeacherTheme.navyBlue,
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
                Flexible(child: Text(widget.subject, style: const TextStyle(fontSize: 11, color: Colors.white70), overflow: TextOverflow.ellipsis)),
              ],
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 12),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(10)),
            child: Center(child: Text('👥 $_presentCount', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white))),
          ),
          IconButton(
            tooltip: _boardFullscreen ? 'Exit Fullscreen' : 'Fullscreen Whiteboard',
            onPressed: () => setState(() => _boardFullscreen = !_boardFullscreen),
            icon: Icon(_boardFullscreen ? Icons.fullscreen_exit : Icons.fullscreen, color: Colors.white, size: 22),
          ),
          IconButton(
            tooltip: _showVideoView ? 'Notepad' : 'Video / Zoom',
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
              onPressed: () async {
                await TeacherApiService.toggleBatchLive(widget.sessionId, false);
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('End', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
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
          color: TutorSetuTeacherTheme.navyDark,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                IconButton(
                  icon: Icon(_micOn ? Icons.mic : Icons.mic_off, color: _micOn ? Colors.white : Colors.redAccent),
                  onPressed: () => setState(() => _micOn = !_micOn),
                  tooltip: 'Mic',
                ),
                IconButton(
                  icon: Icon(_camOn ? Icons.videocam : Icons.videocam_off, color: _camOn ? Colors.white : Colors.redAccent),
                  onPressed: () => setState(() => _camOn = !_camOn),
                  tooltip: 'Camera',
                ),
                IconButton(
                  icon: Icon(Icons.screen_share, color: _screenSharing ? TutorSetuTeacherTheme.saffronOrange : Colors.white),
                  onPressed: () => setState(() => _screenSharing = !_screenSharing),
                  tooltip: 'Screen Share',
                ),
                TextButton.icon(
                  onPressed: _loadClassroomData,
                  icon: const Icon(Icons.people, color: Colors.white, size: 18),
                  label: Text('Present: $_presentCount', style: const TextStyle(color: Colors.white, fontSize: 12)),
                ),
                IconButton(
                  icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
                  tooltip: 'Notes/PDF',
                  onPressed: () {
                    if (widget.notesPdfUrl.isNotEmpty) {
                      launchUrl(Uri.parse(widget.notesPdfUrl), mode: LaunchMode.externalApplication);
                    }
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.quiz_outlined, color: TutorSetuTeacherTheme.saffronOrange),
                  tooltip: 'Upload / Share Note',
                  onPressed: () async {
                    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf'], withData: true);
                    if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                    final f = picked.files.first;
                    await TeacherApiService.uploadFile(f.bytes!, f.name, 'materials');
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Shared ${f.name} to class!')));
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
