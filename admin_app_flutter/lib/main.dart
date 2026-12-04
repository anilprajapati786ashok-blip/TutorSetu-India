import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'update_service.dart';

void main() => runApp(const TutorSetuAdminApp());

class TutorSetuAdminApp extends StatelessWidget {
  const TutorSetuAdminApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TutorSetu Admin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0A1F5C)), useMaterial3: true),
      home: const AdminWebScreen(),
    );
  }
}

class AdminWebScreen extends StatefulWidget {
  const AdminWebScreen({super.key});
  @override
  State<AdminWebScreen> createState() => _AdminWebScreenState();
}

class _AdminWebScreenState extends State<AdminWebScreen> {
  static const String _adminBaseUrl =
      'http://103.117.180.196/plesk-site-preview/DiziGrow.com/tutorsetu/admin/index.html';
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted);
    _clearCacheAndLoad();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AutoUpdateService.checkForUpdate(context, apkAssetName: 'TutorSetu_Admin_v3.apk');
      }
    });
  }

  Future<void> _clearCacheAndLoad() async {
    // Clear only HTTP cache; preserve localStorage so admin_jwt stays saved.
    await _controller.clearCache();
    final cacheBustedUri = Uri.parse(
      '$_adminBaseUrl?v=${DateTime.now().millisecondsSinceEpoch}',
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
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A1F5C),
        foregroundColor: Colors.white,
        title: const Text('TutorSetu Admin Console'),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _clearCacheAndLoad)],
      ),
      body: SafeArea(child: WebViewWidget(controller: _controller)),
    );
  }
}
