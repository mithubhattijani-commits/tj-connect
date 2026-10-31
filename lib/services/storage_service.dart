import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

/// Uploads for chat media and profile photos.
/// All methods return the download URL or null on failure — never throw.
/// Image compression is the caller's job (image_picker `imageQuality`);
/// these methods upload as-is.
class StorageService {
  static final FirebaseStorage _storage = FirebaseStorage.instance;

  /// Uploads a chat photo to `chat_media/{chatId}/{msgId}.jpg`.
  static Future<String?> uploadChatPhoto(
      String chatId, String msgId, File f) async {
    return _upload(
      'chat_media/$chatId/$msgId.jpg',
      f,
      contentType: 'image/jpeg',
    );
  }

  /// Uploads a voice note to `chat_voice/{chatId}/{msgId}.m4a`.
  static Future<String?> uploadVoice(
      String chatId, String msgId, File f) async {
    return _upload(
      'chat_voice/$chatId/$msgId.m4a',
      f,
      contentType: 'audio/mp4',
    );
  }

  /// Uploads a profile photo to `profiles/{uid}.jpg`.
  static Future<String?> uploadProfilePhoto(String uid, File f) async {
    return _upload(
      'profiles/$uid.jpg',
      f,
      contentType: 'image/jpeg',
    );
  }

  static Future<String?> _upload(
    String path,
    File f, {
    required String contentType,
  }) async {
    try {
      if (!await f.exists()) {
        debugPrint('StorageService: file missing at ${f.path}');
        return null;
      }
      final ref = _storage.ref(path);
      await ref.putFile(
        f,
        SettableMetadata(contentType: contentType),
      );
      return await ref.getDownloadURL();
    } catch (e) {
      debugPrint('StorageService upload failed ($path): $e');
      return null;
    }
  }
}
