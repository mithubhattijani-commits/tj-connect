// Active-call screen: peer name, live elapsed timer, mute / speaker / end
// buttons. Driven by CallService's ValueNotifiers; pops when the call ends.
import 'package:flutter/material.dart';

import '../../l10n/strings.dart';
import '../../services/call_service.dart';
import 'call_button.dart';

class ActiveCallScreen extends StatefulWidget {
  const ActiveCallScreen({super.key});

  @override
  State<ActiveCallScreen> createState() => _ActiveCallScreenState();
}

class _ActiveCallScreenState extends State<ActiveCallScreen> {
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

  Future<void> _end() async {
    await CallService.endCall();
    if (mounted) Navigator.of(context).maybePop();
  }

  static String _formatElapsed(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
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
            ValueListenableBuilder<Duration>(
              valueListenable: CallService.elapsed,
              builder: (context, elapsed, _) => Text(
                _formatElapsed(elapsed),
                style: const TextStyle(color: Colors.white70, fontSize: 18),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(bottom: 64),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: CallService.muted,
                    builder: (context, isMuted, _) => CallButton(
                      label: isMuted ? S.unmute : S.mute,
                      icon: isMuted ? Icons.mic_off : Icons.mic,
                      color: Colors.grey.shade700,
                      active: isMuted,
                      onPressed: CallService.toggleMute,
                    ),
                  ),
                  CallButton(
                    label: S.endCall,
                    icon: Icons.call_end,
                    color: Colors.red.shade600,
                    onPressed: _end,
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: CallService.speakerOn,
                    builder: (context, on, _) => CallButton(
                      label: S.speaker,
                      icon: Icons.volume_up,
                      color: Colors.grey.shade700,
                      active: on,
                      onPressed: CallService.toggleSpeaker,
                    ),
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
