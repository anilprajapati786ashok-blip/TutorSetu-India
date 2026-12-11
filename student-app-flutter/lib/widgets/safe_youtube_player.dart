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
                    height: 420,
                    child: WebIframeBox(embedUrl: url, aspectRatio: 4 / 3),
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

  const SafeYoutubePlayerBox({
    super.key,
    required this.videoUrlOrId,
    required this.title,
  });

  @override
  State<SafeYoutubePlayerBox> createState() => _SafeYoutubePlayerBoxState();
}

class _SafeYoutubePlayerBoxState extends State<SafeYoutubePlayerBox> {
  YoutubePlayerController? _controller;
  late final String _videoId;

  @override
  void initState() {
    super.initState();
    _videoId = extractYoutubeVideoId(widget.videoUrlOrId);
    if (!kIsWeb && _videoId.isNotEmpty) {
      _controller = YoutubePlayerController(
        initialVideoId: _videoId,
        flags: const YoutubePlayerFlags(autoPlay: false, mute: false),
      );
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || _controller == null) {
      final embedUrl = 'https://www.youtube-nocookie.com/embed/$_videoId?rel=0&modestbranding=1&iv_load_policy=3';
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: WebIframeBox(embedUrl: embedUrl, aspectRatio: 16 / 9),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: YoutubePlayer(
        controller: _controller!,
        showVideoProgressIndicator: true,
        progressIndicatorColor: TutorSetuTheme.saffronOrange,
      ),
    );
  }
}
