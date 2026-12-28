// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:convert';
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
    _viewType = 'ts-iframe-${widget.embedUrl.hashCode}-${identityHashCode(this)}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final iframe = html.IFrameElement()
        ..src = widget.embedUrl
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..allow = 'accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture'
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

/// Renders a PDF inline using Mozilla PDF.js onto <canvas> elements inside a sandboxed srcdoc iframe,
/// preventing Android Chrome from ever popping up an automatic PDF download dialog.
class WebPdfCanvasBox extends StatefulWidget {
  final String pdfUrl;

  const WebPdfCanvasBox({super.key, required this.pdfUrl});

  @override
  State<WebPdfCanvasBox> createState() => _WebPdfCanvasBoxState();
}

class _WebPdfCanvasBoxState extends State<WebPdfCanvasBox> {
  late final String _viewType;

  @override
  void initState() {
    super.initState();
    _viewType = 'ts-pdfjs-${widget.pdfUrl.hashCode}-${identityHashCode(this)}';
    final safeUrlJson = jsonEncode(widget.pdfUrl);
    final htmlDoc = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <script src="https://cdnjs.cloudflare.com/ajax/libs/pdf.js/3.11.174/pdf.min.js"></script>
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body { background: #1e2433; font-family: system-ui, -apple-system, sans-serif; color: #fff; }
    .toolbar {
      position: sticky; top: 0; z-index: 10;
      display: flex; align-items: center; justify-content: space-between;
      padding: 8px 12px; background: #0A1F5C; border-bottom: 1px solid rgba(255,255,255,0.12);
      font-size: 12px; font-weight: 700;
    }
    .toolbar button {
      background: #FF6B00; color: #fff; border: none; border-radius: 6px;
      padding: 4px 10px; font-weight: 700; cursor: pointer; margin-left: 6px; font-size: 12px;
    }
    #pages { padding: 10px; display: flex; flex-direction: column; align-items: center; gap: 10px; }
    canvas { max-width: 100%; height: auto; background: #fff; border-radius: 6px; box-shadow: 0 2px 10px rgba(0,0,0,0.35); }
    #status { padding: 28px 16px; text-align: center; font-size: 13px; color: #cbd5e1; }
  </style>
</head>
<body>
  <div class="toolbar">
    <span id="pageInfo">Loading PDF...</span>
    <div>
      <button onclick="changeZoom(-0.2)">-</button>
      <button onclick="changeZoom(0.2)">+</button>
    </div>
  </div>
  <div id="status">Rendering PDF pages securely...</div>
  <div id="pages"></div>
  <script>
    const pdfUrl = $safeUrlJson;
    let pdfDoc = null;
    let scale = 1.25;
    if (window.pdfjsLib) {
      pdfjsLib.GlobalWorkerOptions.workerSrc = 'https://cdnjs.cloudflare.com/ajax/libs/pdf.js/3.11.174/pdf.worker.min.js';
      pdfjsLib.getDocument({ url: pdfUrl }).promise.then(function(pdf) {
        pdfDoc = pdf;
        document.getElementById('status').style.display = 'none';
        document.getElementById('pageInfo').textContent = 'PDF • ' + pdf.numPages + ' Page' + (pdf.numPages > 1 ? 's' : '');
        renderAll();
      }).catch(function(err) {
        document.getElementById('status').innerHTML = 'Inline preview unavailable (' + (err && err.message ? err.message : 'CORS/Network') + '). Use the Download button above to view.';
        document.getElementById('pageInfo').textContent = 'PDF Preview';
      });
    } else {
      document.getElementById('status').textContent = 'PDF viewer library loading failed. Use the Download button above.';
    }
    async function renderAll() {
      if (!pdfDoc) return;
      const container = document.getElementById('pages');
      container.innerHTML = '';
      for (let num = 1; num <= pdfDoc.numPages; num++) {
        const page = await pdfDoc.getPage(num);
        const viewport = page.getViewport({ scale: scale });
        const canvas = document.createElement('canvas');
        const ctx = canvas.getContext('2d');
        canvas.height = viewport.height;
        canvas.width = viewport.width;
        container.appendChild(canvas);
        await page.render({ canvasContext: ctx, viewport: viewport }).promise;
      }
    }
    function changeZoom(delta) {
      scale = Math.min(2.6, Math.max(0.7, scale + delta));
      renderAll();
    }
  </script>
</body>
</html>
''';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final iframe = html.IFrameElement()
        ..srcdoc = htmlDoc
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%';
      return iframe;
    });
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewType);
  }
}

class WebYoutubeApiController extends ChangeNotifier {
  html.IFrameElement? _iframe;
  bool isPlaying = false;
  double currentTime = 0;
  double duration = 0;
  double playbackRate = 1.0;
  String quality = 'default';

  void _attach(html.IFrameElement iframe) {
    _iframe = iframe;
  }

  void _post(String cmd, [dynamic value]) {
    _iframe?.contentWindow?.postMessage({'tsYtCmd': cmd, 'value': value}, '*');
  }

  void togglePlayPause() {
    if (isPlaying) {
      _post('pause');
    } else {
      _post('play');
    }
  }

  void seekRelative(int seconds) => _post('seekBy', seconds);

  void setRate(double rate) {
    playbackRate = rate;
    _post('setRate', rate);
    notifyListeners();
  }

  void setQuality(String q) {
    quality = q;
    _post('setQuality', q);
    notifyListeners();
  }

  void enterFullscreen() {
    _iframe?.requestFullscreen();
  }

  void updateFromMessage(Map data) {
    isPlaying = data['isPlaying'] == true;
    currentTime = ((data['currentTime'] ?? 0) as num).toDouble();
    duration = ((data['duration'] ?? 0) as num).toDouble();
    notifyListeners();
  }
}

class WebYoutubeApiPlayer extends StatefulWidget {
  final String videoId;
  final WebYoutubeApiController controller;

  const WebYoutubeApiPlayer({
    super.key,
    required this.videoId,
    required this.controller,
  });

  @override
  State<WebYoutubeApiPlayer> createState() => _WebYoutubeApiPlayerState();
}

class _WebYoutubeApiPlayerState extends State<WebYoutubeApiPlayer> {
  late final String _viewType;
  late final String _channelId;
  StreamSubscription<html.MessageEvent>? _msgSub;

  @override
  void initState() {
    super.initState();
    _channelId = 'ts-yt-${widget.videoId.hashCode}-${identityHashCode(this)}';
    _viewType = _channelId;
    final vidJson = jsonEncode(widget.videoId);
    final chJson = jsonEncode(_channelId);

    final htmlDoc = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <style>
    * { margin: 0; padding: 0; box-sizing: border-box; }
    html, body, #wrap { width: 100%; height: 100%; background: #000; overflow: hidden; position: relative; }
    #player { width: 100%; height: 100%; }
    /* Guard top bar so accidental taps do not open YouTube app/site */
    .top-guard { position: absolute; top: 0; left: 0; right: 0; height: 22%; z-index: 5; background: transparent; }
    .br-guard { position: absolute; bottom: 0; right: 0; width: 120px; height: 48px; z-index: 5; background: transparent; }
  </style>
</head>
<body>
  <div id="wrap">
    <div id="player"></div>
    <div class="top-guard"></div>
    <div class="br-guard"></div>
  </div>
  <script src="https://www.youtube.com/iframe_api"></script>
  <script>
    const videoId = $vidJson;
    const channelId = $chJson;
    let player = null;
    let isReady = false;
    let pendingPlay = false;
    function onYouTubeIframeAPIReady() {
      player = new YT.Player('player', {
        videoId: videoId,
        host: 'https://www.youtube-nocookie.com',
        playerVars: {
          controls: 0,
          modestbranding: 1,
          rel: 0,
          iv_load_policy: 3,
          playsinline: 1,
          disablekb: 1,
          fs: 0
        },
        events: {
          onReady: function() {
            isReady = true;
            if (pendingPlay && player.playVideo) {
              pendingPlay = false;
              player.playVideo();
            }
            emitState();
          },
          onStateChange: function(e) { emitState(); }
        }
      });
    }
    function emitState() {
      if (!player || !isReady || !player.getPlayerState) return;
      const st = player.getPlayerState();
      window.parent.postMessage({
        tsYtChannel: channelId,
        isPlaying: st === 1,
        currentTime: player.getCurrentTime ? player.getCurrentTime() : 0,
        duration: player.getDuration ? player.getDuration() : 0
      }, '*');
    }
    setInterval(emitState, 600);
    window.addEventListener('message', function(ev) {
      const d = ev.data || {};
      if (!d.tsYtCmd) return;
      if (!player || !isReady) {
        if (d.tsYtCmd === 'play') pendingPlay = true;
        return;
      }
      if (d.tsYtCmd === 'play' && player.playVideo) player.playVideo();
      if (d.tsYtCmd === 'pause' && player.pauseVideo) player.pauseVideo();
      if (d.tsYtCmd === 'seekBy' && player.seekTo && player.getCurrentTime) {
        player.seekTo(Math.max(0, player.getCurrentTime() + Number(d.value || 0)), true);
      }
      if (d.tsYtCmd === 'setRate' && player.setPlaybackRate) player.setPlaybackRate(Number(d.value || 1));
      if (d.tsYtCmd === 'setQuality' && player.setPlaybackQuality) player.setPlaybackQuality(String(d.value || 'default'));
      setTimeout(emitState, 120);
    });
  </script>
</body>
</html>
''';

    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final iframe = html.IFrameElement()
        ..srcdoc = htmlDoc
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..allow = 'accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture'
        ..allowFullscreen = true;
      widget.controller._attach(iframe);
      return iframe;
    });

    _msgSub = html.window.onMessage.listen((event) {
      final d = event.data;
      if (d is Map && d['tsYtChannel'] == _channelId) {
        widget.controller.updateFromMessage(d);
      }
    });
  }

