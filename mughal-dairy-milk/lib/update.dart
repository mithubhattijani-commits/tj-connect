/// In-app update (baqi apps jaisa pattern): website manifest check,
/// update dialog, download/install link, "Check for updates" option.
///
/// Manifest: https://nigraantv.xyz/apps/mughal-dairy-version.json
/// Fields: {versionCode:int, versionName:string, url:string,
///          notes:string, minVersionCode:int, forceUpdate:bool}
/// Nayi release par manifest ka versionCode/url update karna hai, aur
/// pubspec version ke saath neeche wale constants bhi bump karne hain.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const kAppVersionName = '1.0.6';
const kAppVersionCode = 7;
const kUpdateManifestUrl =
    'https://nigraantv.xyz/apps/mughal-dairy-version.json';

class UpdateInfo {
  const UpdateInfo({
    required this.versionCode,
    required this.versionName,
    required this.url,
    this.notes = '',
    this.forceUpdate = false,
    this.minVersionCode = 0,
  });

  final int versionCode;
  final String versionName;
  final String url;
  final String notes;
  final bool forceUpdate;
  final int minVersionCode;

  static UpdateInfo? fromJson(Object? decoded) {
    if (decoded is! Map) return null;
    int i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
    // Android ko APK link, iPhone ko IPA link — ek hi manifest.
    final url =
        '${(Platform.isIOS ? decoded['iosUrl'] : null) ?? decoded['url'] ?? decoded['updateUrl'] ?? ''}'
            .trim();
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') return null;
    final code = i(decoded['versionCode']);
    if (code <= 0) return null;
    return UpdateInfo(
      versionCode: code,
      versionName: '${decoded['versionName'] ?? ''}'.trim(),
      url: url,
      notes: '${decoded['notes'] ?? ''}'.trim(),
      forceUpdate: decoded['forceUpdate'] == true || decoded['force'] == true,
      minVersionCode: i(decoded['minVersionCode']),
    );
  }

  bool get isForced =>
      forceUpdate || (minVersionCode > 0 && kAppVersionCode < minVersionCode);

  bool get isNewer => versionCode > kAppVersionCode || isForced;
}

abstract final class UpdateService {
  static const _dismissedKey = 'update_dismissed_version_code';
  static bool _checkedThisSession = false;

  static Future<UpdateInfo?> fetchManifest() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final uri = Uri.parse(
        '$kUpdateManifestUrl?t=${DateTime.now().millisecondsSinceEpoch}',
      );
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      final res = await req.close().timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final body = await res.transform(utf8.decoder).join();
      return UpdateInfo.fromJson(jsonDecode(body));
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Auto check app khulne par ek dafa; manual=true "Check for updates"
  /// se hai — woh dismissed version ko bhi dobara dikhata hai aur
  /// up-to-date / fail par message bhi deta hai.
  static Future<void> checkAndShow(
    BuildContext context, {
    bool manual = false,
  }) async {
    if (!manual && _checkedThisSession) return;
    _checkedThisSession = true;
    final info = await fetchManifest();
    if (!context.mounted) return;
    if (info == null) {
      if (manual) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Update check nahi ho saka, internet check karein.'),
          ),
        );
      }
      return;
    }
    if (!info.isNewer) {
      if (manual) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('App up to date hai.')));
      }
      return;
    }
    if (!manual && !info.isForced) {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getInt(_dismissedKey) == info.versionCode) return;
      if (!context.mounted) return;
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: !info.isForced,
      builder: (ctx) => PopScope(
        canPop: !info.isForced,
        child: AlertDialog(
          title: const Text('Update Available'),
          content: Text(
            'Mughal Dairy Milk ${info.versionName} available hai.'
            '${info.notes.isEmpty ? '' : '\n\n${info.notes}'}',
          ),
          actions: [
            if (!info.isForced)
              TextButton(
                onPressed: () async {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setInt(_dismissedKey, info.versionCode);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Later'),
              ),
            FilledButton(
              onPressed: () async {
                try {
                  await launchUrl(
                    Uri.parse(info.url),
                    mode: LaunchMode.externalApplication,
                  );
                } catch (_) {}
                if (!info.isForced && ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('UPDATE NOW'),
            ),
          ],
        ),
      ),
    );
  }
}
