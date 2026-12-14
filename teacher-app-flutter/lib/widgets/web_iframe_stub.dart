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
          label: const Text('Open Meeting / Resource'),
        ),
      ),
    );
  }
}
