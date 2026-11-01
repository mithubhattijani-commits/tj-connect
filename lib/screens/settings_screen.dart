import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:tj_connect/l10n/language_service.dart';
import 'package:tj_connect/l10n/strings.dart';
import 'package:tj_connect/models/app_user.dart';
import 'package:tj_connect/screens/splash_screen.dart';
import 'package:tj_connect/services/app_hide_service.dart';
import 'package:tj_connect/services/auth_service.dart';
import 'package:tj_connect/services/update_service.dart';
import 'package:tj_connect/services/unity_ads_service.dart';
import 'package:tj_connect/theme.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:tj_connect/widgets/user_avatar.dart';

/// Profile, App Hide, update check, sign out, about.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _username = TextEditingController();
  final _hidePass = TextEditingController();
  final _unhidePass = TextEditingController();
  final _picker = ImagePicker();
  bool _hideHasPassword = false;
  bool _hidden = false;
  bool _busyPhoto = false;
  String _version = '';

  @override
  void initState() {
    super.initState();
    _refreshHideState();
    PackageInfo.fromPlatform().then((info) {
      if (mounted) {
        setState(() => _version =
            '${info.version}+${info.buildNumber}');
      }
    });
  }

  @override
  void dispose() {
    _username.dispose();
    _hidePass.dispose();
    _unhidePass.dispose();
    super.dispose();
  }

  Future<void> _refreshHideState() async {
    final has = await AppHideService.hasPassword();
    final hidden = await AppHideService.isHidden();
    if (mounted) {
      setState(() {
        _hideHasPassword = has;
        _hidden = hidden;
      });
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _saveUsername() async {
    final v = _username.text.trim();
    if (v.isEmpty) return;
    final err = await AuthService.updateUsername(v);
    if (!mounted) return;
    _snack(err ?? S.done);
    if (err == null) _username.clear();
  }

  Future<void> _changePhoto() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 512,
    );
    if (picked == null || !mounted) return;
    setState(() => _busyPhoto = true);
    final err = await AuthService.updatePhoto(File(picked.path));
    if (mounted) setState(() => _busyPhoto = false);
    _snack(err ?? S.done);
  }

  Future<void> _hide() async {
    final pass = _hidePass.text;
    if (pass.length < 4) {
      _snack(S.errPasswordShort);
      return;
    }
    final err = await AppHideService.hide(pass);
    _hidePass.clear();
    await _refreshHideState();
    _snack(err ?? S.appHidden);
  }

  Future<void> _unhide() async {
    final err =
        await AppHideService.unhide(_unhidePass.text);
    _unhidePass.clear();
    await _refreshHideState();
    _snack(err ?? S.appUnhidden);
  }

  Future<void> _signOut() async {
    await AuthService.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
          builder: (_) => const SplashScreen()),
      (_) => false,
    );
  }


  Widget _section(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
          child: Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        Card(
          margin:
              const EdgeInsets.symmetric(horizontal: 12),
          child: Column(children: children),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<AppUser?>(
        stream: AuthService.userStream,
        builder: (context, snap) {
          final user = snap.data;
          return ListView(
            children: [
              // ---- Profile ----
              _section(S.profile, [
                ListTile(
                  leading: UserAvatar(
                    name: user?.username ?? '?',
                    photoUrl: user?.photoUrl,
                    radius: 28,
                  ),
                  title: Text(user?.username ?? '…'),
                  subtitle:
                      Text(user?.email ?? '', maxLines: 1),
                  trailing: _busyPhoto
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2),
                        )
                      : IconButton(
                          icon: const Icon(Icons.camera_alt),
                          tooltip: S.changePhoto,
                          onPressed: _changePhoto,
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _username,
                          decoration: InputDecoration(
                            labelText: S.editUsername,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _saveUsername,
                        child: Text(S.save),
                      ),
                    ],
                  ),
                ),
              ]),
              // ---- Language ----
              _section(S.language, [
                ValueListenableBuilder<String>(
                  valueListenable: LanguageService.current,
                  builder: (BuildContext context, String code, _) {
                    return RadioGroup<String>(
                      groupValue: code,
                      onChanged: (String? v) {
                        if (v != null) {
                          LanguageService.setLanguage(v);
                        }
                      },
                      child: const Column(
                        children: [
                          RadioListTile<String>(
                            title: Text('اردو'),
                            value: LanguageService.urdu,
                          ),
                          RadioListTile<String>(
                            title: Text('English'),
                            value: LanguageService.english,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ]),
              // ---- App Hide ----
              _section(S.appHide, [
                Padding(
                  padding:
                      const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Text(S.appHideDesc),
                ),
                if (_hidden)
                  ListTile(
                    leading: const Icon(Icons.visibility_off,
                        color: Colors.orange),
                    title: Text(S.appCurrentlyHidden),
                  ),
                if (!_hideHasPassword)
                  Padding(
                    padding:
                        const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _hidePass,
                            obscureText: true,
                            decoration: InputDecoration(
                              labelText: S.newPassword,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _hide,
                          child: Text(S.hideNow),
                        ),
                      ],
                    ),
                  )
                else
                  Padding(
                    padding:
                        const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.stretch,
                      children: [
                        if (!_hidden)
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _hidePass,
                                  obscureText: true,
                                  decoration:
                                      InputDecoration(
                                    labelText: S.enterPassword,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                onPressed: _hide,
                                child: Text(S.hideNow),
                              ),
                            ],
                          ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _unhidePass,
                                obscureText: true,
                                decoration:
                                    InputDecoration(
                                  labelText: S.enterPassword,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: _unhide,
                              child: Text(S.unhide),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.waGreen
                                .withValues(alpha: 0.12),
                            borderRadius:
                                BorderRadius.circular(8),
                          ),
                          child: Text(
                            S.dialCodeNote,
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontWeight:
                                    FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
              ]),
              // ---- Support (voluntary rewarded ad) ----
              _section(S.supportUs, [
                const _SupportCard(),
              ]),
              // ---- Help & Support (WhatsApp) ----
              _section(S.helpSupport, [
                ListTile(
                  leading: const Icon(Icons.support_agent),
                  title: Text(S.helpSupportName),
                  subtitle: const Text('WhatsApp'),
                  trailing: const Icon(Icons.chat),
                  onTap: () async {
                    final uri = Uri.parse('https://wa.me/923090808180');
                    if (await canLaunchUrl(uri)) {
                      await launchUrl(uri,
                          mode: LaunchMode.externalApplication);
                    }
                  },
                ),
              ]),
              // ---- Update / about / sign out ----
              _section(S.about, [
                ListTile(
                  leading: const Icon(Icons.system_update),
                  title: Text(S.checkUpdate),
                  onTap: () =>
                      UpdateService.checkManually(context),
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: Text(S.appName),
                  subtitle: Text('${S.version} $_version'),
                ),
                ListTile(
                  leading: const Icon(Icons.logout,
                      color: Colors.red),
                  title: Text(S.signOut,
                      style: TextStyle(color: Colors.red)),
                  onTap: _signOut,
                ),
              ]),
              const SizedBox(height: 12),
              const AdvertisingBanner(),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }
}

  /// Voluntary rewarded-video support card (Unity Ads).
///
/// Never gates any feature, never blocks a flow. A failed load/show is a
/// silent no-op with a snackbar — never an error dialog.
class _SupportCard extends StatefulWidget {
  const _SupportCard();

  @override
  State<_SupportCard> createState() => _SupportCardState();
}

class _SupportCardState extends State<_SupportCard> {
  bool _busy = false;

  Future<void> _watchAd() async {
    if (_busy) return;
    if (!UnityAdsService.isInitialized) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(S.adNotReady)));
      return;
    }
    setState(() => _busy = true);
    final result = await UnityAdsService.showRewardedAd();
    if (!mounted) return;
    setState(() => _busy = false);
    final msg = switch (result) {
      UnityAdResult.completed => S.thanksSupport,
      UnityAdResult.skipped => S.adSkipped,
      UnityAdResult.failed => S.adFailed,
    };
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(S.supportDesc),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _busy ? null : _watchAd,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child:
                          CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.play_circle_outline),
              label: Text(_busy ? S.adRunning : S.watchAd),
            ),
          ),
        ],
      ),
    );
  }
}

/// In-app advertising banner (Jaani, 2 Nov 2026): placed in the About
/// section of Settings. Tapping opens a WhatsApp chat with Nigraan TV
/// for ad bookings.
class AdvertisingBanner extends StatelessWidget {
  const AdvertisingBanner({super.key});

  static const String _waUrl = 'https://wa.me/923090808180';

  Future<void> _openWhatsApp() async {
    final Uri uri = Uri.parse(_waUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 3,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: _openWhatsApp,
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Color(0xFF0F2027),
                Color(0xFF203A43),
                Color(0xFF2C5364),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  'assets/jaani_ad_banner.jpg',
                  width: 84,
                  height: 112,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'For Advertising',
                      style: TextStyle(
                        color: Color(0xFFFFD76A),
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Contact Us on WhatsApp:',
                      style:
                          TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(Icons.chat,
                            color: Color(0xFF25D366), size: 18),
                        SizedBox(width: 6),
                        Text(
                          '03090808180',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
