import 'dart:async';

import 'package:flutter/material.dart';
import 'package:tj_connect/l10n/strings.dart';
import 'package:tj_connect/services/phone_verification_service.dart';
import 'package:tj_connect/theme.dart';

/// Step 2 of phone verification: 6-digit OTP entry, Verify button, and
/// "Resend OTP" with a 30-second cooldown timer. Wrong codes show an
/// error and allow retry; every operation has a timeout.
class OtpScreen extends StatefulWidget {
  const OtpScreen({
    super.key,
    required this.phone,
    required this.verificationId,
    this.resendToken,
    required this.onVerified,
  });

  final String phone;
  final String verificationId;
  final int? resendToken;
  final VoidCallback onVerified;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  static const int _cooldownSeconds = 30;

  final _code = TextEditingController();
  bool _busy = false;
  bool _resending = false;
  int _cooldown = _cooldownSeconds;
  Timer? _timer;
  late String _verificationId;
  int? _resendToken;

  @override
  void initState() {
    super.initState();
    _verificationId = widget.verificationId;
    _resendToken = widget.resendToken;
    _startCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = _cooldownSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_cooldown <= 1) {
        t.cancel();
        setState(() => _cooldown = 0);
      } else {
        setState(() => _cooldown--);
      }
    });
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _verify() async {
    if (_busy) return;
    final code = _code.text.trim();
    if (code.length != 6) {
      _snack(S.errWrongOtp);
      return;
    }
    setState(() => _busy = true);
    final err = await PhoneVerificationService.verifyCode(
      _verificationId,
      code,
      widget.phone,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      _snack(err);
      return;
    }
    widget.onVerified();
  }

  Future<void> _resend() async {
    if (_resending || _cooldown > 0) return;
    setState(() => _resending = true);
    final req = await PhoneVerificationService.sendCode(
      widget.phone,
      forceResendToken: _resendToken,
    );
    if (!mounted) return;
    setState(() => _resending = false);
    if (!req.ok) {
      _snack(req.error ?? S.errOtpNetwork);
      return;
    }
    if (req.autoVerified) {
      _snack(S.otpAutoVerified);
      widget.onVerified();
      return;
    }
    if (req.verificationId != null) {
      _verificationId = req.verificationId!;
      _resendToken = req.resendToken ?? _resendToken;
    }
    _snack(S.otpSentTo(widget.phone));
    _startCooldown();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(S.otpTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.mark_chat_read,
                size: 64, color: AppTheme.waGreen),
            const SizedBox(height: 16),
            Text(
              S.otpSentTo(widget.phone),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15),
            ),
            const SizedBox(height: 28),
            TextField(
              controller: _code,
              enabled: !_busy,
              keyboardType: TextInputType.number,
              maxLength: 6,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 28,
                letterSpacing: 12,
                fontWeight: FontWeight.bold,
              ),
              decoration: InputDecoration(
                labelText: S.otpLabel,
                counterText: '',
              ),
              onSubmitted: (_) => _verify(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _verify,
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(S.verify),
            ),
            const SizedBox(height: 12),
            Center(
              child: _resending
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : TextButton(
                      onPressed:
                          (_cooldown > 0 || _resending) ? null : _resend,
                      child: Text(
                        _cooldown > 0
                            ? S.resendInSeconds(_cooldown)
                            : S.resendOtp,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
