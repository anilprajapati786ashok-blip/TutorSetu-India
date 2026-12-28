import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import '../theme/app_theme.dart';
import 'web_iframe_stub.dart' if (dart.library.html) 'web_iframe_web.dart';

String extractYoutubeVideoId(String urlOrId) {
  final trimmed = urlOrId.trim();
  final reg = RegExp(
    r'(?:youtu\.be/|youtube\.com/(?:watch\?(?:.*&)?v=|live/|shorts/|embed/))([A-Za-z0-9_-]{11})',
  );
  final m = reg.firstMatch(trimmed);
  if (m != null && m.groupCount >= 1) return m.group(1)!;
  return YoutubePlayer.convertUrlToId(trimmed) ?? trimmed;
}

bool isDirectVideoStream(String url) {
  final lower = url.trim().toLowerCase().split('?').first;
  return lower.endsWith('.mp4') || lower.endsWith('.m3u8') || lower.endsWith('.webm') || lower.endsWith('.mov');
}

Future<void> showEmbeddedYoutubeDialog(
  BuildContext context, {
  required String videoUrlOrId,
  required String title,
}) async {
  await showDialog(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: TutorSetuTheme.navyBlue),
                  ),
                ),
                IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
              ],
            ),
            const SizedBox(height: 8),
            SafeYoutubePlayerBox(videoUrlOrId: videoUrlOrId, title: title),
          ],
        ),
      ),
    ),
  );
}

Future<void> showInAppPdfDialog(
  BuildContext context, {
  required String url,
  required String title,
}) async {
  await showDialog(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: SizedBox(
        width: 560,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.picture_as_pdf, color: TutorSetuTheme.saffronOrange),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: TutorSetuTheme.navyBlue),
                    ),
                  ),
                  IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                ],
              ),
              const SizedBox(height: 10),
              if (kIsWeb)
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    height: 440,
                    child: WebPdfCanvasBox(pdfUrl: url),
                  ),
                )
              else
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Tap below to open or download the PDF document.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: TutorSetuTheme.textMuted),
                  ),
                ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.download_rounded, size: 18),
                label: const Text('Download / Open in Browser'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class SafeYoutubePlayerBox extends StatefulWidget {
  final String videoUrlOrId;
  final String title;
  final VoidCallback? onToggleExpand;

  const SafeYoutubePlayerBox({
    super.key,
    required this.videoUrlOrId,
    required this.title,
    this.onToggleExpand,
  });

  @override
  State<SafeYoutubePlayerBox> createState() => _SafeYoutubePlayerBoxState();
}

class _SafeYoutubePlayerBoxState extends State<SafeYoutubePlayerBox> {
  YoutubePlayerController? _controller;
  late final WebYoutubeApiController _webCtrl;
  late final String _videoId;
  double _mobileRate = 1.0;

  @override
  void initState() {
    super.initState();
    _videoId = extractYoutubeVideoId(widget.videoUrlOrId);
    _webCtrl = WebYoutubeApiController();
    if (!kIsWeb && _videoId.isNotEmpty) {
      _controller = YoutubePlayerController(
        initialVideoId: _videoId,
        flags: const YoutubePlayerFlags(autoPlay: false, mute: false, hideControls: true),
      );
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _webCtrl.dispose();
    super.dispose();
  }

  String _fmtSec(double secs) {
    final s = secs.isFinite && secs > 0 ? secs.round() : 0;
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final rem = (s % 60).toString().padLeft(2, '0');
    return '$m:$rem';
  }

  @override
  Widget build(BuildContext context) {
    final isDirect = isDirectVideoStream(widget.videoUrlOrId);
    if (kIsWeb || _controller == null || isDirect) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            child: isDirect
                ? WebHtml5VideoPlayer(videoUrl: widget.videoUrlOrId, controller: _webCtrl)
                : WebYoutubeApiPlayer(videoId: _videoId, controller: _webCtrl),
          ),
          AnimatedBuilder(
            animation: _webCtrl,
            builder: (_, __) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: const BoxDecoration(
                color: Color(0xFF0A1F5C),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(12)),
              ),
              child: Row(
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: _webCtrl.isPlaying ? 'Pause' : 'Play',
                    icon: Icon(_webCtrl.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white),
                    onPressed: _webCtrl.togglePlayPause,
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Rewind 10s',
                    icon: const Icon(Icons.replay_10_rounded, color: Colors.white, size: 20),
                    onPressed: () => _webCtrl.seekRelative(-10),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Forward 10s',
                    icon: const Icon(Icons.forward_10_rounded, color: Colors.white, size: 20),
                    onPressed: () => _webCtrl.seekRelative(10),
                  ),
                  Expanded(
                    child: Text(
                      '${_fmtSec(_webCtrl.currentTime)} / ${_fmtSec(_webCtrl.duration)}',
                      style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  PopupMenuButton<double>(
                    tooltip: 'Playback Speed',
                    onSelected: _webCtrl.setRate,
                    itemBuilder: (_) => const [0.75, 1.0, 1.25, 1.5, 1.75, 2.0]
                        .map((r) => PopupMenuItem(value: r, child: Text('${r}x')))
                        .toList(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Text(
                        '${_webCtrl.playbackRate}x',
                        style: const TextStyle(color: TutorSetuTheme.saffronOrange, fontSize: 11.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Video Quality',
                    onSelected: _webCtrl.setQuality,
                    itemBuilder: (_) => const [
                      ('default', 'Auto'),
                      ('medium', '360p'),
                      ('large', '480p'),
                      ('hd720', '720p'),
                      ('hd1080', '1080p'),
                    ].map((q) => PopupMenuItem(value: q.$1, child: Text(q.$2))).toList(),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Icon(Icons.hd_outlined, color: Colors.white, size: 19),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Fullscreen',
                    icon: const Icon(Icons.fullscreen_rounded, color: Colors.white),
                    onPressed: () {
                      _webCtrl.enterFullscreen();
                      widget.onToggleExpand?.call();
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
          child: YoutubePlayer(
            controller: _controller!,
            showVideoProgressIndicator: true,
            progressIndicatorColor: TutorSetuTheme.saffronOrange,
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: const BoxDecoration(
            color: Color(0xFF0A1F5C),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(12)),
          ),
          child: Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(_controller!.value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white),
                onPressed: () {
                  if (_controller!.value.isPlaying) {
                    _controller!.pause();
                  } else {
                    _controller!.play();
                  }
                  setState(() {});
                },
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.replay_10_rounded, color: Colors.white, size: 20),
                onPressed: () {
                  final pos = _controller!.value.position - const Duration(seconds: 10);
                  _controller!.seekTo(pos < Duration.zero ? Duration.zero : pos);
                },
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.forward_10_rounded, color: Colors.white, size: 20),
                onPressed: () {
                  final pos = _controller!.value.position + const Duration(seconds: 10);
                  _controller!.seekTo(pos);
                },
              ),
              const Spacer(),
              PopupMenuButton<double>(
                tooltip: 'Playback Speed',
                onSelected: (r) {
                  _controller!.setPlaybackRate(r);
                  setState(() => _mobileRate = r);
                },
                itemBuilder: (_) => const [0.75, 1.0, 1.25, 1.5, 1.75, 2.0]
                    .map((r) => PopupMenuItem(value: r, child: Text('${r}x')))
                    .toList(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Text(
                    '${_mobileRate}x',
                    style: const TextStyle(color: TutorSetuTheme.saffronOrange, fontSize: 11.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.fullscreen_rounded, color: Colors.white),
                onPressed: () {
                  _controller!.toggleFullScreenMode();
                  widget.onToggleExpand?.call();
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
