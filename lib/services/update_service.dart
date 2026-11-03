/// TJ Connect — in-app update checker for sideloaded builds.
///
/// Same mechanism as TJ Editor V1.2 / Doner: the app fetches a small JSON
/// manifest from the website and compares its versionCode with the
/// installed one. When a newer version exists, the user is offered an
/// update; the new APK is downloaded and the system install prompt is
/// fired. A sideloaded app can NEVER install silently — Android always
/// requires the user's install tap, and the UI says so honestly.
///
/// Manifest format (served from the website, published separately):
///   {"versionCode": 2, "versionName": "1.1.0",
///    "url": "https://.../tj-connect.apk", "notes": "What's new"}
///
/// The updater is inert until that manifest exists: a missing or
/// unreachable manifest simply means "no update prompt, no error".
///
/// Background downloads (Jaani's order, 3 Nov 2026): APK downloads go
/// through Android's DownloadManager via the 'tj_connect/updater'
/// MethodChannel (system process — the download SURVIVES the app being
/// killed or backgrounded, shows its own notification, auto-resumes).
/// The Dart side polls downloadStatus and fires the install prompt once
/// the download succeeds. A per-version downloadId is persisted in
/// SharedPreferences, so a download started before an app kill is picked
/// back up on the next launch.
///
/// Nag rule: the launch check no longer nags every launch. A version the
/// user dismissed ("بعد میں") is recorded under 'dismissed_update_code'
/// and never prompts again on launch; a future newer version prompts
/// again. The manual check still shows its dialog regardless of
/// dismissal, exactly as before.
///
/// Fallback: if the updater platform channel is unavailable (e.g. a
/// platform without the native code), the service falls back to the old
/// Dart HttpClient download so updates still work.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/strings.dart';

/// One update entry parsed from the version manifest.
class UpdateInfo {
  const UpdateInfo({
    required this.versionCode,
    required this.versionName,
    required this.url,
    required this.notes,
  });

  final int versionCode;
  final String versionName;
  final String url;
  final String notes;
}

/// Live progress of the launch APK download, shown in the in-flow
/// banner (never a modal). Null when no launch download is running.
/// [total] is -1 when the server hides its size (then the banner shows
/// live status text instead of a % — never a fake percentage).
class UpdateDownloadProgress {
  const UpdateDownloadProgress({required this.received, required this.total});

  final int received;
  final int total;

  bool get known => total > 0;
  double get fraction =>
      known ? (received / total).clamp(0.0, 1.0) : 0;
  int get percentDone => known ? (fraction * 100).round() : 0;
  int get percentLeft => known ? 100 - percentDone : 0;
  String get mbLine => known
      ? '${(received / 1000000).toStringAsFixed(1)} MB / '
          '${(total / 1000000).toStringAsFixed(1)} MB'
      : '';
}

class UpdateService {
  /// Fixed manifest URL. The file itself is published later by the
  /// parent (with the stable APK download link); until then this
  /// checker stays silent.
  static const String manifestUrl =
      'https://nigraantv.xyz/apps/tjconnect-version.json';

  /// VersionCode the user dismissed with "بعد میں" — never re-prompted
  /// on launch. A newer versionCode prompts again.
  static const String dismissedKey = 'dismissed_update_code';

  /// Live launch-download progress for the in-flow banner.
  static final ValueNotifier<UpdateDownloadProgress?> launchProgress =
      ValueNotifier<UpdateDownloadProgress?>(null);

  /// Native updater channel (DownloadManager + install intents).
  static const MethodChannel _updater = MethodChannel('tj_connect/updater');

  /// How often the Dart side polls downloadStatus while a download runs.
  static const Duration _pollInterval = Duration(seconds: 2);

  /// Hard cap on a polling session — no infinite polling.
  static const Duration _pollCap = Duration(minutes: 30);

  /// SharedPreferences keys for the per-version system download id.
  static String _dlIdKey(int versionCode) =>
      'updater_download_id_v$versionCode';

