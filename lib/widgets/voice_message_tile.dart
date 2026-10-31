import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:tj_connect/theme.dart';

/// Play/pause voice message tile with progress + duration.
/// Each tile owns its player; disposed with the tile.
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
    await _player.play(UrlSource(widget.audioUrl));
    if (mounted) setState(() => _playing = true);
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
        Icon(Icons.mic, size: 18, color: iconColor.withValues(alpha: 0.7)),
      ],
    );
  }
}