  @override
  void dispose() {
    _msgSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: HtmlElementView(viewType: _viewType),
    );
  }
}

/// 100% TutorSetu-branded HTML5 <video> player for direct .mp4 / .m3u8 / .webm streams (ZERO YouTube branding).
class WebHtml5VideoPlayer extends StatefulWidget {
  final String videoUrl;
  final WebYoutubeApiController controller;

  const WebHtml5VideoPlayer({
    super.key,
    required this.videoUrl,
    required this.controller,
  });

  @override
  State<WebHtml5VideoPlayer> createState() => _WebHtml5VideoPlayerState();
}

class _WebHtml5VideoPlayerState extends State<WebHtml5VideoPlayer> {
  late final String _viewType;
  late final String _channelId;
  StreamSubscription<html.MessageEvent>? _msgSub;

  @override
  void initState() {
    super.initState();
    _channelId = 'ts-vdo-${widget.videoUrl.hashCode}-${identityHashCode(this)}';
    _viewType = _channelId;
    final urlJson = jsonEncode(widget.videoUrl);
    final chJson = jsonEncode(_channelId);

    final htmlDoc = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <script src="https://cdn.jsdelivr.net/npm/hls.js@latest"></script>
  <style>
    * { margin: 0; padding: 0; box-sizing: border-box; }
    html, body { width: 100%; height: 100%; background: #000; overflow: hidden; }
    video { width: 100%; height: 100%; object-fit: contain; background: #000; }
  </style>
</head>
<body>
  <video id="v" playsinline preload="metadata"></video>
  <script>
    const srcUrl = $urlJson;
    const channelId = $chJson;
    const v = document.getElementById('v');
    if (srcUrl.toLowerCase().includes('.m3u8') && window.Hls && Hls.isSupported()) {
      const hls = new Hls();
      hls.loadSource(srcUrl);
      hls.attachMedia(v);
    } else {
      v.src = srcUrl;
    }
    function emit() {
      window.parent.postMessage({
        tsYtChannel: channelId,
        isPlaying: !v.paused && !v.ended,
        currentTime: v.currentTime || 0,
        duration: isFinite(v.duration) ? v.duration : 0
      }, '*');
    }
    v.addEventListener('play', emit);
    v.addEventListener('pause', emit);
    v.addEventListener('timeupdate', emit);
    v.addEventListener('loadedmetadata', emit);
    v.addEventListener('click', function() { v.paused ? v.play() : v.pause(); });
    window.addEventListener('message', function(ev) {
      const d = ev.data || {};
      if (!d.tsYtCmd) return;
      if (d.tsYtCmd === 'play') v.play();
      if (d.tsYtCmd === 'pause') v.pause();
      if (d.tsYtCmd === 'seekBy') v.currentTime = Math.max(0, (v.currentTime || 0) + Number(d.value || 0));
      if (d.tsYtCmd === 'setRate') v.playbackRate = Number(d.value || 1);
      emit();
    });
  </script>
</body>
</html>
''';

    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final iframe = html.IFrameElement()
        ..srcdoc = htmlDoc
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..allow = 'autoplay; fullscreen'
        ..allowFullscreen = true;
      widget.controller._attach(iframe);
      return iframe;
    });

    _msgSub = html.window.onMessage.listen((event) {
      final d = event.data;
      if (d is Map && d['tsYtChannel'] == _channelId) {
        widget.controller.updateFromMessage(d);
      }
    });
  }

  @override
  void dispose() {
    _msgSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: HtmlElementView(viewType: _viewType),
    );
  }
}
