import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App language state: Urdu (default) or English.
///
/// The whole MaterialApp listens to [current] and rebuilds on change,
/// so every `S.*` string resolves in the newly selected language.
/// The choice is persisted in SharedPreferences.
class LanguageService {
  static const String prefsKey = 'tjconnect_language';
  static const String urdu = 'ur';
  static const String english = 'en';

  static final ValueNotifier<String> current =
      ValueNotifier<String>(urdu);

  static bool get isUrdu => current.value == urdu;

  static bool get isEnglish => current.value == english;

  /// Loads the saved language before the app starts. Never throws.
  static Future<void> load() async {
    try {
      final SharedPreferences prefs =
          await SharedPreferences.getInstance();
      final String? code = prefs.getString(prefsKey);
      if (code == english || code == urdu) {
        current.value = code!;
      }
    } catch (_) {
      // Keep the Urdu default.
    }
  }

  /// Persists the choice and notifies listeners. Never throws.
  static Future<void> setLanguage(String code) async {
    if (code != urdu && code != english) return;
    try {
      final SharedPreferences prefs =
          await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, code);
    } catch (_) {
      // Persistence is best-effort; the in-memory switch still applies.
    }
    current.value = code;
  }
}
