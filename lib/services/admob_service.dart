/// TJ Connect — AdMob wrapper (minimal, Phase 1).
///
/// Google TEST ad units only: no real ad units are registered yet (the
/// AdMob account review is pending; TJ Connect is not registered there).
/// The manifest carries Google's test application ID
/// (ca-app-pub-3940256099942544~3347511713).
///
/// init() never throws and never blocks startup beyond 10 seconds.

import 'dart:async';

import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdMobService {
  static bool _initialized = false;
  static bool _initStarted = false;

  /// Google test banner unit. Replace with a real unit only after the
  /// app is registered in the (approved) AdMob account.
  static String get bannerAdUnitId =>
      'ca-app-pub-3940256099942544/6300978111';

  static bool get isInitialized => _initialized;

  /// Initialize the Mobile Ads SDK. Safe to call once at app startup;
  /// subsequent calls are no-ops. Never throws.
  static Future<void> init() async {
    if (_initialized || _initStarted) return;
    _initStarted = true;
    try {
      await MobileAds.instance
          .initialize()
          .timeout(const Duration(seconds: 10), onTimeout: () {
        // Timeout is not fatal — ads just stay unavailable.
      });
      _initialized = true;
    } catch (_) {
      // Silent: ads are optional, the app must work without them.
    }
  }
}
