import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:tj_connect/models/chat_message.dart';
import 'package:tj_connect/theme.dart';
import 'package:tj_connect/widgets/fullscreen_image.dart';
import 'package:tj_connect/widgets/voice_message_tile.dart';

/// One chat bubble: text / photo / voice, with time + read ticks.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.isMine,
    required this.isRead,
    this.senderName,
  });

  final ChatMessage message;
  final bool isMine;
  final bool isRead;
  final String? senderName;

  String _time() => DateFormat.Hm().format(message.at);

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
              Text(message.text,
                  style: TextStyle(color: textColor, fontSize: 15)),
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
                  child: Text(
                    message.text,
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

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        margin: const EdgeInsets.symmetric(vertical: 3, horizontal: 10),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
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
        child: content,
      ),
    );
  }
}
