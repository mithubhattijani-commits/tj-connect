/// Multi-mobile sync: jitne mobiles par app install ho, jo data koi
/// bhi add kare sab par show hota hai.
///
/// Backend free hai: nigraantv.xyz Cloudflare Worker + KV
/// (`/api/dairy/state`). Har mobile: pehle cloud data download karke
/// local se merge (id-union, koi entry gum nahi hoti), phir merged
/// data wapas upload. Revision check se do mobiles ek saath likhein
/// to conflict par dobara merge+upload hota hai.
/// Offline ho to data mobile mein rehta hai, net aate hi sync ho jata hai.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';

import 'store.dart';

class DairySync {
  DairySync._();

  static const _url = 'https://nigraantv.xyz/api/dairy/state';
  static const _key = '6e05b6f74804eb5d62caf18562a5587344aa3fc1b816295c';

  static DairyStore? _store;
  static Timer? _poll;
  static Timer? _debounce;
  static bool _running = false;
  static bool _queued = false;
  static bool _checkingNet = false;
  static _ResumeObserver? _observer;

  /// Aakhri connectivity check ka nateeja (null = abhi check nahi hua).
  static bool? lastKnownOnline;
  static DateTime? lastConnectivityCheckAt;
  static bool get isOnline => lastKnownOnline ?? false;

  /// Bina kisi nayi dependency ke internet check: server host ka DNS
  /// lookup. Offline ho to lookup fail/timeout hota hai.
  static Future<bool> hasInternet({
    Duration timeout = const Duration(seconds: 3),
  }) async {
    if (_checkingNet) return lastKnownOnline ?? false;
    _checkingNet = true;
    try {
      final result = await InternetAddress.lookup('nigraantv.xyz')
          .timeout(timeout);
      lastKnownOnline = result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } catch (_) {
      lastKnownOnline = false;
    } finally {
      _checkingNet = false;
      lastConnectivityCheckAt = DateTime.now();
    }
    return lastKnownOnline ?? false;
  }

  static void start(
    DairyStore store, {
    Duration pollInterval = const Duration(seconds: 15),
  }) {
    _store = store;
    store.ensureDeviceId();
    store.onLocalChange = () {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 2), syncNow);
    };
    // App resume par auto-sync (coordinator chahe to onAppResumed()
    // khud bhi bula sakta hai, dono safe hain).
    try {
      _observer ??= _ResumeObserver();
      WidgetsBinding.instance.addObserver(_observer!);
    } catch (_) {
      // Binding na ho (test) to periodic + manual hook kaafi hai.
    }
    syncNow();
    _poll?.cancel();
    // Periodic check: internet wapas aate hi (offline -> online)
    // foran sync; online rahe to doosre mobile ki entry ~15 second
    // ke andar yahan aa jati hai.
    _poll = Timer.periodic(pollInterval, (_) => checkAndSync());
  }

  static void stop() {
    _poll?.cancel();
    _poll = null;
    _debounce?.cancel();
    _debounce = null;
    try {
      if (_observer != null) {
        WidgetsBinding.instance.removeObserver(_observer!);
      }
    } catch (_) {}
    _observer = null;
    _store?.onLocalChange = null;
    _store = null;
  }

  /// Internet check karke sync karo. Offline ho to sync try nahi hoti,
  /// data mobile mein rehta hai aur agla periodic check phir dekhega.
  static Future<bool> checkAndSync() async {
    final online = await hasInternet();
    if (!online) {
      _store?.setSyncStatus('Sync waiting for internet / انٹرنیٹ کا انتظار ہے');
      return false;
    }
    // Online hai (ya internet abhi wapas aaya hai): foran sync.
    return syncNow();
  }

  /// Resume hook API: coordinator lifecycle observer se bula sakta hai
  /// (start() khud bhi observer lagata hai). Internet ho to sync.
  static Future<bool> onAppResumed() => checkAndSync();

  /// Internet wapas aane ki khabar mile to ye bulao.
  static Future<bool> onConnectivityRestored() => checkAndSync();

  static Future<bool> syncNow() async {
    final store = _store;
    if (store == null || !store.loaded) return false;
    if (_running) {
      _queued = true;
      return false;
    }
    _running = true;
    var ok = false;
    try {
      for (var attempt = 0; attempt < 4; attempt++) {
        final remote = await _get();
        if (remote == null) break;
        final rev = remote['rev'] as int? ?? 0;
        final data = remote['data'];
        if (data is Map<String, dynamic>) store.mergeRemote(data);
        final merged = store.exportSyncJson();
        // Kuch naya na ho to upload na karo (KV free writes bachao).
        if (data is Map<String, dynamic> &&
            jsonEncode(_comparable(merged)) == jsonEncode(_comparable(data))) {
          ok = true;
          break;
        }
        final pushed = await _post(rev, merged);
        if (pushed == true) {
          ok = true;
          break;
        }
        if (pushed == null) break; // net/server masla
        // pushed == false: revision badal gaya, dobara merge karo.
      }
    } catch (_) {
      ok = false;
    } finally {
      _running = false;
    }
    lastKnownOnline = ok ? true : lastKnownOnline;
    store.setSyncStatus(
      ok
          ? 'Sync ON — sab mobiles par data same / سب موبائل پر ڈیٹا ایک جیسا'
          : 'Sync waiting for internet / انٹرنیٹ کا انتظار ہے',
      ok: ok,
    );
    if (_queued) {
      _queued = false;
      unawaited(syncNow());
    }
    return ok;
  }

  static Map<String, dynamic> _comparable(Map<String, dynamic> data) =>
      Map<String, dynamic>.from(data)..remove('deviceId');

  static Future<Map<String, dynamic>?> _get() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(Uri.parse(_url));
      req.headers.set('X-Dairy-Key', _key);
      final res = await req.close().timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return null;
      final body = await res.transform(utf8.decoder).join();
      final j = jsonDecode(body);
      return j is Map<String, dynamic> ? j : null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// true = upload ho gaya, false = revision conflict, null = fail.
  static Future<bool?> _post(int baseRev, Map<String, dynamic> data) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.postUrl(Uri.parse(_url));
      req.headers.set('X-Dairy-Key', _key);
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({'baseRev': baseRev, 'data': data}));
      final res = await req.close().timeout(const Duration(seconds: 20));
      await res.drain<void>();
      if (res.statusCode == 200) return true;
      if (res.statusCode == 409) return false;
      return null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}

/// App foreground/resume par auto-sync trigger.
class _ResumeObserver with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(DairySync.onAppResumed());
    }
  }
}
