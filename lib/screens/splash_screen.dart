import 'dart:async';

import 'package:flutter/material.dart';
import 'package:tj_connect/l10n/strings.dart';
import 'package:tj_connect/models/app_user.dart';
import 'package:tj_connect/screens/auth_screen.dart';
import 'package:tj_connect/screens/home_screen.dart';
import 'package:tj_connect/screens/phone_verification_screen.dart';
import 'package:tj_connect/services/auth_service.dart';
import 'package:tj_connect/services/phone_verification_service.dart';
import 'package:tj_connect/theme.dart';

/// Splash: logo + loader, then the launch gate:
///  1. Phone verification (WhatsApp-style, once per install) — unverified
///     devices go to PhoneVerificationScreen. When Firebase is not
///     configured (degraded mode) this step is skipped.
///  2. Existing auth routing — signed-in user → HomeScreen, else
///     AuthScreen (unchanged behaviour).
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  StreamSubscription<AppUser?>? _sub;

  @override
  void initState() {
    super.initState();
    _gate();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  /// Phone gate first (bounded: never blocks the launch on a slow
  /// check), then the regular auth routing.
  Future<void> _gate() async {
    bool needsPhone = false;
    try {
      needsPhone = await PhoneVerificationService.needsVerification()
          .timeout(const Duration(seconds: 10), onTimeout: () => false);
    } catch (_) {
      needsPhone = false;
    }
    if (!mounted) return;
    if (needsPhone) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PhoneVerificationScreen(
            onVerified: _routeByAuth,
          ),
        ),
      );
      return;
    }
    _routeByAuth();
  }

  /// Existing routing: first AuthService.userStream event decides.
  void _routeByAuth() {
    _sub?.cancel();
    _sub = AuthService.userStream.take(1).listen((user) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) =>
              user == null ? const AuthScreen() : const HomeScreen(),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.waDarkGreen,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.chat_bubble, size: 88, color: Colors.white),
            SizedBox(height: 16),
            Text(
              S.appName,
              style: TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 8),
            Text(
              S.tagline,
              style: TextStyle(color: Colors.white70, fontSize: 15),
            ),
            SizedBox(height: 32),
            CircularProgressIndicator(color: Colors.white),
          ],
        ),
      ),
    );
  }
}
