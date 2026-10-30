import 'dart:async';

import 'package:flutter/material.dart';
import 'package:tj_connect/l10n/strings.dart';
import 'package:tj_connect/screens/calls_tab.dart';
import 'package:tj_connect/screens/chat_list_tab.dart';
import 'package:tj_connect/screens/group_create_screen.dart';
import 'package:tj_connect/screens/settings_screen.dart';
import 'package:tj_connect/screens/splash_screen.dart';
import 'package:tj_connect/screens/users_screen.dart';
import 'package:tj_connect/services/auth_service.dart';
import 'package:tj_connect/services/firebase_service.dart';
import 'package:tj_connect/services/unity_ads_service.dart';
import 'package:tj_connect/services/update_service.dart';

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

  @override
  void initState() {
    super.initState();
    // After first frame: silent launch update check.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_updateChecked) {
        _updateChecked = true;
        unawaited(UpdateService.checkOnLaunch(context));
      }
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
    _authSub?.cancel();
    super.dispose();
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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(S.appName),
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
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: _menu,
            itemBuilder: (_) => const [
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
                  child: const Text(S.dismiss),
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
        items: const [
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
