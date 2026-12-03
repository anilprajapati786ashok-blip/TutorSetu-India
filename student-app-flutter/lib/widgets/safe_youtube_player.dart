import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import '../theme/app_theme.dart';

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
    _videoId = YoutubePlayer.convertUrlToId(widget.videoUrlOrId) ?? widget.videoUrlOrId;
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

  Future<void> _openInBrowser() async {
    final url = widget.videoUrlOrId.startsWith('http')
        ? widget.videoUrlOrId
        : 'https://www.youtube.com/watch?v=$_videoId';
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || _controller == null) {
      final thumbUrl = 'https://img.youtube.com/vi/$_videoId/hqdefault.jpg';
      return Container(
        decoration: BoxDecoration(
          color: TutorSetuTheme.navyDark,
          borderRadius: BorderRadius.circular(14),
          boxShadow: TutorSetuTheme.softShadow,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.network(
                thumbUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: TutorSetuTheme.navyBlue,
                  child: const Center(child: Icon(Icons.play_circle_fill, size: 56, color: Colors.white54)),
                ),
              ),
            ),
            Container(
              color: Colors.black.withValues(alpha: 0.45),
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.play_circle_filled_rounded, size: 54, color: TutorSetuTheme.saffronOrange),
                  const SizedBox(height: 8),
                  Text(
                    widget.title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: _openInBrowser,
                    icon: const Icon(Icons.open_in_new, size: 16),
                    label: const Text('Watch Unlisted Stream'),
                    style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
                  ),
                ],
              ),
            ),
          ],
        ),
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
