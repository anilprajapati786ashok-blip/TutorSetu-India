import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class AutoUpdateService {
  static const String _latestReleaseUrl =
      'https://api.github.com/repos/anilprajapati786ashok-blip/TutorSetu-India/releases/latest';
  static bool _checkedThisLaunch = false;

  static Future<void> checkForUpdate(BuildContext context, {required String apkAssetName}) async {
    if (kIsWeb || _checkedThisLaunch) return;
    _checkedThisLaunch = true;
    try {
      final info = await PackageInfo.fromPlatform();
      final localBuild = int.tryParse(info.buildNumber) ?? 1;

      final res = await http.get(
        Uri.parse(_latestReleaseUrl),
        headers: {'Accept': 'application/vnd.github+json'},
      );
      if (res.statusCode != 200) return;

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final tagName = (data['tag_name'] ?? '').toString();
      final match = RegExp(r'(\d+)$').firstMatch(tagName);
      if (match == null) return;
      final remoteBuild = int.tryParse(match.group(1)!) ?? 0;
      if (remoteBuild <= localBuild) return;

      final prefs = await SharedPreferences.getInstance();
      final dismissedBuild = prefs.getInt('dismissed_update_build') ?? 0;
      if (remoteBuild <= dismissedBuild) return;

      final assets = data['assets'] as List<dynamic>? ?? [];
      String? downloadUrl;
      for (final a in assets) {
        final name = (a['name'] ?? '').toString();
        if (name == apkAssetName) {
          downloadUrl = a['browser_download_url']?.toString();
          break;
        }
      }
      if (downloadUrl == null || !context.mounted) return;

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('New Update Available', style: TextStyle(color: Color(0xFF0A1F5C), fontWeight: FontWeight.w800)),
          content: Text(
            'A newer version of TutorSetu ($tagName) is available.\nCurrent build: #$localBuild → Latest build: #$remoteBuild',
            style: const TextStyle(fontSize: 13.5),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await prefs.setInt('dismissed_update_build', remoteBuild);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Later'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6B00), foregroundColor: Colors.white),
              onPressed: () async {
                Navigator.pop(ctx);
                await launchUrl(Uri.parse(downloadUrl!), mode: LaunchMode.externalApplication);
              },
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('Download & Install Update'),
            ),
          ],
        ),
      );
    } catch (_) {}
  }
}
