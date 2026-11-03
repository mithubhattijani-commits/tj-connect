import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:tj_connect/l10n/strings.dart';
import 'package:tj_connect/models/chat_message.dart';
import 'package:tj_connect/services/auth_service.dart';
import 'package:tj_connect/services/chat_service.dart';
import 'package:tj_connect/theme.dart';
import 'package:tj_connect/widgets/fullscreen_image.dart';
import 'package:tj_connect/widgets/linkified_text.dart';
import 'package:tj_connect/widgets/voice_message_tile.dart';

/// One chat bubble: text / photo / voice, with time + read ticks.
/// Text messages are linkified (tappable URLs, emails, phone numbers).
/// Long-press a bubble for the actions sheet: emoji reactions (rendered
/// as chips under the bubble), pin/unpin, and copy text.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.chatId,
    required this.isMine,
    required this.isRead,
    this.senderName,
    this.isPinned = false,
    this.onReactionError,
    this.onPinError,
  });

  final ChatMessage message;
  final String chatId;
  final bool isMine;
  final bool isRead;
  final String? senderName;

  /// Whether this bubble is the chat's currently pinned message.
  final bool isPinned;

  /// Called with a bilingual error string when toggling a reaction fails.
  final ValueChanged<String>? onReactionError;

  /// Called with a bilingual error string when pin/unpin fails.
  final ValueChanged<String>? onPinError;

  static const List<String> reactionEmojis = [
    '❤️',
    '👍',
    '😂',
    '😮',
    '😢',
    '😡',
    '🎉',
  ];

  String _time() => DateFormat.Hm().format(message.at);

  Future<void> _react(String emoji) async {
    final err = await ChatService.toggleReaction(
        chatId, message.id, emoji);
    if (err != null) onReactionError?.call(err);
  }

  Future<void> _showReactionSheet(BuildContext context) async {
    // Result is an emoji, or one of the action markers: 'pin', 'unpin',
    // 'copy'. Emoji strings can never equal these markers.
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (BuildContext sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(
                    left: 4, bottom: 8),
                child: Text(
                  S.reactToMessage,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final String emoji in reactionEmojis)
                    InkWell(
                      onTap: () =>
                          Navigator.of(sheetCtx).pop(emoji),
                      child: Padding(
                        padding:
                            const EdgeInsets.all(10),
                        child: Text(
                          emoji,
                          style: const TextStyle(
                              fontSize: 30),
                        ),
                      ),
                    ),
                ],
              ),
              const Divider(height: 24),
              ListTile(
                dense: true,
                leading: Icon(
                    isPinned ? Icons.push_pin_outlined : Icons.push_pin),
                title: Text(isPinned
                    ? S.unpinMessage
                    : S.pinMessage),
                onTap: () => Navigator.of(sheetCtx)
                    .pop(isPinned ? 'unpin' : 'pin'),
              ),
              if (message.type == 'text' && message.text.isNotEmpty)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.content_copy),
                  title: Text(S.copyText),
                  onTap: () =>
                      Navigator.of(sheetCtx).pop('copy'),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !context.mounted) return;
    if (picked == 'pin') {
      final err = await ChatService.pinMessage(chatId, message,
          senderName: senderName);
      if (err != null) onPinError?.call(err);
      return;
    }
    if (picked == 'unpin') {
      final err = await ChatService.unpinMessage(chatId);
      if (err != null) onPinError?.call(err);
      return;
    }
    if (picked == 'copy') {
      await Clipboard.setData(ClipboardData(text: message.text));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(S.copiedNote)),
        );
      }
      return;
    }
    await _react(picked);
  }

  Widget _reactionsRow() {
    final entries = message.reactions.entries
        .where((MapEntry<String, List<String>> e) =>
            e.value.isNotEmpty)
        .toList();
    if (entries.isEmpty) return const SizedBox.shrink();
    final uid = AuthService.currentUid ?? '';
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: entries
            .map((MapEntry<String, List<String>> e) {
          final mine = e.value.contains(uid);
          return GestureDetector(
            onTap: () => _react(e.key),
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: mine
                    ? AppTheme.waGreen.withValues(alpha: 0.25)
                    : Colors.black12,
                borderRadius: BorderRadius.circular(12),
                border: mine
                    ? Border.all(
                        color: AppTheme.waGreen, width: 1)
                    : null,
              ),
              child: Text(
                '${e.key} ${e.value.length}',
                style: const TextStyle(fontSize: 13),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _ticks() {
    if (!isMine) return const SizedBox.shrink();
    final color = isRead ? AppTheme.tickBlue : Colors.grey;
    final icon = isRead ? Icons.done_all : Icons.done;
    return Icon(icon, size: 16, color: color);
  }

  Widget _metaRow(BuildContext context) {
    final style = TextStyle(
      fontSize: 11,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(_time(), style: style),
        if (isMine) ...[
          const SizedBox(width: 4),
          _ticks(),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final bg = AppTheme.bubbleColor(isMine, brightness);
    final textColor =
        brightness == Brightness.dark ? Colors.white : Colors.black87;

    Widget content;
    switch (message.type) {
      case 'photo':
        final url = message.mediaUrl ?? '';
        content = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: url.isEmpty
                  ? null
                  : () => FullscreenImage.open(
                        context,
                        url,
                        heroTag: 'photo_${message.id}',
                      ),
              child: Hero(
                tag: 'photo_${message.id}',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: url.isEmpty
                      ? const SizedBox(
                          width: 180,
                          height: 120,
                          child: Icon(Icons.broken_image),
                        )
                      : CachedNetworkImage(
                          imageUrl: url,
                          width: 220,
                          fit: BoxFit.cover,
                          placeholder: (_, _) => const SizedBox(
                            width: 220,
                            height: 140,
                            child: Center(
                              child: CircularProgressIndicator(),
                            ),
                          ),
                          errorWidget: (_, _, _) => const SizedBox(
                            width: 180,
                            height: 120,
                            child: Icon(Icons.broken_image),
                          ),
                        ),
                ),
              ),
            ),
            if (message.text.isNotEmpty) ...[
              const SizedBox(height: 6),
              LinkifiedText(
                text: message.text,
                style: TextStyle(color: textColor, fontSize: 15),
              ),
            ],
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: _metaRow(context),
            ),
          ],
        );
      case 'voice':
        content = Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 200,
              child: (message.mediaUrl ?? '').isEmpty
                  ? Text('—',
                      style: TextStyle(color: textColor, fontSize: 15))
                  : VoiceMessageTile(
                      audioUrl: message.mediaUrl!,
                      durationMs: message.durationMs ?? 0,
                      isMine: isMine,
                    ),
            ),
            const SizedBox(height: 2),
            _metaRow(context),
          ],
        );
      default:
        content = Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (senderName != null && !isMine) ...[
              Text(
                senderName!,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.waGreen,
                ),
              ),
              const SizedBox(height: 2),
            ],
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(
                  child: LinkifiedText(
                    text: message.text,
                    style: TextStyle(color: textColor, fontSize: 15.5),
                  ),
                ),
                const SizedBox(width: 8),
                _metaRow(context),
              ],
            ),
          ],
        );
    }

    return GestureDetector(
      onLongPress: () => _showReactionSheet(context),
      child: Align(
        alignment:
            isMine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          margin:
              const EdgeInsets.symmetric(vertical: 3, horizontal: 10),
          padding: const EdgeInsets.symmetric(
              vertical: 8, horizontal: 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(12),
              topRight: const Radius.circular(12),
              bottomLeft: Radius.circular(isMine ? 12 : 2),
              bottomRight: Radius.circular(isMine ? 2 : 12),
            ),
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 1,
                offset: Offset(0, 1),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              content,
              _reactionsRow(),
            ],
          ),
        ),
      ),
    );
  }
}

