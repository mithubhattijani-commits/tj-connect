import 'package:firebase_core/firebase_core.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../firebase_options.dart';

/// Bootstraps Firebase. Never throws — the app runs degraded if init fails
/// or if firebase_options.dart still holds placeholders (Firebase console
/// values not yet filled in).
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
      if (!DefaultFirebaseOptions.isConfigured) {
        _isReady = false;
        _initError =
            'Firebase config missing (fill lib/firebase_options.dart) — running degraded';
        debugPrint('FirebaseService.init skipped: ${DefaultFirebaseOptions.isConfigured}');
        return;
      }
      // ROOT-CAUSE FIX (Jaani, 2 Nov 2026): main() awaits this, so
      // bound it — a stalled init must never block startup (ANR guard).
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      ).timeout(const Duration(seconds: 12));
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
