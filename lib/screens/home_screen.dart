import 'dart:async';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:tj_connect/l10n/strings.dart';
import 'package:tj_connect/screens/calls_tab.dart';
import 'package:tj_connect/screens/chat_list_tab.dart';
import 'package:tj_connect/screens/group_create_screen.dart';
import 'package:tj_connect/screens/settings_screen.dart';
import 'package:tj_connect/screens/splash_screen.dart';
import 'package:tj_connect/screens/users_screen.dart';
import 'package:tj_connect/services/auth_service.dart';
import 'package:tj_connect/services/firebase_service.dart';
import 'package:tj_connect/services/remote_config_service.dart';
import 'package:tj_connect/services/unity_ads_service.dart';
import 'package:tj_connect/services/update_service.dart';
import 'package:url_launcher/url_launcher.dart';

/// Home: bottom nav (Chats | Groups | Calls | Settings), menu,
/// degraded-mode banner, launch update check, Unity interstitials
/// on tab switches (home tabs are never critical flows).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;
  bool _bannerDismissed = false;
  StreamSubscription<void>? _authSub;
  bool _updateChecked = false;
  bool _forceDialogShown = false;

  @override
  void initState() {
    super.initState();
    // Remote config may arrive after the first frame (background refresh)
    // — re-check the force-update gate whenever it changes.
    remoteConfig.notifier.addListener(_onRemoteConfig);
    // After first frame: silent launch update check + force-update gate.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_updateChecked) {
        _updateChecked = true;
        unawaited(UpdateService.checkOnLaunch(context));
      }
      _maybeForceUpdate();
    });
    // Signed out elsewhere → back to splash.
    _authSub = AuthService.userStream.listen((user) {
      if (user == null && mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(builder: (_) => const SplashScreen()),
          (_) => false,
        );
      }
    });
  }

  @override
  void dispose() {
    remoteConfig.notifier.removeListener(_onRemoteConfig);
    _authSub?.cancel();
    super.dispose();
  }

  /// Fires when a fresh remote config arrives — the force-update gate
  /// must be re-evaluated (kill-switch can turn on at any time).
  void _onRemoteConfig() {
    _maybeForceUpdate();
  }

  /// Force-update kill-switch: when the server says this build is too
  /// old, show a NON-dismissible dialog wired into the existing update
  /// flow. Never throws, never traps the user when the update manifest
  /// itself is unreachable (then we simply stay silent).
  Future<void> _maybeForceUpdate() async {
    if (!mounted || _forceDialogShown) return;
    final ForceUpdateConfig fu = remoteConfig.config.forceUpdate;
    if (!fu.enabled || fu.minVersionCode <= 0) return;
    int installedCode = 0;
    try {
      final PackageInfo info = await PackageInfo.fromPlatform();
      installedCode = int.tryParse(info.buildNumber) ?? 0;
    } catch (_) {
      return; // version lookup failed: never block the user on it.
    }
    if (!mounted || _forceDialogShown) return;
    if (installedCode >= fu.minVersionCode) return;
    final UpdateInfo? update = await UpdateService.fetchUpdate();
    if (!mounted || _forceDialogShown) return;
    if (update == null) return;
    _forceDialogShown = true;
    _showForceUpdateDialog(update);
  }

  void _showForceUpdateDialog(UpdateInfo update) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('اہم اپ ڈیٹ درکار ہے'),
          content: Text(
            [
              if (update.notes.isNotEmpty) update.notes,
              'آپ کا ورژن پرانا ہے۔ جاری رکھنے کے لیے اپ ڈیٹ '
                  'انسٹال کرنا ضروری ہے۔',
              'انسٹال کرنے کے لیے آپ کو خود Install دبانا ہوگا — '
                  'ایپ خود بخود انسٹال نہیں ہو سکتی۔',
            ].join('\n\n'),
          ),
          actions: [
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                unawaited(UpdateService.downloadAndInstall(context, update));
              },
              child: const Text('اپ ڈیٹ کریں'),
            ),
          ],
        ),
      ),
    );
  }

  void _selectTab(int i) {
    if (i == _index) return;
    UnityAdsService.maybeShowInterstitial(
      targetIsCritical: false,
      onDone: () {
        if (mounted) setState(() => _index = i);
      },
    );
  }

  Future<void> _menu(String value) async {
    switch (value) {
      case 'group':
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
              builder: (_) => const GroupCreateScreen()),
        );
      case 'chat':
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const UsersScreen()),
        );
      case 'update':
        if (mounted) await UpdateService.checkManually(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      const ChatListTab(groupsOnly: false),
      const ChatListTab(groupsOnly: true),
      const CallsTab(),
      const SettingsScreen(),
    ];
    return Scaffold(
      appBar: AppBar(
        leading: ValueListenableBuilder<RemoteConfig>(
          valueListenable: remoteConfig.notifier,
          builder: (BuildContext context, RemoteConfig cfg, _) {
            final String logoUrl = cfg.logoUrl.trim();
            if (logoUrl.isEmpty) return const Icon(Icons.chat_bubble_outline);
            // Remote logo with graceful fallback to the bundled icon.
            return Padding(
              padding: const EdgeInsets.all(9),
              child: ClipOval(
                child: Image.network(
                  logoUrl,
                  fit: BoxFit.cover,
                  errorBuilder:
                      (BuildContext c, Object e, StackTrace? s) =>
                          const Icon(Icons.chat_bubble_outline),
                ),
              ),
            );
          },
        ),
        title: ValueListenableBuilder<RemoteConfig>(
          valueListenable: remoteConfig.notifier,
          builder: (BuildContext context, RemoteConfig cfg, _) {
            final String name = cfg.displayName.trim();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name.isNotEmpty ? name : S.appName),
                StreamBuilder(
                  stream: AuthService.userStream,
                  builder: (context, snap) {
                    final user = snap.data;
                    return Text(
                      user == null ? '' : S.online,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white70,
                      ),
                    );
                  },
                ),
              ],
            );
          },
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: _menu,
            itemBuilder: (_) => [
              PopupMenuItem(value: 'group', child: Text(S.newGroup)),
              PopupMenuItem(value: 'chat', child: Text(S.newChat)),
              PopupMenuItem(
                  value: 'update', child: Text(S.checkUpdate)),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Server-driven content: announcement bar + sponsored ad card.
          // Both hide gracefully when disabled or when the fetch failed.
          ValueListenableBuilder<RemoteConfig>(
            valueListenable: remoteConfig.notifier,
            builder: (BuildContext context, RemoteConfig cfg, _) {
              final List<Widget> items = <Widget>[];
              if (cfg.announcement.show) {
                items.add(
                  Container(
                    width: double.infinity,
                    color: Theme.of(context).colorScheme.secondaryContainer,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    child: Text(
                      cfg.announcement.text,
                      style: TextStyle(
                        color:
                            Theme.of(context).colorScheme.onSecondaryContainer,
                        fontSize: 13,
                      ),
                    ),
                  ),
                );
              }
              if (cfg.sponsoredAd.show) {
                items.add(_SponsoredAdCard(ad: cfg.sponsoredAd));
              }
              if (items.isEmpty) return const SizedBox.shrink();
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: items,
              );
            },
          ),
          if (!FirebaseService.isReady && !_bannerDismissed)
            MaterialBanner(
              content: Text(
                '${S.firebasePending}'
                '${FirebaseService.initError == null ? '' : '\n${FirebaseService.initError}'}',
              ),
              leading: const Icon(Icons.warning_amber),
              actions: [
                TextButton(
                  onPressed: () =>
                      setState(() => _bannerDismissed = true),
                  child: Text(S.dismiss),
                ),
              ],
            ),
          Expanded(
            child: IndexedStack(index: _index, children: tabs),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: _selectTab,
        type: BottomNavigationBarType.fixed,
        items: [
          BottomNavigationBarItem(
              icon: Icon(Icons.chat), label: S.chats),
          BottomNavigationBarItem(
              icon: Icon(Icons.group), label: S.groups),
          BottomNavigationBarItem(
              icon: Icon(Icons.call), label: S.calls),
          BottomNavigationBarItem(
              icon: Icon(Icons.settings), label: S.settings),
        ],
      ),
    );
  }
}

/// Server-driven sponsored ad card. Shows only when the remote config
/// enables it; the image hides gracefully on load failure; the tap opens
/// the action URL in the external browser (never auto-opens, never blocks).
class _SponsoredAdCard extends StatelessWidget {
  const _SponsoredAdCard({required this.ad});

  final SponsoredAdConfig ad;

  Future<void> _open() async {
    try {
      final Uri uri = Uri.parse(ad.actionUrl);
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Best effort only: a bad ad URL must never crash the app.
    }
  }

  @override
  Widget build(BuildContext context) {
    final String imageUrl = ad.imageUrl.trim();
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: InkWell(
        onTap: _open,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              if (imageUrl.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    imageUrl,
                    width: 56,
                    height: 56,
                    fit: BoxFit.cover,
                    errorBuilder:
                        (BuildContext c, Object e, StackTrace? s) =>
                            const SizedBox.shrink(),
                  ),
                ),
              if (imageUrl.isNotEmpty) const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Sponsored',
                      style: TextStyle(
                        fontSize: 10,
                        color: Theme.of(context).hintColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ad.title,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.open_in_new, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
