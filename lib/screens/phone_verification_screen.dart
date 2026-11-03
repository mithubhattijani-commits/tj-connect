import 'package:flutter/material.dart';
import 'package:tj_connect/l10n/strings.dart';
import 'package:tj_connect/screens/otp_screen.dart';
import 'package:tj_connect/services/phone_verification_service.dart';
import 'package:tj_connect/theme.dart';

/// Step 1 of phone verification: country code (+92 default) + mobile
/// number, then "send OTP". WhatsApp-style: the number is the device
/// identity check, separate from the email login.
class PhoneVerificationScreen extends StatefulWidget {
  const PhoneVerificationScreen({super.key, required this.onVerified});

  /// Called (and the flow popped) once the number is verified.
  final VoidCallback onVerified;

  @override
  State<PhoneVerificationScreen> createState() =>
      _PhoneVerificationScreenState();
}

class _PhoneVerificationScreenState extends State<PhoneVerificationScreen> {
  static const List<String> _countryCodes = [
    '+92',
    '+971',
    '+966',
    '+974',
    '+965',
    '+973',
    '+968',
    '+1',
    '+44',
  ];

  String _countryCode = '+92';
  final _phone = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _send() async {
    if (_busy) return;
    final phone =
        PhoneVerificationService.normalize(_countryCode, _phone.text);
    if (phone == null) {
      _snack(S.errInvalidPhone);
      return;
    }
    setState(() => _busy = true);
    final req = await PhoneVerificationService.sendCode(phone);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!req.ok) {
      _snack(req.error ?? S.errOtpNetwork);
      return;
    }
    if (req.autoVerified) {
      _snack(S.otpAutoVerified);
      widget.onVerified();
      return;
    }
    if (req.verificationId == null) {
      _snack(S.errOtpNetwork);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OtpScreen(
          phone: phone,
          verificationId: req.verificationId!,
          resendToken: req.resendToken,
          onVerified: widget.onVerified,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(S.phoneVerifyTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.sms, size: 64, color: AppTheme.waGreen),
            const SizedBox(height: 16),
            Text(
              S.phoneVerifySubtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15),
            ),
            const SizedBox(height: 28),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 108,
                  child: DropdownButtonFormField<String>(
                    // `value:` is deprecated; `initialValue` is the
                    // replacement. A key tied to the selection forces a
                    // fresh FormField state when the choice changes, so
                    // the picked code still displays correctly.
                    key: ValueKey(_countryCode),
                    initialValue: _countryCode,
                    items: _countryCodes
                        .map((c) => DropdownMenuItem(
                              value: c,
                              child: Text(c),
                            ))
                        .toList(),
                    onChanged: _busy
                        ? null
                        : (v) {
                            if (v != null) {
                              setState(() => _countryCode = v);
                            }
                          },
                    decoration: const InputDecoration(
                      labelText: '',
                      contentPadding: EdgeInsets.symmetric(
                          horizontal: 12, vertical: 16),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _phone,
                    enabled: !_busy,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: S.phoneNumberLabel,
                      hintText: '3001234567',
                    ),
                    onSubmitted: (_) => _send(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _send,
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(S.sendOtp),
            ),
          ],
        ),
      ),
    );
  }
}
