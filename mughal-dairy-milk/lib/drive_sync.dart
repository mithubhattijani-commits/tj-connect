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

/// Google Drive daily backup ki asal halat (UI isi se dikhaye,
/// andaza na lagaye).
enum DriveBackupState {
  /// Kabhi connect nahi hua / disconnect kar diya.
  notConnected,

  /// Account connect hai, pehla backup abhi tak nahi hua.
  connectedNoBackupYet,

  /// Aaj ka backup Drive par hai.
  backedUpToday,

  /// Connect hai lekin aaj ka backup abhi nahi gaya (purana hai).
  backupDue,

  /// Aakhri koshish fail hui; wajah [DriveStatus.lastError] mein hai.
  lastAttemptFailed,
}

class DriveStatus {
  const DriveStatus({
    required this.connected,
    required this.state,
    this.email,
    this.displayName,
    this.lastBackupAt,
    this.lastError,
    this.lastErrorAt,
    this.syncing = false,
    this.midnightBackupEnabled = false,
    this.nextMidnightAt,
    this.midnightBackupDue = false,
  });

  /// Account kabhi connect hua tha aur disconnect nahi hua.
  final bool connected;

  /// Connected Gmail (aakhri maloom). Null = connect nahi.
  final String? email;
  final String? displayName;

  /// Aakhri kamyab mukammal backup ka waqt (local).
  final DateTime? lastBackupAt;

  /// Aakhri nakami ki asal wajah (English first, Urdu second).
  final String? lastError;
  final DateTime? lastErrorAt;
  final bool syncing;
  final DriveBackupState state;

  /// Raat 12 baje wala automatic backup user ne ON kiya hai ya nahi.
  final bool midnightBackupEnabled;

  /// Agla raat 12 baje ka waqt (sirf jab midnight backup ON ho).
  final DateTime? nextMidnightAt;

  /// Raat 12 wala backup miss ho gaya hai: ON + connected hai lekin
  /// aaj ke din (midnight ke baad) koi kamyab backup nahi hua.
  /// App khulte/resume par ye khud chal jata hai; UI reminder ke
  /// liye bhi yehi flag hai (ek click = DriveSync.syncNow/enable).
  final bool midnightBackupDue;

  String get _when {
    final t = lastBackupAt;
    if (t == null) return '';
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    return '${dateKey(t)} $hh:$mm';
  }

  /// Settings/home ke chhote icon button ke neeche dikhane wali line.
  String get labelEnUr =>
      _baseLabel +
      (midnightBackupEnabled
          ? ' • Night 12 backup ON / رات 12 بجے بیک اپ آن ہے'
          : '');

  String get _baseLabel => switch (state) {
    DriveBackupState.notConnected => 'Drive backup OFF — connect Gmail / ڈرائیو بیک اپ بند ہے، جی میل کنیکٹ کریں',
    DriveBackupState.connectedNoBackupYet =>
      'Drive connected ($email), first backup pending / '
          'ڈرائیو کنیکٹ ہے، پہلا بیک اپ باقی ہے',
    DriveBackupState.backedUpToday =>
      'Drive backup done today $_when ($email) / آج کا بیک اپ ہو گیا',
    DriveBackupState.backupDue =>
      'Drive backup due — last $_when ($email) / '
          'آج کا بیک اپ باقی ہے، آخری $_when',
    DriveBackupState.lastAttemptFailed =>
      'Drive backup failed / بیک اپ نہیں ہوا: ${lastError ?? ''}',
  };
}

