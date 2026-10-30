import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:intl/intl.dart';
import 'package:tj_connect/l10n/strings.dart';
import 'package:tj_connect/models/app_user.dart';
import 'package:tj_connect/models/chat_thread.dart';
import 'package:tj_connect/screens/chat_screen.dart';
import 'package:tj_connect/screens/users_screen.dart';
import 'package:tj_connect/services/admob_service.dart';
import 'package:tj_connect/services/auth_service.dart';
import 'package:tj_connect/services/chat_service.dart';
import 'package:tj_connect/widgets/user_avatar.dart';

/// Thread list. [groupsOnly] filters group threads for the Groups tab.
/// Ends with an AdMob banner (guarded: silent if it fails to load).
class ChatListTab extends StatelessWidget {
  const ChatListTab({super.key, required this.groupsOnly});

  final bool groupsOnly;

  @override
  Widget build(BuildContext context) {
    final uid = AuthService.currentUid;
    if (uid == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<ChatThread>>(
              stream: ChatService.threadsStream(uid),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(
                      child: CircularProgressIndicator());
                }
                var threads = snap.data ?? [];
                threads = threads
                    .where((t) => groupsOnly
                        ? t.type == 'group'
                        : t.type != 'group')
                    .toList();
                if (threads.isEmpty) {
                  return Center(
                    child: Text(
                      groupsOnly ? S.noGroups : S.noChats,
                      style: const TextStyle(fontSize: 15),
                    ),
                  );
                }
                return ListView.builder(
                  itemCount: threads.length,
                  itemBuilder: (_, i) => _ThreadTile(
                    thread: threads[i],
                    selfUid: uid,
                  ),
                );
              },
            ),
          ),
          const _AdBanner(),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
              builder: (_) => const UsersScreen()),
        ),
        child: const Icon(Icons.chat),
      ),
    );
  }
}

class _ThreadTile extends StatelessWidget {
  const _ThreadTile({required this.thread, required this.selfUid});

  final ChatThread thread;
  final String selfUid;

  String _peerUid() {
    for (final m in thread.members) {
      if (m != selfUid) return m;
    }
    return selfUid;
  }

  String _preview() {
    switch (thread.lastType) {
      case 'photo':
        return S.photoLabel;
      case 'voice':
        return S.voiceLabel;
      default:
        return thread.lastText;
    }
  }

  String _timeLabel() {
    final at = thread.lastMessageAt;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(at.year, at.month, at.day);
    final diff = today.difference(day).inDays;
    if (diff <= 0) return DateFormat.Hm().format(at);
    if (diff == 1) return S.yesterday;
    return DateFormat('d/M/yy').format(at);
  }

  void _open(BuildContext context) {
    if (thread.type == 'group') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatScreen.group(thread: thread),
        ),
      );
      return;
    }
    // Direct: fetch peer for presence + name, then open.
    ChatService.getUser(_peerUid()).then((peer) {
      if (!context.mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatScreen.direct(
            chatId: thread.id,
            peer: peer ??
                AppUser(
                  uid: _peerUid(),
                  username: thread.name,
                  usernameLower: thread.name.toLowerCase(),
                  email: '',
                  online: false,
                  lastSeen: DateTime.fromMillisecondsSinceEpoch(0),
                ),
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final isGroup = thread.type == 'group';
    return ListTile(
      onTap: () => _open(context),
      leading: isGroup
          ? UserAvatar(
              name: thread.name,
              photoUrl: thread.photoUrl,
              radius: 26,
            )
          : StreamBuilder<AppUser?>(
              stream: ChatService.userStream(_peerUid()),
              builder: (context, snap) {
                final peer = snap.data;
                return Stack(
                  children: [
                    UserAvatar(
                      name: peer?.username ?? thread.name,
                      photoUrl: peer?.photoUrl ?? thread.photoUrl,
                      radius: 26,
                    ),
                    if (peer?.online == true)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: Colors.green,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Theme.of(context)
                                  .scaffoldBackgroundColor,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
      title: Text(
        thread.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        _preview(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            _timeLabel(),
            style: TextStyle(
              fontSize: 12,
              color: thread.unreadCount > 0
                  ? Theme.of(context).colorScheme.primary
                  : Colors.grey,
            ),
          ),
          if (thread.unreadCount > 0) ...[
            const SizedBox(height: 4),
            CircleAvatar(
              radius: 10,
              backgroundColor:
                  Theme.of(context).colorScheme.primary,
              child: Text(
                '${thread.unreadCount}',
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// AdMob banner pinned under the chat list.
/// Any failure (init or load) renders nothing — never blocks the UI.
class _AdBanner extends StatefulWidget {
  const _AdBanner();

  @override
  State<_AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<_AdBanner> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final ad = BannerAd(
        size: AdSize.banner,
        adUnitId: AdMobService.bannerAdUnitId,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (ad) {
            if (mounted) setState(() => _loaded = true);
          },
          onAdFailedToLoad: (ad, _) => ad.dispose(),
        ),
      );
      _ad = ad;
      await ad.load();
    } catch (_) {
      // Silent: ads never break the chat list.
    }
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (!_loaded || ad == null) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: SizedBox(
        width: double.infinity,
        height: AdSize.banner.height.toDouble(),
        child: AdWidget(ad: ad),
      ),
    );
  }
}
