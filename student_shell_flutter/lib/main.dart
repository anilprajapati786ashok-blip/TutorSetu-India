import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

void main() => runApp(const TutorSetuStudentShellApp());

class TutorSetuStudentShellApp extends StatelessWidget {
  const TutorSetuStudentShellApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TutorSetu',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0A1F5C)),
        useMaterial3: true,
      ),
      home: const StudentWebShellScreen(),
    );
  }
}

class StudentWebShellScreen extends StatefulWidget {
  const StudentWebShellScreen({super.key});

  @override
  State<StudentWebShellScreen> createState() => _StudentWebShellScreenState();
}

class _StudentWebShellScreenState extends State<StudentWebShellScreen> {
  static const String _studentBaseUrl =
      'http://103.117.180.196/plesk-site-preview/DiziGrow.com/tutorsetu/student/index.html';
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            if (_isExternalUrl(request.url)) {
              launchUrl(Uri.parse(request.url), mode: LaunchMode.externalApplication);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      );
    if (_controller.platform is AndroidWebViewController) {
      (_controller.platform as AndroidWebViewController).setOnShowFileSelector((params) async {
        final result = await FilePicker.platform.pickFiles(
          allowMultiple: params.mode == FileSelectorMode.openMultiple,
          type: FileType.any,
        );
        if (result == null) return [];
        return result.paths.whereType<String>().map((p) => Uri.file(p).toString()).toList();
      });
    }
    _clearCacheAndLoad();
  }

  bool _isExternalUrl(String url) {
    final lower = url.toLowerCase();
    return lower.startsWith('tel:') ||
        lower.startsWith('mailto:') ||
        lower.startsWith('whatsapp:') ||
        lower.contains('youtube.com') ||
        lower.contains('youtu.be') ||
        lower.contains('wa.me');
  }

  Future<void> _clearCacheAndLoad() async {
    // Clear only HTTP cache; preserve localStorage so login tokens stay saved.
    await _controller.clearCache();
    final cacheBustedUri = Uri.parse(
      '$_studentBaseUrl?v=${DateTime.now().millisecondsSinceEpoch}',
    );
    await _controller.loadRequest(
      cacheBustedUri,
      headers: const {
        'Cache-Control': 'no-cache, no-store, must-revalidate',
        'Pragma': 'no-cache',
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _controller.canGoBack()) {
          await _controller.goBack();
        } else {
          await SystemNavigator.pop();
        }
      },
      child: Scaffold(
        body: SafeArea(child: WebViewWidget(controller: _controller)),
      ),
    );
  }
}
