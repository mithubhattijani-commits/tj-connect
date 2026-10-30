import 'package:cloud_firestore/cloud_firestore.dart';
import '../l10n/strings.dart';

/// A single message backed by `chats/{chatId}/messages/{msgId}`.
class ChatMessage {
  final String id;
  final String senderId;
  final String type; // 'text' | 'photo' | 'voice'
  final String text;
  final String? mediaUrl;
  final int? durationMs;
  final DateTime at;
  final List<String> readBy;

  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.type,
    required this.text,
    this.mediaUrl,
    this.durationMs,
    required this.at,
    required this.readBy,
  });

  static DateTime _toDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  factory ChatMessage.fromMap(String id, Map<String, dynamic> m) {
    return ChatMessage(
      id: id,
      senderId: (m['senderId'] as String?) ?? '',
      type: (m['type'] as String?) ?? 'text',
      text: (m['text'] as String?) ?? '',
      mediaUrl: _nonEmpty(m['mediaUrl'] as String?),
      durationMs: (m['durationMs'] as num?)?.toInt(),
      at: _toDateTime(m['at']),
      readBy: (m['readBy'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }

  static String? _nonEmpty(String? s) =>
      (s == null || s.isEmpty) ? null : s;

  bool isReadBy(String uid) => readBy.contains(uid);

  String get previewText {
    switch (type) {
      case 'photo':
        return '📷 ${S.photoLabel}';
      case 'voice':
        return '🎤 ${S.voiceLabel}';
      default:
        return text;
    }
  }
}
