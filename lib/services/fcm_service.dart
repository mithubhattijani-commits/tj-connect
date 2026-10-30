// Push-notification setup: permission, FCM token registration on the user
// doc (users/{uid}/fcmTokens), token refresh, and foreground/background
// message hooks. Never throws.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'auth_service.dart';

/// Background message entry point. MUST stay top-level and keep the
/// vm:entry-point pragma so it survives tree-shaking.
@pragma('vm:entry-point')
Future<void> tjConnectFirebaseBackgroundHandler(RemoteMessage message) async {
  // Scaffold only: background isolates cannot touch UI or services.
  // See the Phase 2 note below for killed-state incoming calls.
  debugPrint('FCM background message: ${message.messageId}');
}

class FcmService {
  FcmService._();

  /// Called for every foreground message; the UI layer assigns this to show
  /// its own in-app banner (no local-notification plugin wired in Phase 1).
  static void Function(RemoteMessage)? onForegroundMessage;

  static Future<void> init() async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      FirebaseMessaging.onBackgroundMessage(
        tjConnectFirebaseBackgroundHandler,
      );
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        try {
          onForegroundMessage?.call(message);
        } catch (e) {
          debugPrint('FcmService.onForegroundMessage failed: $e');
        }
      });
      FirebaseMessaging.instance.onTokenRefresh.listen(_registerToken);
      final token = await getToken();
      if (token != null) await _registerToken(token);
    } catch (e) {
      debugPrint('FcmService.init failed: $e');
    }
  }

  static Future<String?> getToken() async {
    try {
      return await FirebaseMessaging.instance.getToken();
    } catch (e) {
      debugPrint('FcmService.getToken failed: $e');
      return null;
    }
  }

  static Future<void> _registerToken(String token) async {
    try {
      final uid = AuthService.currentUid;
      if (uid == null) {
        // Not signed in yet: the next init()/token-refresh after sign-in
        // registers the token. The UI agent should call FcmService.init()
        // again after a successful sign-in.
        return;
      }
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'fcmTokens': FieldValue.arrayUnion([token]),
      });
    } catch (e) {
      debugPrint('FcmService._registerToken failed: $e');
    }
  }
}

// KILLED-STATE INCOMING CALLS (Phase 2): an FCM data message alone cannot wake
// a fully-killed Flutter app into a ringing call UI. Phase 2 needs a
// server-side sender (e.g. a Cloud Function on calls/{callId} create) that
// pushes a high-priority message with the call payload; the Android side then
// shows a full-screen incoming-call notification (ConnectionService / Telecom
// API) that launches the app into the incoming-call screen. This file only
// scaffolds token registration plus foreground/background hooks.