/// Google Drive auto-save: ek dafa Google account connect ho jaye to
/// har entry change ke baad Dairy/date mein daily record text + JPG +
/// backup.json khud update ho jata hai. Manual export ki zaroorat nahi.
///
/// ASAL HALAT / OAuth BLOCKER (2026-12-12 code check):
/// Project mein android/app/google-services.json NAHI hai,
/// ios GoogleService-Info.plist / URL scheme NAHI hai, aur koi
/// clientId/serverClientId code mein nahi tha. google_sign_in 7.x ko
/// Android par Google Cloud mein registered Android OAuth client
/// (package com.nigraantv.mughaldairy + release SHA-1) chahiye, warna
/// authenticate() clientConfigurationError deta hai — yani maujooda
/// build mein Drive connect asal phone par fail hoga, backup nahi
/// jayega. Code se jo ho sakta tha kar diya: build waqt
///   --dart-define=GOOGLE_SERVER_CLIENT_ID=WEB_OAUTH_CLIENT_ID
///   --dart-define=GOOGLE_IOS_CLIENT_ID=IOS_OAUTH_CLIENT_ID
/// dein to woh initialize() ko mil jayega (iOS par Info.plist mein
/// reversed client ID URL scheme bhi lazmi hai, woh file coordinator
/// ki hai). Jab tak OAuth setup na ho, status mein asal wajah
/// dikhti hai — jhooti "ON" claim nahi hoti.
///
/// RAAT 12 BAJE BACKUP — ASAL LIMIT: bina nayi background dependency
/// (workmanager waghera) app band / phone band / OS ke app kill
/// karne par theek 12:00 par backup chalana mumkin NAHI; Timer sirf
/// chalti hui app mein chalta hai. Is liye teen hisse hain:
/// 1) App khuli ho to Timer theek raat 12 baje backup karta hai.
/// 2) App start/resume par due check: raat wala backup miss hua ho
///    (aaj midnight ke baad koi kamyab backup nahi) to app khulte hi
///    khud backup ho jata hai — user ko kuch nahi karna.
/// 3) Connected na ho / session khatam ho to status mein reminder
///    label + midnightBackupDue flag aata hai; ek click
///    (enableMidnightBackup) connect + backup dono kar deta hai.
abstract final class DriveSync {
  static const _scope = 'https://www.googleapis.com/auth/drive.file';
  static const _serverClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );
  static const _iosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');

  static const _kEmail = 'drive_connected_email';
  static const _kName = 'drive_connected_name';
  static const _kLastBackup = 'drive_last_backup_at';
  static const _kLastError = 'drive_last_error';
  static const _kLastErrorAt = 'drive_last_error_at';
  static const _kMidnightEnabled = 'drive_midnight_backup_enabled';

  static bool _initialized = false;
  static bool _syncing = false;
  static Timer? _timer;
  static Timer? _midnightTimer;

  /// UI isay sun kar Drive icon/status foran badal sakti hai.
  static final ValueNotifier<DriveStatus?> statusNotifier = ValueNotifier(null);

  static Future<bool> _init() async {
    if (_initialized) return true;
    try {
      await GoogleSignIn.instance.initialize(
        clientId: Platform.isIOS && _iosClientId.isNotEmpty
            ? _iosClientId
            : null,
        serverClientId: _serverClientId.isNotEmpty ? _serverClientId : null,
      );
      _initialized = true;
      return true;
    } catch (e) {
      await _saveError(_describeError(e));
      return false;
    }
  }

  static String _describeError(Object e) {
    if (e is GoogleSignInException) {
      return switch (e.code) {
        GoogleSignInExceptionCode.canceled =>
          'Google sign-in cancelled / سائن ان منسوخ کر دیا',
        GoogleSignInExceptionCode.clientConfigurationError ||
        GoogleSignInExceptionCode.providerConfigurationError =>
          'Google sign-in setup incomplete in this app build '
              '(OAuth client / google-services.json missing) — '
              'Drive backup cannot connect yet / '
              'ایپ میں گوگل سائن ان سیٹ اپ مکمل نہیں، '
              'ڈرائیو بیک اپ ابھی کنیکٹ نہیں ہو سکتا'
              '${e.description == null ? '' : ' (${e.description})'}',
        _ =>
          'Google sign-in failed (${e.code.name}'
              '${e.description == null ? '' : ': ${e.description}'}) / '
              'گوگل سائن ان نہیں ہوا',
      };
    }
    if (e is SocketException) {
      return 'No internet / انٹرنیٹ نہیں ہے';
    }
    return 'Drive error: $e / ڈرائیو میں خرابی';
  }

  static Future<void> _saveError(String message) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kLastError, message);
    await p.setString(_kLastErrorAt, DateTime.now().toIso8601String());
    await _publishStatus();
  }

  static Future<void> _saveAccount(GoogleSignInAccount account) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kEmail, account.email);
    if (account.displayName != null) {
      await p.setString(_kName, account.displayName!);
    }
  }

  /// Maujooda halat, bina sign-in popup ke. Settings khulte hi ye
  /// call kar ke [DriveStatus.labelEnUr] dikhayein.
  static Future<DriveStatus> status() async {
    final p = await SharedPreferences.getInstance();
    final email = p.getString(_kEmail);
    final lastBackup = DateTime.tryParse(p.getString(_kLastBackup) ?? '');
    final lastError = p.getString(_kLastError);
    final lastErrorAt = DateTime.tryParse(p.getString(_kLastErrorAt) ?? '');
    final connected = email != null && email.isNotEmpty;
    final DriveBackupState state;
    if (!connected) {
      // Connect ki koshish fail hui thi to wajah dikhao, warna OFF.
      state = lastError != null
          ? DriveBackupState.lastAttemptFailed
          : DriveBackupState.notConnected;
    } else if (lastError != null &&
        (lastBackup == null ||
            (lastErrorAt != null && lastErrorAt.isAfter(lastBackup)))) {
      state = DriveBackupState.lastAttemptFailed;
    } else if (lastBackup == null) {
      state = DriveBackupState.connectedNoBackupYet;
    } else if (dateKey(lastBackup) == dateKey(DateTime.now())) {
      state = DriveBackupState.backedUpToday;
    } else {
      state = DriveBackupState.backupDue;
    }
    final midnightEnabled = p.getBool(_kMidnightEnabled) ?? false;
    return DriveStatus(
      connected: connected,
      email: email,
      displayName: p.getString(_kName),
      lastBackupAt: lastBackup,
      lastError: lastError,
      lastErrorAt: lastErrorAt,
      syncing: _syncing,
      state: state,
      midnightBackupEnabled: midnightEnabled,
      nextMidnightAt: midnightEnabled ? nextMidnight() : null,
      midnightBackupDue: isMidnightBackupDue(
        enabled: midnightEnabled,
        connected: connected,
        lastBackupAt: lastBackup,
      ),
    );
  }

  static Future<void> _publishStatus() async {
    statusNotifier.value = await status();
  }

  /// Settings se ek dafa connect; us ke baad auto-save chalta rahega.
  /// Nakami par wajah status().lastError mein milti hai.
  static Future<bool> connectAndSync(DairyStore store) async {
    if (!await _init()) return false;
    try {
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: const [_scope],
      );
      await _saveAccount(account);
      await account.authorizationClient.authorizeScopes(const [_scope]);
      return await syncNow(store, interactive: true);
    } catch (e) {
      await _saveError(_describeError(e));
      return false;
    }
  }

  /// Drive disconnect: Google permission revoke + local halat saaf.
  /// Drive par pehle se gaya backup delete NAHI hota.
  static Future<bool> disconnect() async {
    _timer?.cancel();
    _midnightTimer?.cancel();
    _midnightTimer = null;
    var ok = true;
    if (await _init()) {
      try {
        await GoogleSignIn.instance.disconnect();
      } catch (_) {
        try {
          await GoogleSignIn.instance.signOut();
        } catch (e) {
          ok = false;
          await _saveError(_describeError(e));
        }
      }
    }
    final p = await SharedPreferences.getInstance();
    await p.remove(_kEmail);
    await p.remove(_kName);
    await p.setBool(_kMidnightEnabled, false);
    if (ok) {
      await p.remove(_kLastError);
      await p.remove(_kLastErrorAt);
    }
    await _publishStatus();
    return ok;
  }

  static void schedule(DairyStore store) {
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 5), () => syncNow(store));
  }

  // ---- Raat 12 baje automatic backup ----

  /// [from] ke baad wala pehla raat 12:00 (local). Pure, testable.
  static DateTime nextMidnight([DateTime? from]) {
    final now = from ?? DateTime.now();
    return DateTime(now.year, now.month, now.day + 1);
  }

  /// Raat wala backup due hai ya nahi. Pure, testable.
  /// Due = ON + connected + aaj midnight ke baad koi kamyab backup
  /// nahi hua (raat 12 wala miss ho gaya, ya pehla backup baqi hai).
  static bool isMidnightBackupDue({
    required bool enabled,
    required bool connected,
    DateTime? lastBackupAt,
    DateTime? now,
  }) {
    if (!enabled || !connected) return false;
    if (lastBackupAt == null) return true;
    final n = now ?? DateTime.now();
    final todayMidnight = DateTime(n.year, n.month, n.day);
    return lastBackupAt.isBefore(todayMidnight);
  }

  /// Ek click se raat 12 backup ON: Gmail connected na ho to pehle
  /// connect (sign-in popup) + pehla backup, phir flag persist +
  /// midnight timer. Connect fail/cancel ho to flag ON nahi hota
  /// aur wajah status().lastError mein aati hai — jhoota ON nahi.
  /// Return: ON ho gaya ya nahi.
  static Future<bool> enableMidnightBackup(DairyStore store) async {
    final before = await status();
    if (!before.connected) {
      final ok = await connectAndSync(store);
      if (!ok && !(await status()).connected) return false;
    }
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kMidnightEnabled, true);
    _scheduleMidnightTimer(store);
    await _publishStatus();
    // Pehla/raat wala backup due ho to abhi kar do, 12 ka wait nahi.
    if ((await status()).midnightBackupDue) {
      await syncNow(store);
    }
    return true;
  }

  static Future<void> disableMidnightBackup() async {
    _midnightTimer?.cancel();
    _midnightTimer = null;
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kMidnightEnabled, false);
    await _publishStatus();
  }

  /// App start par ek dafa call karein: flag ON ho to midnight timer
  /// lag jata hai aur miss hua raat wala backup foran ho jata hai.
  static Future<void> startMidnightSchedule(DairyStore store) =>
      onAppResumed(store);

  /// App resume (wapas foreground) par call karein: timer dobara set
  /// (clock/zone tabdeeli se mehfooz) + due ho to khud backup.
  /// Connected na ho to kuch nahi hota; UI status().midnightBackupDue
  /// / labelEnUr se reminder dikha kar ek click enable de sakti hai.
  static Future<void> onAppResumed(DairyStore store) async {
    final s = await status();
    if (!s.midnightBackupEnabled) return;
    _scheduleMidnightTimer(store);
    if (s.midnightBackupDue) {
      await syncNow(store);
    }
  }

  static void _scheduleMidnightTimer(DairyStore store) {
    _midnightTimer?.cancel();
    // 12:00 ke 5 second baad, taake date badal chuki ho aur naye din
    // ki folder ke saath pichle din ka mukammal record chala jaye.
    final target = nextMidnight().add(const Duration(seconds: 5));
    _midnightTimer = Timer(target.difference(DateTime.now()), () async {
      await syncNow(store);
      _scheduleMidnightTimer(store); // agle din ke liye
    });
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
      if (account == null) {
        // Popup ke baghair account nahi mila. Kabhi connect hi nahi
        // hua to ye error nahi hai; connect tha to session khatam.
        final p = await SharedPreferences.getInstance();
        if (p.getString(_kEmail) != null) {
          await _saveError(
            'Google session ended — connect Drive again / '
            'گوگل سیشن ختم ہو گیا، ڈرائیو دوبارہ کنیکٹ کریں',
          );
        }
        return null;
      }
      await _saveAccount(account);
      final auth = interactive
          ? await account.authorizationClient.authorizeScopes(const [_scope])
          : await account.authorizationClient.authorizationForScopes(const [
              _scope,
            ]);
      if (auth == null) {
        await _saveError(
          'Drive permission not granted — connect Drive again / '
          'ڈرائیو کی اجازت نہیں ملی، دوبارہ کنیکٹ کریں',
        );
        return null;
      }
      return auth.accessToken;
    } catch (e) {
      await _saveError(_describeError(e));
      return null;
    }
  }

  static Future<bool> syncNow(
    DairyStore store, {
    bool interactive = false,
  }) async {
    if (_syncing || !store.loaded) return false;
    final token = await _token(interactive: interactive);
    if (token == null) {
      await _publishStatus();
      return false;
    }
    _syncing = true;
    await _publishStatus();
    try {
      final api = _DriveApi(token);
      final dairyFolder = await api.ensureFolder('Dairy', null);
      if (dairyFolder == null) {
        await _saveError(
          api.lastError ??
              'Drive folder could not be created / ڈرائیو فولڈر نہیں بنا',
        );
        return false;
      }
      final prefs = await SharedPreferences.getInstance();
      final dates = <String>{
        dateKey(DateTime.now()),
        ...store.entries.map((e) => e.date),
      }.toList()..sort();
      final backup = store.exportBackupJson();
      var allOk = true;
      for (final date in dates) {
        final text = buildDailyReport(store, date);
        final hash = Object.hash(text, backup).toString();
        if (!interactive && prefs.getString('drive_hash_$date') == hash) {
          continue; // ye date pehle hi Drive par hai, tabdeel nahi hui
        }
        final folder = await api.ensureFolder(date, dairyFolder);
        if (folder == null) {
          allOk = false;
          continue;
        }
        final jpg = await _reportJpg(text);
        var dateOk = await api.upsert(
          folder,
          'daily-record.txt',
          'text/plain',
          utf8.encode(text),
        );
        dateOk =
            await api.upsert(folder, 'daily-record.jpg', 'image/jpeg', jpg) &&
            dateOk;
        dateOk =
            await api.upsert(
              folder,
              'backup.json',
              'application/json',
              utf8.encode(backup),
            ) &&
            dateOk;
        if (dateOk) {
          await prefs.setString('drive_hash_$date', hash);
        } else {
          allOk = false;
        }
      }
      if (allOk) {
        await prefs.setString(_kLastBackup, DateTime.now().toIso8601String());
        await prefs.remove(_kLastError);
        await prefs.remove(_kLastErrorAt);
      } else {
        await _saveError(
          api.lastError ??
              'Some dates could not upload to Drive / '
                  'کچھ تاریخوں کا بیک اپ ڈرائیو پر نہیں گیا',
        );
      }
      return allOk;
    } catch (e) {
      await _saveError(_describeError(e));
      return false;
    } finally {
      _syncing = false;
      await _publishStatus();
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

  /// Aakhri HTTP nakami ki wajah (status code samet), UI ke liye.
  String? lastError;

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
      if (res.statusCode < 200 || res.statusCode >= 300) {
        lastError =
            'Drive upload failed (HTTP ${res.statusCode}) / '
            'ڈرائیو اپ لوڈ نہیں ہوا'
            '${res.statusCode == 401 || res.statusCode == 403 ? ' — permission/session check karein' : ''}';
        return null;
      }
      return text.isEmpty ? {} : jsonDecode(text);
    } on SocketException {
      lastError = 'No internet / انٹرنیٹ نہیں ہے';
      return null;
    } catch (e) {
      lastError = 'Drive error: $e / ڈرائیو میں خرابی';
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
