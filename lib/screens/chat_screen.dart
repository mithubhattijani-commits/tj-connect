import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:tj_connect/l10n/strings.dart';
import 'package:tj_connect/models/app_user.dart';
import 'package:tj_connect/models/chat_message.dart';
import 'package:tj_connect/models/chat_thread.dart';
import 'package:tj_connect/models/pinned_message.dart';
import 'package:tj_connect/screens/call/outgoing_call_screen.dart';
import 'package:tj_connect/services/auth_service.dart';
import 'package:tj_connect/services/call_service.dart';
import 'package:tj_connect/services/chat_service.dart';
import 'package:tj_connect/theme.dart';
import 'package:tj_connect/widgets/message_bubble.dart';
import 'package:tj_connect/widgets/typing_indicator.dart';
import 'package:tj_connect/widgets/user_avatar.dart';

/// The core screen: message list + input bar + presence + voice.
class ChatScreen extends StatefulWidget {
  const ChatScreen.direct({
    super.key,
    required this.chatId,
    required this.peer,
  })  : isGroup = false,
        thread = null;

  /// Group constructor is intentionally non-const: deriving chatId from
  /// thread.id is not a constant expression, and thread is required here
  /// so the null-assertion is safe.
  ChatScreen.group({
    super.key,
    required this.thread,
  })  : isGroup = true,
        chatId = thread!.id,
        peer = null;

  final String chatId;
  final bool isGroup;
  final AppUser? peer;
  final ChatThread? thread;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _text = TextEditingController();
  final _searchText = TextEditingController();
  final _scroll = ScrollController();
  final _picker = ImagePicker();
  final _recorder = AudioRecorder();

  Timer? _typingTimer;
  Timer? _recTimer;
  bool _sendingPhoto = false;
  bool _recording = false;
  bool _searching = false;
  String _query = '';
  DateTime? _recStart;
  final Map<String, Future<AppUser?>> _userCache = {};

  /// Marks the bubble of the currently pinned message so the pinned
  /// banner can scroll it into view.
  final GlobalKey _pinKey = GlobalKey();

  String get _uid => AuthService.currentUid ?? '';

  List<String> get _members {
    if (widget.isGroup) return widget.thread?.members ?? [_uid];
    return [_uid, widget.peer?.uid ?? ''];
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    _recTimer?.cancel();
    _text.dispose();
    _searchText.dispose();
    _scroll.dispose();
    _recorder.dispose();
    if (_uid.isNotEmpty) {
      unawaited(ChatService.setTyping(widget.chatId, _uid, false));
    }
    super.dispose();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // ---------- presence / typing subtitle ----------

  String _timeAgo(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return S.timeJustNow();
    if (d.inMinutes < 60) return S.minutesAgo(d.inMinutes);
    if (d.inHours < 24) return S.hoursAgo(d.inHours);
    return DateFormat('d MMM, h:mm a').format(t);
  }

  Widget _subtitle() {
    if (widget.isGroup) {
      return StreamBuilder<Map<String, bool>>(
        stream: ChatService.typingStream(widget.chatId),
        builder: (context, snap) {
          final typing = (snap.data ?? {})
              .entries
              .where((e) => e.value && e.key != _uid)
              .map((e) => e.key)
              .toList();
          if (typing.isEmpty) {
            return Text(S.membersCount(_members.length),
                style: _subStyle());
          }
          return const TypingIndicator();
        },
      );
    }
    final peer = widget.peer;
    if (peer == null) return Text('', style: _subStyle());
    return StreamBuilder<AppUser?>(
      stream: ChatService.userStream(peer.uid),
      builder: (context, snap) {
        final u = snap.data ?? peer;
        return StreamBuilder<Map<String, bool>>(
          stream: ChatService.typingStream(widget.chatId),
          builder: (context, tSnap) {
            if (tSnap.data?[peer.uid] == true) {
              return const TypingIndicator();
            }
            if (u.online) {
              return Text(S.online, style: _subStyle());
            }
            return Text('${S.lastSeen} ${_timeAgo(u.lastSeen)}',
                style: _subStyle());
          },
        );
      },
    );
  }

  TextStyle _subStyle() =>
      const TextStyle(fontSize: 12, color: Colors.white70);

  // ---------- sending ----------

  Future<void> _sendText() async {
    final text = _text.text.trim();
    if (text.isEmpty || _uid.isEmpty) return;
    _text.clear();
    _stopTypingSoon();
    final err = await ChatService.sendText(widget.chatId, text);
    if (err != null) _snack(err);
  }

  Future<void> _pickPhoto() async {
    if (_uid.isEmpty) return;
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1280,
    );
    if (picked == null || !mounted) return;
    setState(() => _sendingPhoto = true);
    final err =
        await ChatService.sendPhoto(widget.chatId, File(picked.path));
    if (mounted) setState(() => _sendingPhoto = false);
    if (err != null) _snack(err);
  }

