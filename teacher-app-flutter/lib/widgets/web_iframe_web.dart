// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';

class WebIframeBox extends StatefulWidget {
  final String embedUrl;
  final double aspectRatio;

  const WebIframeBox({
    super.key,
    required this.embedUrl,
    this.aspectRatio = 16 / 9,
  });

  @override
  State<WebIframeBox> createState() => _WebIframeBoxState();
}

class _WebIframeBoxState extends State<WebIframeBox> {
  late final String _viewType;

  @override
  void initState() {
    super.initState();
    _viewType = 'ts-t-iframe-${widget.embedUrl.hashCode}-${identityHashCode(this)}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final iframe = html.IFrameElement()
        ..src = widget.embedUrl
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..allow = 'camera; microphone; display-capture; accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture'
        ..allowFullscreen = true;
      return iframe;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: widget.aspectRatio,
      child: HtmlElementView(viewType: _viewType),
    );
  }
}
