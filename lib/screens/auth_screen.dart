import 'package:flutter/material.dart';
import 'package:tj_connect/l10n/strings.dart';
import 'package:tj_connect/screens/home_screen.dart';
import 'package:tj_connect/services/auth_service.dart';
import 'package:tj_connect/theme.dart';

/// Login / signup with tabs. Signup shows an email-verification notice
/// with a resend button. All validation messages are bilingual.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _loginKey = GlobalKey<FormState>();
  final _signupKey = GlobalKey<FormState>();

  final _loginEmail = TextEditingController();
  final _loginPass = TextEditingController();
  final _suEmail = TextEditingController();
  final _suUser = TextEditingController();
  final _suPass = TextEditingController();

  bool _busy = false;
  bool _justSignedUp = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _loginEmail.dispose();
    _loginPass.dispose();
    _suEmail.dispose();
    _suUser.dispose();
    _suPass.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  String? _emailErr(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return S.errEmailRequired;
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) {
      return S.errEmailInvalid;
    }
    return null;
  }

  String? _passErr(String? v) =>
      (v ?? '').length < 6 ? S.errPasswordShort : null;

  String? _userErr(String? v) {
    final s = (v ?? '').trim();
    return (s.length < 3 || s.length > 20) ? S.errUsernameShort : null;
  }

  Future<void> _login() async {
    if (!(_loginKey.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    final err = await AuthService.signIn(
      email: _loginEmail.text.trim(),
      password: _loginPass.text,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      _snack(err);
      return;
    }
    _goHome();
  }

  Future<void> _signup() async {
    if (!(_signupKey.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    final err = await AuthService.signUp(
      email: _suEmail.text.trim(),
      username: _suUser.text.trim(),
      password: _suPass.text,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (err == null) _justSignedUp = true;
    });
    if (err != null) _snack(err);
  }

  Future<void> _resend() async {
    final err = await AuthService.sendVerificationEmail();
    _snack(err ?? S.emailSent);
  }

  void _goHome() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
      (_) => false,
    );
  }

  Widget _field(
    TextEditingController c,
    String label,
    String? Function(String?) validator, {
    bool obscure = false,
    TextInputType type = TextInputType.text,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: c,
        validator: validator,
        obscureText: obscure,
        keyboardType: type,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }

  Widget _loginForm() {
    return Form(
      key: _loginKey,
      child: Column(
        children: [
          _field(_loginEmail, S.email, _emailErr,
              type: TextInputType.emailAddress),
          _field(_loginPass, S.password, _passErr, obscure: true),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _busy ? null : _login,
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text(S.login),
            ),
          ),
        ],
      ),
    );
  }

  Widget _signupForm() {
    if (_justSignedUp) {
      return Column(
        children: [
          Card(
            color: AppTheme.bubbleMineLight,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Icon(Icons.mark_email_read,
                      color: AppTheme.waDarkGreen, size: 40),
                  const SizedBox(height: 8),
                  const Text(S.verifyNotice, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(
                        onPressed: _resend,
                        child: const Text(S.resendEmail),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _goHome,
                        child: const Text(S.continue_),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }
    return Form(
      key: _signupKey,
      child: Column(
        children: [
          _field(_suEmail, S.email, _emailErr,
              type: TextInputType.emailAddress),
          _field(_suUser, S.username, _userErr),
          _field(_suPass, S.password, _passErr, obscure: true),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _busy ? null : _signup,
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text(S.signup),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(S.appName),
        bottom: TabBar(
          controller: _tabs,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          tabs: const [
            Tab(text: S.login),
            Tab(text: S.signup),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(Icons.chat_bubble,
                size: 64, color: AppTheme.waGreen),
            const SizedBox(height: 8),
            const Text(S.tagline, style: TextStyle(fontSize: 15)),
            const SizedBox(height: 24),
            SizedBox(
              height: 460,
              child: TabBarView(
                controller: _tabs,
                children: [_loginForm(), _signupForm()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
