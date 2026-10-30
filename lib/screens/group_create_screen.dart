import 'dart:async';

import 'package:flutter/material.dart';
import 'package:tj_connect/l10n/strings.dart';
import 'package:tj_connect/models/app_user.dart';
import 'package:tj_connect/models/chat_thread.dart';
import 'package:tj_connect/screens/chat_screen.dart';
import 'package:tj_connect/services/auth_service.dart';
import 'package:tj_connect/services/chat_service.dart';
import 'package:tj_connect/widgets/user_avatar.dart';

/// Create a group: name + member multi-select.
class GroupCreateScreen extends StatefulWidget {
  const GroupCreateScreen({super.key});

  @override
  State<GroupCreateScreen> createState() => _GroupCreateScreenState();
}

class _GroupCreateScreenState extends State<GroupCreateScreen> {
  final _name = TextEditingController();
  final _search = TextEditingController();
  Timer? _debounce;
  Future<List<AppUser>>? _results;
  final Set<String> _selected = {};
  final Map<String, AppUser> _byUid = {};
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    _results = ChatService.searchUsers('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _name.dispose();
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

  Future<void> _create() async {
    final name = _name.text.trim();
    final uid = AuthService.currentUid;
    if (name.isEmpty || _selected.isEmpty || uid == null) {
      _snack('${S.groupName} / ${S.selectMembers}');
      return;
    }
    setState(() => _creating = true);
    final memberUids = {..._selected, uid}.toList();
    final chatId = await ChatService.createGroup(
      name: name,
      memberUids: memberUids,
    );
    if (!mounted) return;
    setState(() => _creating = false);
    if (chatId == null) {
      _snack(S.somethingWrong);
      return;
    }
    final thread = ChatThread(
      id: chatId,
      type: 'group',
      name: name,
      members: memberUids,
      lastText: '',
      lastSenderId: '',
      lastType: 'text',
      lastMessageAt: DateTime.now(),
      unreadCount: 0,
    );
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ChatScreen.group(thread: thread),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selfUid = AuthService.currentUid;
    return Scaffold(
      appBar: AppBar(title: const Text(S.newGroup)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: S.groupName,
                hintText: S.groupNameHint,
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(S.selectMembers,
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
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
          if (_selected.isNotEmpty)
            SizedBox(
              height: 64,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12),
                children: _selected.map((uid) {
                  final u = _byUid[uid];
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Column(
                      children: [
                        UserAvatar(
                          name: u?.username ?? '?',
                          photoUrl: u?.photoUrl,
                          radius: 20,
                        ),
                        const SizedBox(height: 2),
                        SizedBox(
                          width: 56,
                          child: Text(
                            u?.username ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 10),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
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
                for (final u in users) {
                  _byUid[u.uid] = u;
                }
                if (users.isEmpty) {
                  return const Center(child: Text(S.noUsers));
                }
                return ListView.builder(
                  itemCount: users.length,
                  itemBuilder: (_, i) {
                    final u = users[i];
                    final checked = _selected.contains(u.uid);
                    return CheckboxListTile(
                      value: checked,
                      onChanged: (v) => setState(() {
                        if (v == true) {
                          _selected.add(u.uid);
                        } else {
                          _selected.remove(u.uid);
                        }
                      }),
                      secondary: UserAvatar(
                        name: u.username,
                        photoUrl: u.photoUrl,
                      ),
                      title: Text(u.username),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _creating ? null : _create,
                  child: _creating
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2),
                        )
                      : const Text(S.createGroup),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
