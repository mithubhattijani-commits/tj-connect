import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:tj_connect/theme.dart';

/// Play/pause voice message tile with progress + duration + speed toggle.
/// Double-speed voice playback (1x → 1.5x → 2x) matches the WhatsApp
/// Nov 2026 rollout. Each tile owns its player; disposed with the tile.
class VoiceMessageTile extends StatefulWidget {
  const VoiceMessageTile({
    super.key,
    required this.audioUrl,
    required this.durationMs,
    required this.isMine,
  });

  final String audioUrl;
  final int durationMs;
  final bool isMine;

  @override
  State<VoiceMessageTile> createState() => _VoiceMessageTileState();
}

class _VoiceMessageTileState extends State<VoiceMessageTile> {
  late final AudioPlayer _player;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<void>? _doneSub;
  bool _playing = false;
  Duration _position = Duration.zero;

  /// Playback speeds available on the toggle chip (WhatsApp parity).
  static const List<double> _speeds = <double>[1.0, 1.5, 2.0];
  int _speedIndex = 0;

  @override
  void initState() {
    super.initState();
    _player = AudioPlayer();
    _posSub = _player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _doneSub = _player.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _playing = false;
          _position = Duration.zero;
        });
      }
    });
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _doneSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_playing) {
      await _player.pause();
      if (mounted) setState(() => _playing = false);
      return;
    }
    try {
      await _player.setPlaybackRate(_speeds[_speedIndex]);
    } catch (_) {
      // Speed unsupported on this device: keep default 1x playback.
    }
    await _player.play(UrlSource(widget.audioUrl));
    if (mounted) setState(() => _playing = true);
  }

  Future<void> _cycleSpeed() async {
    final int next = (_speedIndex + 1) % _speeds.length;
    setState(() => _speedIndex = next);
    if (_playing) {
      try {
        await _player.setPlaybackRate(_speeds[next]);
      } catch (_) {
        // Keep playing at the old rate.
      }
    }
  }

  String _speedLabel() {
    final double s = _speeds[_speedIndex];
    return s == s.toInt() ? '${s.toInt()}x' : '${s}x';
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final total = Duration(milliseconds: widget.durationMs);
    final shown = _position > Duration.zero && _playing ? _position : total;
    final progress = total.inMilliseconds > 0
        ? (_position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;
    final iconColor = widget.isMine ? Colors.white : AppTheme.waDarkGreen;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
          color: iconColor,
          onPressed: _toggle,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LinearProgressIndicator(
                value: progress,
                minHeight: 3,
                backgroundColor: iconColor.withValues(alpha: 0.25),
                valueColor: AlwaysStoppedAnimation<Color>(iconColor),
              ),
              const SizedBox(height: 2),
              Text(
                _fmt(shown),
                style: TextStyle(
                  fontSize: 11,
                  color: iconColor.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: _cycleSpeed,
          child: Container(
            padding: const EdgeInsets.symmetric(
                horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _speedLabel(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: iconColor,
              ),
            ),
          ),
        ),
        Icon(Icons.mic, size: 18, color: iconColor.withValues(alpha: 0.7)),
      ],
    );
  }
}

