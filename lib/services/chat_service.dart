import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../models/chat_message.dart';
import '../models/chat_thread.dart';
import '../models/pinned_message.dart';
import '../l10n/strings.dart';
import 'firebase_service.dart';
import 'storage_service.dart';

/// Chat threads, messages, presence, typing and user search.
/// Public methods never throw: sends return a bilingual error string or
/// null on success; everything else is best-effort.
class ChatService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// In-memory peer cache so threadsStream does not re-read users constantly.
  static final Map<String, AppUser> _userCache = {};

  static String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  static bool get _ready => FirebaseService.isReady;

  static void _log(String what, Object e) =>
      debugPrint('ChatService.$what failed: $e');

  // ---------------------------------------------------------------- threads

  /// Threads for [uid], newest first. Direct-chat threads get their peer's
  /// name/photo filled via [ChatThread.withPeer] (cached per peer uid).
  static Stream<List<ChatThread>> threadsStream(String uid) {
    try {
      return _db
          .collection('chats')
          .where('members', arrayContains: uid)
          .orderBy('lastMessageAt', descending: true)
          .snapshots()
          .asyncMap((snap) async {
        final out = <ChatThread>[];
        for (final doc in snap.docs) {
          var thread = ChatThread.fromMap(doc.id, doc.data(), uid);
          if (thread.type == 'direct') {
            final peerUid = thread.members
                .firstWhere((u) => u != uid, orElse: () => uid);
            final peer = await getUser(peerUid);
            if (peer != null) thread = thread.withPeer(peer);
          }
          out.add(thread);
        }
        return out;
      });
    } catch (e) {
      _log('threadsStream', e);
      return Stream<List<ChatThread>>.value(const []);
    }
  }

  /// Messages of a chat, oldest first.
  static Stream<List<ChatMessage>> messagesStream(String chatId) {
    try {
      return _db
          .collection('chats')
          .doc(chatId)
          .collection('messages')
          .orderBy('at', descending: false)
          .snapshots()
          .map((snap) => snap.docs
              .map((d) => ChatMessage.fromMap(d.id, d.data()))
              .toList());
    } catch (e) {
      _log('messagesStream', e);
      return Stream<List<ChatMessage>>.value(const []);
    }
  }

  /// Deterministic direct-chat id; creates the chat doc if missing.
  /// Returns '' on failure.
  static Future<String> getDirectChatId(String otherUid) async {
    final uid = _uid;
    if (!_ready || uid == null) return '';
    if (uid == otherUid) return '';
    try {
      final a = uid.compareTo(otherUid) < 0 ? uid : otherUid;
      final b = uid.compareTo(otherUid) < 0 ? otherUid : uid;
      final chatId = 'direct_${a}_$b';
      final ref = _db.collection('chats').doc(chatId);
      final snap = await ref.get();
      if (!snap.exists) {
        await ref.set({
          'type': 'direct',
          'members': [a, b],
          'name': '',
          'photoUrl': '',
          'createdBy': uid,
          'createdAt': FieldValue.serverTimestamp(),
          'lastMessageAt': FieldValue.serverTimestamp(),
          'lastText': '',
          'lastSenderId': '',
          'lastType': 'text',
          'typing': {a: false, b: false},
          'unread': {a: 0, b: 0},
        });
      }
      return chatId;
    } catch (e) {
      _log('getDirectChatId', e);
      return '';
    }
  }

  /// Creates a group chat. Returns the chatId, or null on failure.
  static Future<String?> createGroup({
    required String name,
    required List<String> memberUids,
  }) async {
    final uid = _uid;
    if (!_ready || uid == null) return null;
    final label = name.trim();
    if (label.isEmpty) return null;
    try {
      final members = <String>{uid, ...memberUids}.toList();
      final ref = await _db.collection('chats').add({
        'type': 'group',
        'members': members,
        'name': label,
        'photoUrl': '',
        'createdBy': uid,
        'createdAt': FieldValue.serverTimestamp(),
        'lastMessageAt': FieldValue.serverTimestamp(),
        'lastText': '',
        'lastSenderId': '',
        'lastType': 'text',
        'typing': {for (final m in members) m: false},
        'unread': {for (final m in members) m: 0},
      });
      return ref.id;
    } catch (e) {
      _log('createGroup', e);
      return null;
    }
  }

  // ------------------------------------------------------------------ sends

  static Future<String?> sendText(String chatId, String text) async {
    final uid = _uid;
    if (!_ready || uid == null) {
      return 'فائربیس تیار نہیں / Firebase is not ready';
    }
    final body = text.trim();
    if (body.isEmpty) return 'پیغام خالی ہے / Message is empty';
    try {
      final chatRef = _db.collection('chats').doc(chatId);
      final msgRef = chatRef.collection('messages').doc();
      final batch = _db.batch();
      batch.set(msgRef, {
        'senderId': uid,
        'type': 'text',
        'text': body,
        'mediaUrl': null,
        'at': FieldValue.serverTimestamp(),
        'readBy': [uid],
      });
      batch.update(chatRef, {
        'lastMessageAt': FieldValue.serverTimestamp(),
        'lastText': _preview(body),
        'lastSenderId': uid,
        'lastType': 'text',
      });
      await batch.commit();
      await _bumpUnread(chatRef, chatId, uid);
      return null;
    } catch (e) {
      _log('sendText', e);
      return 'پیغام نہیں بھیجا جا سکا / Could not send message';
    }
  }

  static Future<String?> sendPhoto(String chatId, File image) async {
    final uid = _uid;
    if (!_ready || uid == null) {
      return 'فائربیس تیار نہیں / Firebase is not ready';
    }
    try {
      final chatRef = _db.collection('chats').doc(chatId);
      final msgRef = chatRef.collection('messages').doc();
      final url = await StorageService.uploadChatPhoto(
          chatId, msgRef.id, image);
      if (url == null) {
        return 'تصویر اپ لوڈ نہیں ہوئی / Photo upload failed';
      }
      final batch = _db.batch();
      batch.set(msgRef, {
        'senderId': uid,
        'type': 'photo',
        'text': '',
        'mediaUrl': url,
        'at': FieldValue.serverTimestamp(),
        'readBy': [uid],
      });
      batch.update(chatRef, {
        'lastMessageAt': FieldValue.serverTimestamp(),
        'lastText': '📷 ${S.photoLabel}',
        'lastSenderId': uid,
        'lastType': 'photo',
      });
      await batch.commit();
      await _bumpUnread(chatRef, chatId, uid);
      return null;
    } catch (e) {
      _log('sendPhoto', e);
      return 'تصویر نہیں بھیجی جا سکی / Could not send photo';
    }
  }

  static Future<String?> sendVoice(
      String chatId, File audio, int durationMs) async {
    final uid = _uid;
    if (!_ready || uid == null) {
      return 'فائربیس تیار نہیں / Firebase is not ready';
    }
    try {
      final chatRef = _db.collection('chats').doc(chatId);
      final msgRef = chatRef.collection('messages').doc();
      final url =
          await StorageService.uploadVoice(chatId, msgRef.id, audio);
      if (url == null) {
        return 'وائس اپ لوڈ نہیں ہوئی / Voice upload failed';
      }
      final batch = _db.batch();
      batch.set(msgRef, {
        'senderId': uid,
        'type': 'voice',
        'text': '',
        'mediaUrl': url,
        'durationMs': durationMs,
        'at': FieldValue.serverTimestamp(),
        'readBy': [uid],
      });
      batch.update(chatRef, {
        'lastMessageAt': FieldValue.serverTimestamp(),
        'lastText': '🎤 ${S.voiceLabel}',
        'lastSenderId': uid,
        'lastType': 'voice',
      });
      await batch.commit();
      await _bumpUnread(chatRef, chatId, uid);
      return null;
    } catch (e) {
      _log('sendVoice', e);
      return 'وائس نہیں بھیجی جا سکی / Could not send voice message';
    }
  }

  /// Increments `unread` for every member except [senderUid], resets
  /// the sender's own counter to 0.
  static Future<void> _bumpUnread(
      DocumentReference chatRef, String chatId, String senderUid) async {
    try {
      final snap = await chatRef.get();
      final members =
          ((snap.data() as Map<String, dynamic>?)?['members']
                      as List<dynamic>? ??
                  const [])
              .map((e) => e.toString())
              .toList();
      if (members.isEmpty) return;
      final updates = <String, Object>{
        'unread.$senderUid': 0,
        for (final m in members)
          if (m != senderUid) 'unread.$m': FieldValue.increment(1),
      };
      await chatRef.update(updates);
    } catch (e) {
      _log('_bumpUnread', e);
    }
  }

  static String _preview(String text) =>
      text.length > 120 ? '${text.substring(0, 120)}…' : text;

  // ------------------------------------------------------------- reactions

  /// Toggles the current user's [emoji] reaction on a message.
  /// Returns a bilingual error string or null on success.
  static Future<String?> toggleReaction(
      String chatId, String msgId, String emoji) async {
    final uid = _uid;
    if (!_ready || uid == null) {
      return 'فائربیس تیار نہیں / Firebase is not ready';
    }
    try {
      final ref = _db
          .collection('chats')
          .doc(chatId)
          .collection('messages')
          .doc(msgId);
      final snap = await ref.get();
      final data = snap.data() ?? <String, dynamic>{};
      final rx = data['reactions'];
      final users = <String>[];
      if (rx is Map) {
        final list = rx[emoji];
        if (list is List) {
          for (final dynamic e in list) {
            users.add(e.toString());
          }
        }
      }
      if (users.contains(uid)) {
        await ref.update({
          'reactions.$emoji': FieldValue.arrayRemove([uid]),
        });
      } else {
        await ref.update({
          'reactions.$emoji': FieldValue.arrayUnion([uid]),
        });
      }
      return null;
    } catch (e) {
      _log('toggleReaction', e);
      return 'رد عمل شامل نہیں ہو سکا / Could not add reaction';
    }
  }

  // --------------------------------------------------------------- pinning

  /// Emits the chat's currently pinned message, or null when none is pinned.
  /// Reads `chats/{chatId}.pinned`; members already have update rights on
  /// the chat doc, so this needs no Firestore rule changes.
  static Stream<PinnedMessage?> pinnedStream(String chatId) {
    try {
      return _db
          .collection('chats')
          .doc(chatId)
          .snapshots()
          .map((snap) {
        final raw = snap.data()?['pinned'];
        if (raw is Map) {
          final p =
              PinnedMessage.fromMap(Map<String, dynamic>.from(raw));
          return p.isValid ? p : null;
        }
        return null;
      });
    } catch (e) {
      _log('pinnedStream', e);
      return Stream<PinnedMessage?>.value(null);
    }
  }

  /// Pins [msg] in the chat (replaces any existing pin).
  /// Returns a bilingual error string or null on success.
  static Future<String?> pinMessage(
      String chatId, ChatMessage msg,
      {String? senderName}) async {
    final uid = _uid;
    if (!_ready || uid == null) {
      return 'فائربیس تیار نہیں / Firebase is not ready';
    }
    try {
      await _db.collection('chats').doc(chatId).update({
        'pinned': {
          'msgId': msg.id,
          'text': msg.previewText,
          'senderId': msg.senderId,
          'senderName': senderName ?? '',
          'pinnedBy': uid,
          'pinnedAt': FieldValue.serverTimestamp(),
        },
      });
      return null;
    } catch (e) {
      _log('pinMessage', e);
      return 'پیغام پن نہیں ہو سکا / Could not pin the message';
    }
  }

  /// Removes the chat's pinned message, if any.
  /// Returns a bilingual error string or null on success.
  static Future<String?> unpinMessage(String chatId) async {
    final uid = _uid;
    if (!_ready || uid == null) {
      return 'فائربیس تیار نہیں / Firebase is not ready';
    }
    try {
      await _db.collection('chats').doc(chatId).update({
        'pinned': FieldValue.delete(),
      });
      return null;
    } catch (e) {
      _log('unpinMessage', e);
      return 'پن نہیں ہٹایا جا سکا / Could not unpin the message';
    }
  }

  // ------------------------------------------------------------------- read

  /// Adds [uid] to `readBy` on their unread messages (max 50, batched)
  /// and zeroes `chats/{chatId}.unread.{uid}`.
  static Future<void> markRead(String chatId, String uid) async {
    if (!_ready) return;
    try {
      final chatRef = _db.collection('chats').doc(chatId);
      final snap = await chatRef
          .collection('messages')
          .orderBy('at', descending: true)
          .limit(50)
          .get();
      final batch = _db.batch();
      var dirty = false;
      for (final doc in snap.docs) {
        final m = doc.data();
        final sender = (m['senderId'] as String?) ?? '';
        final readBy =
            (m['readBy'] as List<dynamic>? ?? const []).map((e) =>
                e.toString());
        if (sender != uid && !readBy.contains(uid)) {
          batch.update(
              doc.reference, {'readBy': FieldValue.arrayUnion([uid])});
          dirty = true;
        }
      }
      if (dirty) await batch.commit();
      await chatRef.update({'unread.$uid': 0});
    } catch (e) {
      _log('markRead', e);
    }
  }

  // ------------------------------------------------------- typing/presence

  /// Writes the typing flag. The caller handles the 3-second auto-clear.
  static Future<void> setTyping(
      String chatId, String uid, bool typing) async {
    if (!_ready) return;
    try {
      await _db.collection('chats').doc(chatId).update({
        'typing.$uid': typing,
      });
    } catch (e) {
      _log('setTyping', e);
    }
  }

  /// Emits the chat's `typing` map (uid → is typing).
  static Stream<Map<String, bool>> typingStream(String chatId) {
    try {
      return _db
          .collection('chats')
          .doc(chatId)
          .snapshots()
          .map((snap) {
        final t = snap.data()?['typing'];
        if (t is Map) {
          return t.map((k, v) =>
              MapEntry(k.toString(), v == true));
        }
        return <String, bool>{};
      });
    } catch (e) {
      _log('typingStream', e);
      return Stream<Map<String, bool>>.value(const {});
    }
  }

  /// Live user doc for presence / last-seen.
  static Stream<AppUser?> userStream(String uid) {
    try {
      return _db
          .collection('users')
          .doc(uid)
          .snapshots()
          .map((snap) => snap.exists && snap.data() != null
              ? AppUser.fromMap(snap.id, snap.data()!)
              : null);
    } catch (e) {
      _log('userStream', e);
      return Stream<AppUser?>.value(null);
    }
  }

  /// Sets `online` + `lastSeen` (server timestamp) on the current user's doc.
  static Future<void> setOnline(bool online) async {
    final uid = _uid;
    if (!_ready || uid == null) return;
    try {
      await _db.collection('users').doc(uid).update({
        'online': online,
        'lastSeen': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      _log('setOnline', e);
    }
  }

  // ------------------------------------------------------------------ users

  /// Cached user fetch; null when missing/failed.
  static Future<AppUser?> getUser(String uid) async {
    final hit = _userCache[uid];
    if (hit != null) return hit;
    if (!_ready) return null;
    try {
      final snap = await _db.collection('users').doc(uid).get();
      if (!snap.exists || snap.data() == null) return null;
      final user = AppUser.fromMap(snap.id, snap.data()!);
      _userCache[uid] = user;
      return user;
    } catch (e) {
      _log('getUser', e);
      return null;
    }
  }

  /// Clears the peer cache (e.g. after the current user edits their profile).
  static void clearUserCache() => _userCache.clear();

  /// Prefix search on `usernameLower`, max 20 results.
  static Future<List<AppUser>> searchUsers(String query) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty || !_ready) return const [];
    try {
      final snap = await _db
          .collection('users')
          .where('usernameLower', isGreaterThanOrEqualTo: q)
          .where('usernameLower', isLessThan: '$q\uf8ff')
          .limit(20)
          .get();
      return snap.docs
          .map((d) => AppUser.fromMap(d.id, d.data()))
          .toList();
    } catch (e) {
      _log('searchUsers', e);
      return const [];
    }
  }
}