  /// True when the updater channel is present (Android). Anything else
  /// (MissingPluginException) means the legacy Dart download is used.
  static Future<bool> get _channelAvailable async {
    try {
      await _updater.invokeMethod<bool>('canInstallPackages');
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Per-version APK file name, so an already-downloaded APK for the
  /// same version is reused instead of re-downloaded.
  static String _apkFileName(int versionCode) =>
      'tjconnect-update-$versionCode.apk';

  static Future<int?> _dismissedCode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(dismissedKey);
    } catch (_) {
      return null;
    }
  }

  static Future<void> _recordDismissed(int versionCode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(dismissedKey, versionCode);
    } catch (_) {
      // Dismissal is best-effort; a missed write only re-prompts once.
    }
  }

  static Future<int?> _savedDownloadId(int versionCode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_dlIdKey(versionCode));
    } catch (_) {
      return null;
    }
  }

  static Future<void> _saveDownloadId(int versionCode, int id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_dlIdKey(versionCode), id);
    } catch (_) {
      // Best-effort: without the id the next launch just re-enqueues.
    }
  }

  static Future<void> _clearDownloadId(int versionCode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_dlIdKey(versionCode));
    } catch (_) {}
  }

  /// Queries the native DownloadManager for a download's state.
  /// Returns the status map, or null when the channel/query fails.
  static Future<Map<String, dynamic>?> _downloadStatus(int id) async {
    try {
      final result = await _updater
          .invokeMethod<Map<dynamic, dynamic>>(
            'downloadStatus',
            {'downloadId': id},
          )
          .timeout(const Duration(seconds: 10));
      if (result == null) return null;
      return Map<String, dynamic>.from(result);
    } catch (_) {
      return null;
    }
  }

  /// Converts a DownloadManager localUri (file://...) to a file path
  /// usable with installApk. Null when unusable.
  static String? _pathFromLocalUri(String? localUri) {
    if (localUri == null || localUri.isEmpty) return null;
    try {
      final uri = Uri.parse(localUri);
      if (uri.scheme == 'file') return uri.toFilePath();
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Returns update info only when a NEWER version exists.
  /// Never throws: any failure (no network, missing manifest, bad
  /// JSON, bad version) simply means "no update prompt".
  static Future<UpdateInfo?> fetchUpdate() async {
    HttpClient? client;
    try {
      client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 15);
      final request = await client.getUrl(Uri.parse(manifestUrl));
      final response =
          await request.close().timeout(const Duration(seconds: 20));
      if (response.statusCode != HttpStatus.ok) return null;
      final body = await response.transform(utf8.decoder).join();
      final data = jsonDecode(body);
      if (data is! Map<String, dynamic>) return null;
      final remoteCode = data['versionCode'];
      final url = data['url'];
      if (remoteCode is! int || url is! String || url.isEmpty) return null;
      final info = await PackageInfo.fromPlatform();
      final currentCode = int.tryParse(info.buildNumber) ?? 0;
      if (remoteCode <= currentCode) return null;
      return UpdateInfo(
        versionCode: remoteCode,
        versionName: (data['versionName'] as String?) ?? 'v$remoteCode',
        url: url,
        notes: (data['notes'] as String?) ?? '',
      );
    } catch (_) {
      return null;
    } finally {
      client?.close(force: true);
    }
  }

  /// Active progress poll — at most one at a time.
  static Timer? _pollTimer;
  static DateTime? _pollStarted;

  static void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _pollStarted = null;
    launchProgress.value = null;
  }

  /// Polls DownloadManager for [downloadId] until it succeeds, fails,
  /// or the cap expires. On success the install prompt is shown (via
  /// [onReady], when the context is still valid). Progress feeds the
  /// in-flow [launchProgress] banner. Never throws, never spins forever.
  static void _pollDownload({
    required BuildContext context,
    required UpdateInfo update,
    required int downloadId,
  }) {
    _stopPolling();
    _pollStarted = DateTime.now();
    launchProgress.value =
        const UpdateDownloadProgress(received: 0, total: -1);
    _pollTimer = Timer.periodic(_pollInterval, (timer) async {
      // Hard cap: stop polling rather than spinning forever.
      if (_pollStarted != null &&
          DateTime.now().difference(_pollStarted!) > _pollCap) {
        _stopPolling();
        return;
      }
      final status = await _downloadStatus(downloadId);
      if (status == null) return; // transient: keep polling.
      final state = (status['status'] ?? 'unknown').toString();
      final received = (status['bytesDownloaded'] as int?) ?? 0;
      final total = (status['bytesTotal'] as int?) ?? -1;
      launchProgress.value =
          UpdateDownloadProgress(received: received, total: total);
      if (state == 'success') {
        timer.cancel();
        _pollTimer = null;
        launchProgress.value = null;
        await _clearDownloadId(update.versionCode);
        final path =
            _pathFromLocalUri(status['localUri']?.toString());
        if (path == null || !context.mounted) return;
        // Re-check dismissal: the user may have dismissed while the
        // download was running.
        if (await _dismissedCode() == update.versionCode) return;
        if (!context.mounted) return;
        _showInstallPrompt(context, update, path);
      } else if (state == 'failed' || state == 'not_found') {
        timer.cancel();
        _pollTimer = null;
        launchProgress.value = null;
        await _clearDownloadId(update.versionCode);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(S.downloadFailed)),
          );
        }
      }
      // running / pending / paused / unknown: keep polling.
    });
  }

  /// Enqueues the APK with DownloadManager and starts polling.
  /// When [announce] is true (manual check), a snackbar tells the user
  /// the download runs in the background.
  static Future<void> _enqueueDownload(
    BuildContext context,
    UpdateInfo update, {
    required bool announce,
  }) async {
    try {
      final id = await _updater
          .invokeMethod<int>(
            'downloadApk',
            {
              'url': update.url,
              'fileName': _apkFileName(update.versionCode),
            },
          )
          .timeout(const Duration(seconds: 15));
      if (id == null) throw StateError('no download id');
      await _saveDownloadId(update.versionCode, id);
      if (announce && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(S.updateBgStarted),
            duration: const Duration(seconds: 4),
          ),
        );
      }
      if (!context.mounted) return;
      _pollDownload(context: context, update: update, downloadId: id);
    } catch (_) {
      // Channel broken mid-call: fall back to the legacy Dart download
      // so the update still works.
      if (!context.mounted) return;
      await _legacyDownloadAndInstall(context, update, announce: announce);
    }
  }

  /// Launch check: silent unless a newer, NOT-dismissed version exists.
  /// A download started before an app kill is picked back up here
  /// (DownloadManager kept it alive in the system process); when it
  /// completes the install prompt is shown ONCE. Otherwise the APK is
  /// enqueued silently and the install prompt appears on completion.
  /// A failed download stays silent on launch.
  static Future<void> checkOnLaunch(BuildContext context) async {
    final update = await fetchUpdate();
    if (update == null || !context.mounted) return;
    if (await _dismissedCode() == update.versionCode) return;

    if (await _channelAvailable) {
      // Resume a download that survived an app kill/restart.
      final savedId = await _savedDownloadId(update.versionCode);
      if (savedId != null) {
        final status = await _downloadStatus(savedId);
        final state = status == null
            ? 'unknown'
            : (status['status'] ?? 'unknown').toString();
        if (state == 'success') {
          await _clearDownloadId(update.versionCode);
          final path =
              _pathFromLocalUri(status!['localUri']?.toString());
          if (path != null && context.mounted) {
            if (await _dismissedCode() == update.versionCode) return;
            if (!context.mounted) return;
            _showInstallPrompt(context, update, path);
            return;
          }
        } else if (state == 'running' ||
            state == 'pending' ||
            state == 'paused' ||
            state == 'unknown') {
          // Still alive in DownloadManager: just resume polling,
          // silently (system notification already shows progress).
          if (!context.mounted) return;
          _pollDownload(
              context: context, update: update, downloadId: savedId);
          return;
        }
        // failed / not_found: fall through and enqueue fresh.
      }
      // Silent background enqueue — no snackbar on launch.
      if (!context.mounted) return;
      await _enqueueDownload(context, update, announce: false);
      return;
    }

    // ---- Legacy path (no native updater channel) ----
    if (!context.mounted) return;
    launchProgress.value =
        const UpdateDownloadProgress(received: 0, total: -1);
    final file = await _downloadApkLegacy(update, onProgress: (r, t) {
      launchProgress.value = UpdateDownloadProgress(received: r, total: t);
    });
    launchProgress.value = null;
    if (file == null || !context.mounted) return;
    if (await _dismissedCode() == update.versionCode) return;
    if (!context.mounted) return;
    _showInstallPromptLegacy(context, update, file);
  }

  /// Manual check: tells the user when nothing newer was found, and
  /// shows the update dialog regardless of dismissal, as before.
  static Future<void> checkManually(BuildContext context) async {
    final update = await fetchUpdate();
    if (!context.mounted) return;
    if (update == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(S.noUpdateFound),
        ),
      );
      return;
    }
    showUpdateDialog(context, update);
  }

  static void showUpdateDialog(BuildContext context, UpdateInfo update) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(S.newVersionTitle(update.versionName)),
        content: Text(
          [
            if (update.notes.isNotEmpty) update.notes,
            S.installManuallyNote,
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _recordDismissed(update.versionCode);
            },
            child: Text(S.later),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              downloadAndInstall(context, update);
            },
            child: Text(S.updateWord),
          ),
        ],
      ),
    );
  }

  /// Install prompt shown once a version's APK is ready. "بعد میں"
  /// dismisses this versionCode for good; "انسٹال کریں" fires the
  /// system prompt via the native channel.
  static void _showInstallPrompt(
    BuildContext context,
    UpdateInfo update,
    String apkPath,
  ) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(S.updateReadyTitle(update.versionName)),
        content: Text(
          [
            if (update.notes.isNotEmpty) update.notes,
            S.updateReadyNote,
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _recordDismissed(update.versionCode);
            },
            child: Text(S.later),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _openInstaller(context, apkPath);
            },
            child: Text(S.installNow),
          ),
        ],
      ),
    );
  }

  /// Fires the system install prompt for [apkPath]. When the app is not
  /// allowed to install unknown apps, the user is told where to enable
  /// it and taken to the settings page.
  static Future<void> _openInstaller(
      BuildContext context, String apkPath) async {
    try {
      final can = await _updater
              .invokeMethod<bool>('canInstallPackages')
              .timeout(const Duration(seconds: 10)) ??
          false;
      if (!context.mounted) return;
      if (!can) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(S.installPromptHelp)),
        );
        await _updater.invokeMethod<void>('openInstallSettings');
        return;
      }
      await _updater
          .invokeMethod<void>('installApk', {'path': apkPath})
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      // Native path failed: fall back to open_filex on the same path.
      if (!context.mounted) return;
      final result = await OpenFilex.open(apkPath);
      if (result.type != ResultType.done && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(S.installPromptHelp)),
        );
      }
    }
  }

  /// Downloads the APK in the BACKGROUND (DownloadManager — survives app
  /// kill) and fires the system install prompt when ready. Never
  /// attempts a silent install. Used by the manual check's "اپ ڈیٹ"
  /// button and the force-update dialog.
  ///
  /// Jaani's order (2 Nov 2026): tapping "اپ ڈیٹ" must NOT lock the app
  /// behind a modal progress dialog. The download runs in the
  /// background, the user keeps using the app, and the install prompt
  /// appears only when the APK is ready.
  static Future<void> downloadAndInstall(
    BuildContext context,
    UpdateInfo update,
  ) async {
    if (await _channelAvailable) {
      // Fast path: a previous download for this version may already
      // have finished — install it directly, no re-download.
      final savedId = await _savedDownloadId(update.versionCode);
      if (savedId != null) {
        final status = await _downloadStatus(savedId);
        if (status != null &&
            (status['status'] ?? '').toString() == 'success') {
          await _clearDownloadId(update.versionCode);
          final path =
              _pathFromLocalUri(status['localUri']?.toString());
          if (path != null && context.mounted) {
            _showInstallPrompt(context, update, path);
            return;
          }
        } else if (status != null &&
            ['running', 'pending', 'paused']
                .contains((status['status'] ?? '').toString())) {
          // Already downloading: announce and just resume polling.
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(S.updateBgStarted),
                duration: const Duration(seconds: 4),
              ),
            );
          }
          if (!context.mounted) return;
          _pollDownload(
              context: context, update: update, downloadId: savedId);
          return;
        }
      }
      // Non-blocking: enqueue in the system DownloadManager, tell the
      // user the download started, then get out of the way. The app
      // stays fully usable while the bytes come down.
      if (!context.mounted) return;
      await _enqueueDownload(context, update, announce: true);
      return;
    }
    if (!context.mounted) return;
    await _legacyDownloadAndInstall(context, update, announce: true);
  }

  // ================= Legacy Dart download (fallback) =================

  /// Legacy install prompt using a [File] (open_filex), for platforms
  /// without the native updater channel.
  static void _showInstallPromptLegacy(
    BuildContext context,
    UpdateInfo update,
    File apkFile,
  ) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(S.updateReadyTitle(update.versionName)),
        content: Text(
          [
            if (update.notes.isNotEmpty) update.notes,
            S.updateReadyNote,
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _recordDismissed(update.versionCode);
            },
            child: Text(S.later),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              final result = await OpenFilex.open(apkFile.path);
              if (result.type != ResultType.done && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(S.installPromptHelp)),
                );
              }
            },
            child: Text(S.installNow),
          ),
        ],
      ),
    );
  }

  /// Downloads the APK with Dart HttpClient (legacy path), reporting
  /// real byte progress through [onProgress] (received, total; total is
  /// -1 when the server hides its size). Returns the file on success,
  /// null on any failure (caller stays silent).
  static Future<File?> _downloadApkLegacy(
    UpdateInfo update, {
    void Function(int received, int total)? onProgress,
  }) async {
    HttpClient? client;
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${_apkFileName(update.versionCode)}');
      client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
      final request = await client.getUrl(Uri.parse(update.url));
      final response =
          await request.close().timeout(const Duration(seconds: 30));
      if (response.statusCode != HttpStatus.ok) return null;
      final total = response.contentLength;
      var received = 0;
      final sink = file.openWrite();
      await for (final chunk in response) {
        received += chunk.length;
        sink.add(chunk);
        onProgress?.call(received, total);
      }
      await sink.close();
      if (await file.length() == 0) return null;
      return file;
    } catch (_) {
      return null;
    } finally {
      client?.close(force: true);
    }
  }

  /// Legacy manual download: non-blocking snackbar, Dart download,
  /// install prompt on completion. Used only without the channel.
  static Future<void> _legacyDownloadAndInstall(
    BuildContext context,
    UpdateInfo update, {
    required bool announce,
  }) async {
    launchProgress.value =
        const UpdateDownloadProgress(received: 0, total: -1);
    if (announce && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(S.updateBgStarted),
          duration: const Duration(seconds: 4),
        ),
      );
    }
    try {
      final downloaded = await _downloadApkLegacy(update,
          onProgress: (r, t) {
        launchProgress.value = UpdateDownloadProgress(received: r, total: t);
      });
      launchProgress.value = null;
      if (!context.mounted) return;
      if (downloaded == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(S.downloadFailed)),
        );
        return;
      }
      _showInstallPromptLegacy(context, update, downloaded);
    } catch (_) {
      launchProgress.value = null;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(S.downloadFailed)),
        );
      }
    }
  }
}
