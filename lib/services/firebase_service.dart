import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Bootstraps Firebase. Never throws — the app runs degraded if init fails.
class FirebaseService {
  static bool _isReady = false;
  static String? _initError;

  /// True when Firebase.initializeApp() succeeded.
  static bool get isReady => _isReady;

  /// Human-readable reason when init failed.
  static String? get initError => _initError;

  /// Initialises Firebase; catches everything so the app can run degraded.
  static Future<void> init() async {
    if (_isReady) return;
    try {
      await Firebase.initializeApp();
      _isReady = true;
      _initError = null;
    } catch (e) {
      _isReady = false;
      _initError =
          'فائربیس شروع نہیں ہو سکا / Firebase failed to start';
      debugPrint('FirebaseService.init failed: $e');
    }
  }
}
