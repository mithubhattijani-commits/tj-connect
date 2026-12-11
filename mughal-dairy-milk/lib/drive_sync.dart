import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'report.dart';
import 'store.dart';

/// Google Drive auto-save: ek dafa Google account connect ho jaye to
/// har entry change ke baad Dairy/date mein daily record text + JPG
/// khud update ho jata hai. Manual export ki zaroorat nahi.
abstract final class DriveSync {
  static const _scope = 'https://www.googleapis.com/auth/drive.file';
  static bool _initialized = false;
  static bool _syncing = false;
  static Timer? _timer;

  static Future<bool> _init() async {
    if (_initialized) return true;
    try {
      await GoogleSignIn.instance.initialize();
      _initialized = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Settings se ek dafa connect; us ke baad auto-save chalta rahega.
  static Future<bool> connectAndSync(DairyStore store) async {
    if (!await _init()) return false;
    try {
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: const [_scope],
      );
      await account.authorizationClient.authorizeScopes(const [_scope]);
      return await syncNow(store, interactive: true);
    } catch (_) {
      return false;
    }
  }

  static void schedule(DairyStore store) {
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 5), () => syncNow(store));
  }

  static Future<String?> _token({required bool interactive}) async {
    if (!await _init()) return null;
    try {
      var account = await GoogleSignIn.instance
          .attemptLightweightAuthentication();
      if (account == null && interactive) {
        account = await GoogleSignIn.instance.authenticate(
          scopeHint: const [_scope],
        );
      }
      if (account == null) return null;
      final auth = interactive
          ? await account.authorizationClient.authorizeScopes(const [_scope])
          : await account.authorizationClient.authorizationForScopes(const [
              _scope,
            ]);
      return auth?.accessToken;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> syncNow(
    DairyStore store, {
    bool interactive = false,
  }) async {
    if (_syncing || !store.loaded) return false;
    final token = await _token(interactive: interactive);
    if (token == null) return false;
    _syncing = true;
    try {
      final api = _DriveApi(token);
      final dairyFolder = await api.ensureFolder('Dairy', null);
      if (dairyFolder == null) return false;
      final prefs = await SharedPreferences.getInstance();
      final dates = <String>{
        dateKey(DateTime.now()),
        ...store.entries.map((e) => e.date),
      }.toList()..sort();
      var ok = true;
      for (final date in dates) {
        final text = buildDailyReport(store, date);
        final backup = store.exportBackupJson();
        final hash = Object.hash(text, backup).toString();
        if (!interactive && prefs.getString('drive_hash_$date') == hash) {
          continue;
        }
        final folder = await api.ensureFolder(date, dairyFolder);
        if (folder == null) {
          ok = false;
          continue;
        }
        final jpg = await _reportJpg(text);
        ok =
            await api.upsert(
              folder,
              'daily-record.txt',
              'text/plain',
              utf8.encode(text),
            ) &&
            ok;
        ok =
            await api.upsert(folder, 'daily-record.jpg', 'image/jpeg', jpg) &&
            ok;
        ok =
            await api.upsert(
              folder,
              'backup.json',
              'application/json',
              utf8.encode(backup),
            ) &&
            ok;
        if (ok) await prefs.setString('drive_hash_$date', hash);
      }
      return ok;
    } catch (_) {
      return false;
    } finally {
      _syncing = false;
    }
  }

  static Future<List<int>> _reportJpg(String text) async {
    final lines = text.split('\n');
    const width = 1080.0;
    final height = (120 + lines.length * 42).toDouble();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, height),
      Paint()..color = Colors.white,
    );
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, width, 86),
      Paint()..color = const Color(0xFF062B17),
    );
    void draw(String s, double y, double size, Color color, bool bold) {
      final builder =
          ui.ParagraphBuilder(
              ui.ParagraphStyle(
                fontSize: size,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
              ),
            )
            ..pushStyle(ui.TextStyle(color: color, fontSize: size))
            ..addText(s);
      final p = builder.build()
        ..layout(const ui.ParagraphConstraints(width: width - 80));
      canvas.drawParagraph(p, Offset(40, y));
    }

    draw('Mughal Dairy Milk', 22, 34, Colors.white, true);
    var y = 112.0;
    for (final line in lines.skip(2)) {
      draw(line, y, 27, const Color(0xFF17211A), !line.startsWith(' '));
      y += 42;
    }
    final image = await recorder.endRecording().toImage(
      width.toInt(),
      height.toInt(),
    );
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final decoded = img.decodePng(png!.buffer.asUint8List())!;
    return img.encodeJpg(decoded, quality: 92);
  }
}

class _DriveApi {
  _DriveApi(this.token);
  final String token;

  Future<dynamic> _request(
    String method,
    Uri uri, {
    List<int>? body,
    String? contentType,
  }) async {
    final client = HttpClient();
    try {
      final req = await client.openUrl(method, uri);
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      if (contentType != null) {
        req.headers.set(HttpHeaders.contentTypeHeader, contentType);
      }
      if (body != null) req.add(body);
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      return text.isEmpty ? {} : jsonDecode(text);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<String?> _find(String name, String? parent) async {
    final parentQuery = parent == null
        ? "'root' in parents"
        : "'$parent' in parents";
    final q =
        "name = '${name.replaceAll("'", "\\'")}' and $parentQuery and trashed = false";
    final uri = Uri.https('www.googleapis.com', '/drive/v3/files', {
      'q': q,
      'fields': 'files(id,name)',
      'pageSize': '1',
    });
    final data = await _request('GET', uri);
    final files = data is Map ? data['files'] as List? : null;
    return files == null || files.isEmpty ? null : files.first['id'] as String?;
  }

  Future<String?> ensureFolder(String name, String? parent) async {
    final existing = await _find(name, parent);
    if (existing != null) return existing;
    final data = await _request(
      'POST',
      Uri.https('www.googleapis.com', '/drive/v3/files'),
      body: utf8.encode(
        jsonEncode({
          'name': name,
          'mimeType': 'application/vnd.google-apps.folder',
          if (parent != null) 'parents': [parent],
        }),
      ),
      contentType: 'application/json',
    );
    return data is Map ? data['id'] as String? : null;
  }

  Future<bool> upsert(
    String parent,
    String name,
    String mime,
    List<int> bytes,
  ) async {
    final existing = await _find(name, parent);
    const boundary = 'mughal_dairy_boundary';
    final metadata = jsonEncode({
      'name': name,
      if (existing == null) 'parents': [parent],
    });
    final body = <int>[
      ...utf8.encode(
        '--$boundary\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n$metadata\r\n'
        '--$boundary\r\nContent-Type: $mime\r\n\r\n',
      ),
      ...bytes,
      ...utf8.encode('\r\n--$boundary--'),
    ];
    final uri = existing == null
        ? Uri.https('www.googleapis.com', '/upload/drive/v3/files', {
            'uploadType': 'multipart',
          })
        : Uri.https('www.googleapis.com', '/upload/drive/v3/files/$existing', {
            'uploadType': 'multipart',
          });
    final data = await _request(
      existing == null ? 'POST' : 'PATCH',
      uri,
      body: body,
      contentType: 'multipart/related; boundary=$boundary',
    );
    return data != null;
  }
}
