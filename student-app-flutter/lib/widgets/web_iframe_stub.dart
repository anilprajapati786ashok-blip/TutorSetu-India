import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class WebIframeBox extends StatelessWidget {
  final String embedUrl;
  final double aspectRatio;

  const WebIframeBox({
    super.key,
    required this.embedUrl,
    this.aspectRatio = 16 / 9,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: Center(
        child: ElevatedButton.icon(
          onPressed: () => launchUrl(Uri.parse(embedUrl), mode: LaunchMode.externalApplication),
          icon: const Icon(Icons.open_in_new),
          label: const Text('Open Resource'),
        ),
      ),
    );
  }
}

class WebPdfCanvasBox extends StatelessWidget {
  final String pdfUrl;

  const WebPdfCanvasBox({super.key, required this.pdfUrl});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ElevatedButton.icon(
        onPressed: () => launchUrl(Uri.parse(pdfUrl), mode: LaunchMode.externalApplication),
        icon: const Icon(Icons.picture_as_pdf),
        label: const Text('Open PDF Document'),
      ),
    );
  }
}

class WebYoutubeApiController extends ChangeNotifier {
  bool isPlaying = false;
  double currentTime = 0;
  double duration = 0;
  double playbackRate = 1.0;
  String quality = 'default';

  void togglePlayPause() {}
  void seekRelative(int seconds) {}
  void setRate(double rate) {
    playbackRate = rate;
    notifyListeners();
  }

  void setQuality(String q) {
    quality = q;
    notifyListeners();
  }

  void enterFullscreen() {}
}

class WebYoutubeApiPlayer extends StatelessWidget {
  final String videoId;
  final WebYoutubeApiController controller;

  const WebYoutubeApiPlayer({
    super.key,
    required this.videoId,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class WebHtml5VideoPlayer extends StatelessWidget {
  final String videoUrl;
  final WebYoutubeApiController controller;

  const WebHtml5VideoPlayer({
    super.key,
    required this.videoUrl,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
