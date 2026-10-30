import 'dart:async';

import 'package:flutter/material.dart';
import 'package:tj_connect/l10n/strings.dart';
import 'package:tj_connect/models/app_user.dart';
import 'package:tj_connect/screens/call/outgoing_call_screen.dart';
import 'package:tj_connect/screens/chat_screen.dart';
import 'package:tj_connect/services/auth_service.dart';
import 'package:tj_connect/services/call_service.dart';
import 'package:tj_connect/services/chat_service.dart';
import 'package:tj_connect/widgets/user_avatar.dart';

/// Find users, start a chat or a call with them.
class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  Future<List<AppUser>>? _results;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _results = ChatService.searchUsers('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) {
        setState(() => _results = ChatService.searchUsers(q.trim()));
      }
    });
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _openChat(AppUser user) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final chatId = await ChatService.getDirectChatId(user.uid);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) =>
              ChatScreen.direct(chatId: chatId, peer: user),
        ),
      );
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _call(AppUser user) async {
    final err = await CallService.startCall(
      calleeId: user.uid,
      calleeName: user.username,
    );
    if (!mounted) return;
    if (err != null) {
      _snack('${S.callFailed}: $err');
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
          builder: (_) => const OutgoingCallScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selfUid = AuthService.currentUid;
    return Scaffold(
      appBar: AppBar(title: const Text(S.newChat)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _search,
              onChanged: _onSearch,
              decoration: const InputDecoration(
                hintText: S.searchUsersHint,
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<AppUser>>(
              future: _results,
              builder: (context, snap) {
                if (snap.connectionState ==
                    ConnectionState.waiting) {
                  return const Center(
                      child: CircularProgressIndicator());
                }
                final users = (snap.data ?? [])
                    .where((u) => u.uid != selfUid)
                    .toList();
                if (users.isEmpty) {
                  return const Center(child: Text(S.noUsers));
                }
                return ListView.builder(
                  itemCount: users.length,
                  itemBuilder: (_, i) {
                    final u = users[i];
                    return ListTile(
                      leading: UserAvatar(
                        name: u.username,
                        photoUrl: u.photoUrl,
                      ),
                      title: Text(u.username),
                      subtitle: u.online
                          ? const Text(S.online)
                          : null,
                      trailing: IconButton(
                        icon: const Icon(Icons.call,
                            color: Colors.green),
                        onPressed: () => _call(u),
                      ),
                      onTap: _opening ? null : () => _openChat(u),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
