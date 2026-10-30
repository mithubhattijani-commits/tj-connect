// Outgoing-call screen: shows the callee while the call rings, with a single
// red end button. Push right after CallService.startCall returns null.
// Reacts to state: answered -> active screen, ended/declined -> pop back.
import 'package:flutter/material.dart';

import '../../l10n/strings.dart';
import '../../services/call_service.dart';
import 'active_call_screen.dart';
import 'call_button.dart';

class OutgoingCallScreen extends StatefulWidget {
  const OutgoingCallScreen({super.key});

  @override
  State<OutgoingCallScreen> createState() => _OutgoingCallScreenState();
}

class _OutgoingCallScreenState extends State<OutgoingCallScreen> {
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
    if (s == CallState.active) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const ActiveCallScreen()),
      );
    } else if (s == CallState.ended || s == CallState.idle) {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _end() async {
    await CallService.endCall();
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
              S.calling,
              style: TextStyle(color: Colors.white70, fontSize: 16),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(bottom: 64),
              child: CallButton(
                label: S.endCall,
                icon: Icons.call_end,
                color: Colors.red.shade600,
                onPressed: _end,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
