import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:tj_connect/l10n/language_service.dart';
import 'package:tj_connect/l10n/strings.dart';
import 'package:tj_connect/models/app_user.dart';
import 'package:tj_connect/screens/call/incoming_call_screen.dart';
import 'package:tj_connect/screens/home_screen.dart';
import 'package:tj_connect/screens/splash_screen.dart';
import 'package:tj_connect/services/admob_service.dart';
import 'package:tj_connect/services/auth_service.dart';
import 'package:tj_connect/services/call_service.dart';
import 'package:tj_connect/services/chat_service.dart';
import 'package:tj_connect/services/fcm_service.dart';
import 'package:tj_connect/services/firebase_service.dart';
import 'package:tj_connect/services/remote_config_service.dart';
import 'package:tj_connect/services/unity_ads_service.dart';
import 'package:tj_connect/theme.dart';

/// Global navigator key: lets the incoming-call listener push the
/// call screen from outside any widget context.
final GlobalKey<NavigatorState> navigatorKey =
    GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Never throws: on failure the app runs degraded (banner on home).
  await FirebaseService.init();

  // Fire-and-forget inits: none of them may block startup.
  unawaited(UnityAdsService.init());
  unawaited(AdMobService.init());
  unawaited(FcmService.init());

  // Load the saved language (Urdu default) before the UI starts.
  await LanguageService.load();

  // Remote config: returns fast (cache load only); the network refresh
  // runs in the background and never blocks startup.
  await remoteConfig.init();

  runApp(const TjConnectApp());
}

class TjConnectApp extends StatefulWidget {
  const TjConnectApp({super.key});

  @override
  State<TjConnectApp> createState() => _TjConnectAppState();
}

class _TjConnectAppState extends State<TjConnectApp>
    with WidgetsBindingObserver {
  StreamSubscription<AppUser?>? _authSub;
  StreamSubscription<Map<String, dynamic>?>? _callSub;
  final Set<String> _shownCallIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Foreground push → small in-app banner (best effort).
    FcmService.onForegroundMessage = (RemoteMessage msg) {
      final ctx = navigatorKey.currentContext;
      final text = msg.notification?.title ?? msg.data['title'];
      if (ctx != null && text != null && text.isNotEmpty) {
        ScaffoldMessenger.of(ctx).showSnackBar(
          SnackBar(content: Text(text.toString())),
        );
      }
    };

    // Incoming-call listener follows the signed-in user.
    _authSub = AuthService.userStream.listen((user) {
      _callSub?.cancel();
      _callSub = null;
      if (user == null) {
        _shownCallIds.clear();
        return;
      }
      // Mark self online once signed in.
      unawaited(ChatService.setOnline(true));
      _callSub =
          CallService.incomingCallStream(user.uid).listen((doc) {
        if (doc == null) return;
        final callId =
            (doc['callId'] ?? doc['id'] ?? '').toString();
        if (callId.isEmpty || _shownCallIds.contains(callId)) {
          return;
        }
        // Only interrupt when no call UI is already up.
        if (CallService.state.value != CallState.idle) return;
        _shownCallIds.add(callId);
        // The screen reads the caller name itself via
        // CallService.peerName; pass only the call id.
        navigatorKey.currentState?.push(
          MaterialPageRoute<void>(
            builder: (_) => IncomingCallScreen(callId: callId),
          ),
        );
      });
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSub?.cancel();
    _callSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Presence: online while resumed, offline otherwise.
    // Never throws (service contract), so no await needed.
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(ChatService.setOnline(true));
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        unawaited(ChatService.setOnline(false));
    }
  }

  @override
  Widget build(BuildContext context) {
    // Rebuilds the whole app when the language changes, so every
    // S.* string resolves in the newly selected language.
    return ValueListenableBuilder<String>(
      valueListenable: LanguageService.current,
      builder: (BuildContext context, String lang, _) {
        return MaterialApp(
          navigatorKey: navigatorKey,
          title: S.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeMode.system,
          home: const SplashScreen(),
          routes: {
            '/home': (_) => const HomeScreen(),
          },
        );
      },
    );
  }
}