  Future<void> _startRecording() async {
    if (_recording || _uid.isEmpty) return;
    try {
      if (!await _recorder.hasPermission()) return;
      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: path,
      );
      setState(() {
        _recording = true;
        _recStart = DateTime.now();
      });
      _recTimer?.cancel();
      _recTimer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => mounted ? setState(() {}) : null,
      );
    } catch (_) {
      // Recording unavailable: stay silent, keep text input working.
    }
  }

  Future<void> _stopRecording({bool send = true}) async {
    if (!_recording) return;
    String? path;
    try {
      path = await _recorder.stop();
    } catch (_) {
      path = null;
    }
    _recTimer?.cancel();
    final ms = _recStart == null
        ? 0
        : DateTime.now().difference(_recStart!).inMilliseconds;
    if (mounted) setState(() => _recording = false);
    if (send && path != null && ms > 500 && mounted) {
      final err =
          await ChatService.sendVoice(widget.chatId, File(path), ms);
      if (err != null) _snack(err);
    }
  }

  void _onTextChanged(String v) {
    if (_uid.isEmpty) return;
    unawaited(ChatService.setTyping(widget.chatId, _uid, v.isNotEmpty));
    _typingTimer?.cancel();
    if (v.isNotEmpty) {
      _typingTimer = Timer(const Duration(seconds: 2), _stopTypingSoon);
    }
  }

  void _stopTypingSoon() {
    _typingTimer?.cancel();
    if (_uid.isNotEmpty) {
      unawaited(ChatService.setTyping(widget.chatId, _uid, false));
    }
  }

  Future<void> _startCall() async {
    final peer = widget.peer;
    if (peer == null) return;
    final err = await CallService.startCall(
      calleeId: peer.uid,
      calleeName: peer.username,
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

  // ---------- message list ----------

  Future<AppUser?> _cachedUser(String uid) =>
      _userCache.putIfAbsent(uid, () => ChatService.getUser(uid));

  String _dayLabel(DateTime day) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(day).inDays;
    if (diff <= 0) return S.today;
    if (diff == 1) return S.yesterday;
    return DateFormat('d MMM yyyy').format(day);
  }

  Widget _dateDivider(DateTime day) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(_dayLabel(day),
            style: const TextStyle(fontSize: 12)),
      ),
    );
  }

  List<Widget> _buildItems(List<ChatMessage> msgs,
      Map<String, bool> typing, PinnedMessage? pinned) {
    final items = <Widget>[];
    final typingOthers = typing.entries
        .where((e) => e.value && e.key != _uid)
        .toList();
    if (typingOthers.isNotEmpty) {
      items.add(const Padding(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TypingIndicator(),
        ),
      ));
    }
    DateTime? lastDay;
    for (final m in msgs.reversed) {
      final day = DateTime(m.at.year, m.at.month, m.at.day);
      if (lastDay == null || day != lastDay) {
        items.add(_dateDivider(day));
        lastDay = day;
      }
      final isMine = m.senderId == _uid;
      final others =
          _members.where((u) => u != m.senderId).toList();
      final isRead =
          others.any((u) => m.readBy.contains(u));
      final isPinnedMsg = pinned != null && m.id == pinned.msgId;
      Widget bubble;
      if (widget.isGroup && !isMine) {
        bubble = FutureBuilder<AppUser?>(
          future: _cachedUser(m.senderId),
          builder: (context, snap) => MessageBubble(
            message: m,
            chatId: widget.chatId,
            isMine: false,
            isRead: isRead,
            senderName: snap.data?.username,
            isPinned: isPinnedMsg,
            onReactionError: _snack,
            onPinError: _snack,
          ),
        );
      } else {
        bubble = MessageBubble(
          message: m,
          chatId: widget.chatId,
          isMine: isMine,
          isRead: isRead,
          isPinned: isPinnedMsg,
          onReactionError: _snack,
          onPinError: _snack,
        );
      }
      if (isPinnedMsg) {
        bubble = KeyedSubtree(key: _pinKey, child: bubble);
      }
      items.add(bubble);
    }
    return items;
  }

  // ---------- input bar ----------

  String _recElapsed() {
    final s = _recStart == null
        ? 0
        : DateTime.now().difference(_recStart!).inSeconds;
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  Widget _inputBar() {
    if (_recording) {
      return Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        color: Theme.of(context).colorScheme.surface,
        child: Row(
          children: [
            const Icon(Icons.mic, color: Colors.red),
            const SizedBox(width: 8),
            Text('${S.recording} ${_recElapsed()}'),
            const Spacer(),
            TextButton(
              onPressed: () => _stopRecording(send: false),
              child: Text(S.cancel),
            ),
            FilledButton(
              onPressed: () => _stopRecording(),
              child: Text(S.send),
            ),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            IconButton(
              icon: _sendingPhoto
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child:
                          CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.attach_file),
              onPressed: _sendingPhoto ? null : _pickPhoto,
            ),
            Expanded(
              child: TextField(
                controller: _text,
                onChanged: _onTextChanged,
                onSubmitted: (_) => _sendText(),
                textInputAction: TextInputAction.send,
                maxLines: 4,
                minLines: 1,
                decoration: InputDecoration(
                  hintText: S.typeMessage,
                  filled: true,
                  fillColor: Theme.of(context)
                      .colorScheme
                      .surfaceContainerHighest,
                ),
              ),
            ),
            const SizedBox(width: 4),
            GestureDetector(
              onLongPressStart: (_) => _startRecording(),
              onLongPressEnd: (_) => _stopRecording(),
              child: const CircleAvatar(
                backgroundColor: AppTheme.waGreen,
                child: Icon(Icons.mic, color: Colors.white),
              ),
            ),
            const SizedBox(width: 4),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _text,
              builder: (_, v, _) => IconButton(
                icon: const Icon(Icons.send,
                    color: AppTheme.waGreen),
                onPressed: v.text.trim().isEmpty ? null : _sendText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _stopSearching() {
    setState(() {
      _searching = false;
      _query = '';
      _searchText.clear();
    });
  }

  Widget _searchBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      color: Theme.of(context).colorScheme.surface,
      child: TextField(
        controller: _searchText,
        autofocus: true,
        onChanged: (String v) =>
            setState(() => _query = v.trim()),
        decoration: InputDecoration(
          hintText: S.searchMessages,
          prefixIcon: const Icon(Icons.search),
          suffixIcon: IconButton(
            icon: const Icon(Icons.close),
            tooltip: S.cancel,
            onPressed: _stopSearching,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: BorderSide.none,
          ),
          filled: true,
          fillColor: Theme.of(context)
              .colorScheme
              .surfaceContainerHighest,
          contentPadding:
              const EdgeInsets.symmetric(vertical: 10),
        ),
      ),
    );
  }

  // ---------- pinned message ----------

  Future<void> _unpinPinned() async {
    final err = await ChatService.unpinMessage(widget.chatId);
    if (err != null) _snack(err);
  }

  void _jumpToPinned() {
    final ctx = _pinKey.currentContext;
    if (ctx == null) {
      _snack(S.messageNotFound);
      return;
    }
    unawaited(Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
      alignment: 0.5,
    ));
  }

  Widget _pinnedBanner(PinnedMessage pinned) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: _jumpToPinned,
      child: Container(
        margin: const EdgeInsets.fromLTRB(10, 6, 10, 0),
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          border: const Border(
            left: BorderSide(color: AppTheme.waGreen, width: 4),
          ),
        ),
        child: Row(
          children: [
            const Icon(Icons.push_pin,
                size: 18, color: AppTheme.waGreen),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    pinned.senderName.isNotEmpty
                        ? '${S.pinned} • ${pinned.senderName}'
                        : S.pinned,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.waGreen,
                    ),
                  ),
                  Text(
                    pinned.text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, size: 18),
              tooltip: S.unpinMessage,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: _unpinPinned,
            ),
          ],
        ),
      ),
    );
  }

  // ---------- build ----------

  String get _title {
    if (widget.isGroup) return widget.thread?.name ?? S.groups;
    return widget.peer?.username ?? S.chats;
  }

  String? get _photoUrl {
    if (widget.isGroup) return widget.thread?.photoUrl;
    return widget.peer?.photoUrl;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppTheme.chatBgDark
          : AppTheme.chatBgLight,
      appBar: AppBar(
        leadingWidth: 72,
        leading: Row(
          children: [
            const BackButton(),
            UserAvatar(
              name: _title,
              photoUrl: _photoUrl,
              radius: 17,
            ),
          ],
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_title,
                maxLines: 1, overflow: TextOverflow.ellipsis),
            _subtitle(),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
                _searching ? Icons.close : Icons.search),
            tooltip: S.search,
            onPressed: () {
              if (_searching) {
                _stopSearching();
              } else {
                setState(() => _searching = true);
              }
            },
          ),
          if (!widget.isGroup)
            IconButton(
              icon: const Icon(Icons.call),
              onPressed: _startCall,
            ),
        ],
      ),
      body: Column(
        children: [
          if (_searching) _searchBar(),
          Expanded(
            child: StreamBuilder<PinnedMessage?>(
              stream: ChatService.pinnedStream(widget.chatId),
              builder: (context, pSnap) {
                final PinnedMessage? pinned = pSnap.data;
                return Column(
                  children: [
                    if (pinned != null && !_searching)
                      _pinnedBanner(pinned),
                    Expanded(
                      child: StreamBuilder<List<ChatMessage>>(
                        stream:
                            ChatService.messagesStream(widget.chatId),
                        builder: (context, snap) {
                if (snap.connectionState ==
                    ConnectionState.waiting) {
                  return Center(
                      child: CircularProgressIndicator());
                }
                List<ChatMessage> msgs = snap.data ?? [];
                final q = _query.toLowerCase();
                if (q.isNotEmpty) {
                  msgs = msgs
                      .where((ChatMessage m) =>
                          m.type == 'text' &&
                          m.text.toLowerCase().contains(q))
                      .toList();
                }
                if (msgs.isNotEmpty && _uid.isNotEmpty) {
                  unawaited(
                      ChatService.markRead(widget.chatId, _uid));
                }
                return StreamBuilder<Map<String, bool>>(
                  stream: ChatService.typingStream(widget.chatId),
                  builder: (context, tSnap) {
                    final items = _buildItems(
                        msgs, tSnap.data ?? {}, pinned);
                    if (items.isEmpty) {
                      return Center(
                        child: Text(q.isNotEmpty
                            ? S.noSearchResults
                            : S.noMessages),
                      );
                    }
                    return ListView.builder(
                      controller: _scroll,
                      reverse: true,
                      padding: const EdgeInsets.symmetric(
                          vertical: 8),
                      itemCount: items.length,
                      itemBuilder: (_, i) => items[i],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
            },
          ),
          ),
          _inputBar(),
        ],
      ),
    );
  }
}
