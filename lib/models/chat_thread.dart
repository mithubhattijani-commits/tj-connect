import 'package:cloud_firestore/cloud_firestore.dart';

import 'app_user.dart';

/// A chat list row backed by `chats/{chatId}`.
///
/// For direct chats, [name]/[photoUrl] are placeholders until [withPeer]
/// fills them from the peer's user doc (ChatService does this).
class ChatThread {
  final String id;
  final String type; // 'direct' | 'group'
  final String name;
  final String? photoUrl;
  final List<String> members;
  final String lastText;
  final String lastSenderId;
  final String lastType;
  final DateTime lastMessageAt;
  final int unreadCount;

  const ChatThread({
    required this.id,
    required this.type,
    required this.name,
    this.photoUrl,
    required this.members,
    required this.lastText,
    required this.lastSenderId,
    required this.lastType,
    required this.lastMessageAt,
    required this.unreadCount,
  });

  static DateTime _toDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  factory ChatThread.fromMap(
      String id, Map<String, dynamic> m, String selfUid) {
    final type = (m['type'] as String?) ?? 'direct';
    final unreadMap = m['unread'];
    int unread = 0;
    if (unreadMap is Map) {
      final v = unreadMap[selfUid];
      if (v is int) unread = v;
      if (v is num) unread = v.toInt();
    }
    return ChatThread(
      id: id,
      type: type,
      // Direct chats: filled later via withPeer(); groups: stored name.
      name: (m['name'] as String?) ?? '',
      photoUrl: _nonEmpty(m['photoUrl'] as String?),
      members: (m['members'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      lastText: (m['lastText'] as String?) ?? '',
      lastSenderId: (m['lastSenderId'] as String?) ?? '',
      lastType: (m['lastType'] as String?) ?? 'text',
      lastMessageAt:
          _toDateTime(m['lastMessageAt'] ?? m['createdAt']),
      unreadCount: unread,
    );
  }

  static String? _nonEmpty(String? s) =>
      (s == null || s.isEmpty) ? null : s;

  /// Returns a copy with the peer's display name/photo (direct chats).
  ChatThread withPeer(AppUser peer) => ChatThread(
        id: id,
        type: type,
        name: peer.username,
        photoUrl: peer.photoUrl,
        members: members,
        lastText: lastText,
        lastSenderId: lastSenderId,
        lastType: lastType,
        lastMessageAt: lastMessageAt,
        unreadCount: unreadCount,
      );
}
