// Incoming-call screen: shows the caller, accept (green) / decline (red).
//
// Push with the callId from the map emitted by
// CallService.incomingCallStream (key 'callId'). Accepting navigates to the
// active-call screen; declining or a remote hang-up pops back.
import 'package:flutter/material.dart';

import '../../l10n/strings.dart';
import '../../services/call_service.dart';
import 'active_call_screen.dart';
import 'call_button.dart';

class IncomingCallScreen extends StatefulWidget {
  final String? callId;

  const IncomingCallScreen({super.key, this.callId});

  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen> {
  String get _callId => widget.callId ?? CallService.activeCallId ?? '';

  @override
  void initState() {
    super.initState();
    CallService.state.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    CallService.state.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (!mounted) return;
    final s = CallService.state.value;
    if (s == CallState.ended || s == CallState.idle) {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _accept() async {
    final id = _callId;
    if (id.isEmpty) return;
    await CallService.acceptCall(id);
    if (!mounted) return;
    if (CallService.state.value == CallState.active) {
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const ActiveCallScreen()),
      );
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _decline() async {
    final id = _callId;
    if (id.isNotEmpty) await CallService.declineCall(id);
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final name = CallService.peerName ?? S.unknownUser;
    return Scaffold(
      backgroundColor: const Color(0xFF101418),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 72),
            CircleAvatar(
              radius: 52,
              backgroundColor: Colors.teal.shade700,
              child: Text(
                name.isNotEmpty ? name.characters.first : '?',
                style: const TextStyle(fontSize: 44, color: Colors.white),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              name,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              S.incomingCallLabel,
              style: TextStyle(color: Colors.white70, fontSize: 16),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(bottom: 64),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  CallButton(
                    label: S.decline,
                    icon: Icons.call_end,
                    color: Colors.red.shade600,
                    onPressed: _decline,
                  ),
                  CallButton(
                    label: S.accept,
                    icon: Icons.call,
                    color: Colors.green.shade600,
                    onPressed: _accept,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
