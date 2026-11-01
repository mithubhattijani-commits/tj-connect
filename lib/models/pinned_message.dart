/// The pinned message of a chat, backed by `chats/{chatId}.pinned`.
///
/// One pinned message per chat (WhatsApp-style). Any chat member can
/// pin or unpin; the Firestore rules already allow members to update
/// the chat doc, so no rule changes are needed.
class PinnedMessage {
  final String msgId;
  final String text;
  final String senderId;
  final String senderName;
  final String pinnedBy;

  const PinnedMessage({
    required this.msgId,
    required this.text,
    required this.senderId,
    required this.senderName,
    required this.pinnedBy,
  });

  factory PinnedMessage.fromMap(Map<String, dynamic> m) {
    return PinnedMessage(
      msgId: (m['msgId'] as String?) ?? '',
      text: (m['text'] as String?) ?? '',
      senderId: (m['senderId'] as String?) ?? '',
      senderName: (m['senderName'] as String?) ?? '',
      pinnedBy: (m['pinnedBy'] as String?) ?? '',
    );
  }

  bool get isValid => msgId.isNotEmpty;
}
