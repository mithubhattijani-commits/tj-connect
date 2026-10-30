/// TJ Connect — Firebase options with PLACEHOLDER values.
///
/// Fill these from the Firebase console (Project settings → General → Your
/// apps → Android app `com.tjconnect.app`) before the first production
/// build. While the placeholders are in place, [isConfigured] is false
/// and FirebaseService skips initialization — the app runs in degraded
/// mode (local UI works, chat/calls/push are unavailable) instead of
/// crashing.
///
/// No real keys are committed to this repo, ever. Production values are
/// injected at build time from CI secrets (see .github/workflows).
library;

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  /// True only when every field below has been replaced with a real
  /// value from the Firebase console.
  static bool get isConfigured =>
      !apiKey.startsWith('PLACEHOLDER') &&
      !appId.startsWith('PLACEHOLDER') &&
      !projectId.startsWith('PLACEHOLDER');

  // ---- PLACEHOLDERS: replace from Firebase console ----
  static const String apiKey = 'PLACEHOLDER_API_KEY';
  static const String appId = 'PLACEHOLDER_APP_ID';
  static const String messagingSenderId = 'PLACEHOLDER_SENDER_ID';
  static const String projectId = 'PLACEHOLDER_PROJECT_ID';
  static const String storageBucket = 'PLACEHOLDER_PROJECT_ID.appspot.com';

  static FirebaseOptions get currentPlatform => const FirebaseOptions(
        apiKey: apiKey,
        appId: appId,
        messagingSenderId: messagingSenderId,
        projectId: projectId,
        storageBucket: storageBucket,
      );
}
