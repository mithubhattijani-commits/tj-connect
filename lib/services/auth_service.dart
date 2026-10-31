import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import 'firebase_service.dart';
import 'storage_service.dart';

/// Email/password auth + `users/{uid}` profile management.
/// All public methods are safe to call without Firebase ready — they
/// return bilingual error strings (or null on success) and never throw.
class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static AppUser? _current;
  // The subscription object must be retained; dropping the reference
  // would cancel auth-state tracking.
  // ignore: unused_field
  static StreamSubscription<AppUser?>? _cacheSub;
  static bool _tracking = false;

  static void _ensureTracking() {
    if (_tracking) return;
    _tracking = true;
    try {
      _cacheSub = userStream.listen((u) => _current = u);
    } catch (e) {
      debugPrint('AuthService tracking failed: $e');
    }
  }

  /// Emits the signed-in [AppUser] (from the users doc), null when signed out.
  static Stream<AppUser?> get userStream {
    try {
      return _auth.authStateChanges().asyncExpand((fbUser) {
        if (fbUser == null) return Stream<AppUser?>.value(null);
        return _db
            .collection('users')
            .doc(fbUser.uid)
            .snapshots()
            .map((snap) => snap.exists && snap.data() != null
                ? AppUser.fromMap(snap.id, snap.data()!)
                : null);
      });
    } catch (e) {
      debugPrint('AuthService.userStream failed: $e');
      return Stream<AppUser?>.value(null);
    }
  }

  static AppUser? get currentUser {
    _ensureTracking();
    return _current;
  }

  static String? get currentUid {
    _ensureTracking();
    return _current?.uid ?? _auth.currentUser?.uid;
  }

  static bool get isEmailVerified {
    try {
      return _auth.currentUser?.emailVerified ?? false;
    } catch (_) {
      return false;
    }
  }

  static String? _firebaseReady() => FirebaseService.isReady
      ? null
      : 'فائربیس تیار نہیں / Firebase is not ready';

  /// Creates the account, the `users/{uid}` doc, and sends verification email.
  /// Returns a bilingual error string, or null on success.
  static Future<String?> signUp({
    required String email,
    required String username,
    required String password,
  }) async {
    final notReady = _firebaseReady();
    if (notReady != null) return notReady;
    _ensureTracking();

    final name = username.trim();
    if (name.length < 3 || name.length > 20) {
      return 'نام 3 سے 20 حروف کا ہو / Username must be 3–20 characters';
    }
    if (!RegExp(r'^[A-Za-z0-9_.\- ]+$').hasMatch(name)) {
      return 'نام میں صرف حروف، اعداد اور _ . - ہو سکتے ہیں / '
          'Username may only contain letters, numbers and _ . -';
    }
    if (password.length < 6) {
      return 'پاس ورڈ کم از کم 6 حروف کا ہو / Password must be at least 6 characters';
    }

    try {
      // Case-insensitive uniqueness on usernameLower.
      final taken = await _db
          .collection('users')
          .where('usernameLower', isEqualTo: name.toLowerCase())
          .limit(1)
          .get();
      if (taken.docs.isNotEmpty) {
        return 'یہ نام پہلے سے استعمال میں ہے / This username is already taken';
      }

      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final uid = cred.user!.uid;

      await _db.collection('users').doc(uid).set({
        'username': name,
        'usernameLower': name.toLowerCase(),
        'email': email.trim(),
        'photoUrl': '',
        'online': true,
        'lastSeen': FieldValue.serverTimestamp(),
        'fcmTokens': <String>[],
        'createdAt': FieldValue.serverTimestamp(),
      });

      await cred.user!.sendEmailVerification();
      return null;
    } on FirebaseAuthException catch (e) {
      return _authError(e);
    } catch (e) {
      debugPrint('AuthService.signUp failed: $e');
      return 'اکاؤنٹ نہیں بن سکا / Could not create account';
    }
  }

  /// Signs in. Returns a bilingual error string, or null on success.
  static Future<String?> signIn({
    required String email,
    required String password,
  }) async {
    final notReady = _firebaseReady();
    if (notReady != null) return notReady;
    _ensureTracking();
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final uid = _auth.currentUser?.uid;
      if (uid != null) {
        // Best-effort presence flip; ignore failures.
        try {
          await _db.collection('users').doc(uid).update({
            'online': true,
            'lastSeen': FieldValue.serverTimestamp(),
          });
        } catch (_) {}
      }
      return null;
    } on FirebaseAuthException catch (e) {
      return _authError(e);
    } catch (e) {
      debugPrint('AuthService.signIn failed: $e');
      return 'لاگ اِن ناکام / Sign in failed';
    }
  }

  static Future<void> signOut() async {
    try {
      final uid = _auth.currentUser?.uid;
      if (uid != null) {
        try {
          await _db.collection('users').doc(uid).update({
            'online': false,
            'lastSeen': FieldValue.serverTimestamp(),
          });
        } catch (_) {}
      }
      await _auth.signOut();
    } catch (e) {
      debugPrint('AuthService.signOut failed: $e');
    }
    _current = null;
  }

  /// Re-sends the verification email. Error string or null on success.
  static Future<String?> sendVerificationEmail() async {
    final notReady = _firebaseReady();
    if (notReady != null) return notReady;
    try {
      final user = _auth.currentUser;
      if (user == null) {
        return 'پہلے لاگ اِن کریں / Please sign in first';
      }
      await user.sendEmailVerification();
      return null;
    } catch (e) {
      debugPrint('AuthService.sendVerificationEmail failed: $e');
      return 'ای میل نہیں بھیجی جا سکی / Could not send verification email';
    }
  }

  static Future<void> reloadUser() async {
    try {
      await _auth.currentUser?.reload();
    } catch (e) {
      debugPrint('AuthService.reloadUser failed: $e');
    }
  }

  /// Updates the username (unique, 3–20 chars). Error string or null.
  static Future<String?> updateUsername(String username) async {
    final notReady = _firebaseReady();
    if (notReady != null) return notReady;
    final uid = currentUid;
    if (uid == null) return 'پہلے لاگ اِن کریں / Please sign in first';

    final name = username.trim();
    if (name.length < 3 || name.length > 20) {
      return 'نام 3 سے 20 حروف کا ہو / Username must be 3–20 characters';
    }
    try {
      final taken = await _db
          .collection('users')
          .where('usernameLower', isEqualTo: name.toLowerCase())
          .limit(1)
          .get();
      final clash =
          taken.docs.any((d) => d.id != uid); // allow keeping own name
      if (clash) {
        return 'یہ نام پہلے سے استعمال میں ہے / This username is already taken';
      }
      await _db.collection('users').doc(uid).update({
        'username': name,
        'usernameLower': name.toLowerCase(),
      });
      return null;
    } catch (e) {
      debugPrint('AuthService.updateUsername failed: $e');
      return 'نام تبدیل نہیں ہو سکا / Could not update username';
    }
  }

  /// Uploads a new profile photo and updates `users/{uid}.photoUrl`.
  /// Error string or null on success.
  static Future<String?> updatePhoto(File image) async {
    final notReady = _firebaseReady();
    if (notReady != null) return notReady;
    final uid = currentUid;
    if (uid == null) return 'پہلے لاگ اِن کریں / Please sign in first';
    try {
      final url = await StorageService.uploadProfilePhoto(uid, image);
      if (url == null) {
        return 'تصویر اپ لوڈ نہیں ہوئی / Photo upload failed';
      }
      await _db.collection('users').doc(uid).update({'photoUrl': url});
      return null;
    } catch (e) {
      debugPrint('AuthService.updatePhoto failed: $e');
      return 'تصویر اپ لوڈ نہیں ہوئی / Photo upload failed';
    }
  }

  static String _authError(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'یہ ای میل پہلے سے رجسٹرڈ ہے / This email is already registered';
      case 'invalid-email':
        return 'ای میل درست نہیں / Invalid email address';
      case 'weak-password':
        return 'پاس ورڈ کمزور ہے / Password is too weak';
      case 'user-not-found':
        return 'اکاؤنٹ نہیں ملا / No account found for this email';
      case 'wrong-password':
      case 'invalid-credential':
        return 'ای میل یا پاس ورڈ غلط ہے / Wrong email or password';
      case 'too-many-requests':
        return 'بہت سی کوششیں — کچھ دیر بعد کوشش کریں / '
            'Too many attempts — try again later';
      case 'network-request-failed':
        return 'انٹرنیٹ نہیں ہے / No internet connection';
      default:
        debugPrint('AuthService auth error ${e.code}: ${e.message}');
        return 'کچھ غلط ہو گیا / Something went wrong';
    }
  }
}
