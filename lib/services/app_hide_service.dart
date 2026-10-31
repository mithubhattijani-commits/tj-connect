// App-hide: stores a sha256 password hash in SharedPreferences and asks the
// native side (MethodChannel 'tj_connect/app_hide') to disable/enable the
// launcher alias. Unhiding is also possible by dialing *#*#4321#*#* on the
// phone dialer (native SecretCodeReceiver). Never throws.
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import '../l10n/strings.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppHideService {
  AppHideService._();

  static const MethodChannel _channel = MethodChannel('tj_connect/app_hide');
  static const String _hashKey = 'app_hide_hash';

  /// Dialer code that unhides the app without the password (native receiver).
  static const String dialCode = '*#*#4321#*#*';

  /// True when the launcher alias is currently disabled.
  static Future<bool> isHidden() async {
    try {
      return await _channel.invokeMethod<bool>('isHidden') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Stores the sha256 of [password], then hides the launcher icon.
  /// Returns null on success, an error string otherwise.
  static Future<String?> hide(String password) async {
    try {
      if (password.length < 4) return S.errHidePasswordShort;
      final hash = sha256.convert(utf8.encode(password)).toString();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_hashKey, hash);
      await _channel.invokeMethod<void>('hide');
      return null;
    } on PlatformException catch (e) {
      return e.message ?? S.errHideFailed;
    } catch (e) {
      return S.errHideFailed;
    }
  }

  /// Verifies [password] against the stored hash, then restores the icon.
  /// Returns null on success, an error string otherwise.
  static Future<String?> unhide(String password) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_hashKey);
      if (stored == null || stored.isEmpty) return S.errNoHidePassword;
      final hash = sha256.convert(utf8.encode(password)).toString();
      if (hash != stored) return S.errWrongPassword;
      await _channel.invokeMethod<void>('unhide');
      return null;
    } on PlatformException catch (e) {
      return e.message ?? S.errUnhideFailed;
    } catch (_) {
      return S.errUnhideFailed;
    }
  }

  /// True when a hide password hash has been stored.
  static Future<bool> hasPassword() async {
    try {
      return await _channel.invokeMethod<bool>('hasPassword') ?? false;
    } catch (_) {
      // Fallback: the hash lives in SharedPreferences on the Dart side too.
      try {
        final prefs = await SharedPreferences.getInstance();
        final stored = prefs.getString(_hashKey);
        return stored != null && stored.isNotEmpty;
      } catch (_) {
        return false;
      }
    }
  }
}
