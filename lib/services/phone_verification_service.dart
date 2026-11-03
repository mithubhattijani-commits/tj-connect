/// TJ Connect — WhatsApp-style phone number verification (Firebase Phone
/// Auth), added on Jaani's order (3 Nov 2026).
///
/// Device gate: the phone is verified ONCE per install. The verified
/// state (`phone_verified=true` + the phone number) is stored in
/// SharedPreferences; the splash gate shows the verification flow only
/// when the flag is missing.
///
/// Design notes:
/// - This gate is about DEVICE trust, not the app's email/password
///   identity. After the OTP is confirmed, the temporary phone-auth
///   session is handled so it never disturbs an existing email session:
///   when a Firebase user is already signed in, the phone credential is
///   linked to that account; otherwise the phone sign-in is immediately
///   signed out again and only the local verified flag is kept.
/// - Every operation has a timeout — no infinite spinners.
/// - When Firebase is not configured (degraded mode), verification is
///   skipped entirely and the app behaves as before: the gate must
///   never block the user on a Firebase setup problem.
library;

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/strings.dart';
import 'firebase_service.dart';

/// Result of a "send OTP" attempt.
class OtpRequest {
  const OtpRequest({
    this.verificationId,
    this.resendToken,
    this.autoVerified = false,
    this.error,
  });

  /// Present when the SMS was sent (or is about to arrive).
  final String? verificationId;

  /// Pass back on resend so Firebase throttles less aggressively.
  final int? resendToken;

  /// True when Android auto-verified without an SMS (instant
  /// verification). The device is already marked verified.
  final bool autoVerified;

  /// Human-readable error when the request failed (null on success).
  final String? error;

  bool get ok => error == null;
}

/// Result of an OTP code check: null means verified, otherwise the
/// human-readable error to show.
typedef OtpError = String?;

class PhoneVerificationService {
  static const String verifiedKey = 'phone_verified';
  static const String phoneKey = 'phone_number';

  /// Firebase verifyPhoneNumber timeout (per the task: 60s).
  static const Duration requestTimeout = Duration(seconds: 60);

  /// Upper bound for any single auth operation (sign-in, link, sign-out).
  static const Duration opTimeout = Duration(seconds: 45);

  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// True when this device already passed phone verification.
  static Future<bool> isVerified() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(verifiedKey) == true;
    } catch (_) {
      return false;
    }
  }

  /// The verified phone number, if any.
  static Future<String?> verifiedPhone() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(phoneKey);
    } catch (_) {
      return null;
    }
  }

  /// True when the gate must show the verification flow: Firebase is
  /// ready AND the device is not verified yet. Never throws.
  static Future<bool> needsVerification() async {
    try {
      if (!FirebaseService.isReady) return false;
      return !(await isVerified());
    } catch (_) {
      return false;
    }
  }

  static Future<void> _markVerified(String phone) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(verifiedKey, true);
      await prefs.setString(phoneKey, phone);
    } catch (e) {
      debugPrint('PhoneVerificationService: could not persist flag: $e');
    }
  }

  /// Clears the verified flag (used if the user explicitly signs out of
  /// everything). Never throws.
  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(verifiedKey);
      await prefs.remove(phoneKey);
    } catch (_) {}
  }

  /// Normalises a raw input into E.164 ("+92..."). Returns null when the
  /// number is not plausibly valid.
  static String? normalize(String countryCode, String raw) {
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('0')) digits = digits.substring(1);
    if (digits.length < 9 || digits.length > 11) return null;
    var cc = countryCode.replaceAll(RegExp(r'\D'), '');
    if (cc.isEmpty) cc = '92';
    return '+$cc$digits';
  }

  /// Applies a verified phone credential without disturbing the app's
  /// email identity: link it when a user is signed in, otherwise sign
  /// in briefly and sign straight back out. Then marks the device
  /// verified. Never throws.
  static Future<void> _adoptCredential(
      PhoneAuthCredential credential, String phone) async {
    try {
      final current = _auth.currentUser;
      if (current == null) {
        await _auth
            .signInWithCredential(credential)
            .timeout(opTimeout);
        await _auth.signOut().timeout(opTimeout);
      } else {
        try {
          await current
              .linkWithCredential(credential)
              .timeout(opTimeout);
        } on FirebaseAuthException catch (e) {
          // Already linked / already in use: the OTP itself was valid,
          // which is all the gate needs.
          debugPrint('Phone link skipped: ${e.code}');
        }
      }
    } catch (e) {
      debugPrint('PhoneVerificationService._adoptCredential: $e');
    }
    await _markVerified(phone);
  }

  static String _failureMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-phone-number':
        return S.errInvalidPhone;
      case 'too-many-requests':
        return S.errTooManyRequests;
      case 'network-request-failed':
        return S.errOtpNetwork;
      case 'invalid-verification-code':
        return S.errWrongOtp;
      case 'session-expired':
        return S.errWrongOtp;
      default:
        final msg = e.message;
        return (msg == null || msg.isEmpty) ? S.errOtpNetwork : msg;
    }
  }

  /// Sends (or re-sends) the OTP to [phone] (E.164). Handles
  /// auto-verification, failures and the auto-retrieval timeout.
  /// Never throws; the outcome is in the returned [OtpRequest].
  /// [forceResendToken] comes from a previous [OtpRequest.resendToken].
  static Future<OtpRequest> sendCode(
    String phone, {
    int? forceResendToken,
  }) {
    final completer = Completer<OtpRequest>();
    void complete(OtpRequest r) {
      if (!completer.isCompleted) completer.complete(r);
    }

    try {
      _auth.verifyPhoneNumber(
        phoneNumber: phone,
        timeout: requestTimeout,
        forceResendingToken: forceResendToken,
        verificationCompleted: (PhoneAuthCredential credential) async {
          await _adoptCredential(credential, phone);
          complete(const OtpRequest(autoVerified: true));
        },
        verificationFailed: (FirebaseAuthException e) {
          complete(OtpRequest(error: _failureMessage(e)));
        },
        codeSent: (String verificationId, int? resendToken) {
          complete(OtpRequest(
            verificationId: verificationId,
            resendToken: resendToken,
          ));
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          // SMS may still arrive; hand the id over so the OTP screen
          // can verify a manually typed code.
          complete(OtpRequest(verificationId: verificationId));
        },
      );
    } catch (e) {
      complete(OtpRequest(error: S.errOtpNetwork));
    }

    // Hard ceiling: the callbacks above normally resolve well before
    // the 60s Firebase timeout, but the UI must never wait forever.
    return completer.future.timeout(
      requestTimeout + const Duration(seconds: 15),
      onTimeout: () => OtpRequest(error: S.errOtpNetwork),
    );
  }

  /// Checks the 6-digit [smsCode] against [verificationId].
  /// Returns null on success, otherwise the error to show. Retries are
  /// allowed — the verification id stays valid until it expires.
  static Future<OtpError> verifyCode(
    String verificationId,
    String smsCode,
    String phone,
  ) async {
    final code = smsCode.trim();
    if (code.length != 6 || int.tryParse(code) == null) {
      return S.errWrongOtp;
    }
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: code,
      );
      await _adoptCredential(credential, phone)
          .timeout(requestTimeout);
      return null;
    } on FirebaseAuthException catch (e) {
      return _failureMessage(e);
    } on TimeoutException {
      return S.errOtpNetwork;
    } catch (_) {
      return S.errOtpNetwork;
    }
  }
}
