import 'package:flutter/material.dart';
import 'package:tj_connect/l10n/strings.dart';
import 'package:tj_connect/theme.dart';

/// WhatsApp-style three-dot typing indicator.
class TypingIndicator extends StatefulWidget {
  const TypingIndicator({super.key, this.label});

  final String? label;

  @override
  State<TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<TypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.label ?? S.typing,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 6),
        ...List.generate(3, (i) {
          return AnimatedBuilder(
            animation: _controller,
            builder: (_, _) {
              final t = (_controller.value + i / 3) % 1.0;
              final scale = 0.6 + 0.4 * (1 - (t - 0.5).abs() * 2).clamp(0.0, 1.0);
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1.5),
                child: Transform.scale(
                  scale: scale,
                  child: const CircleAvatar(
                    radius: 3,
                    backgroundColor: AppTheme.waGreen,
                  ),
                ),
              );
            },
          );
        }),
      ],
    );
  }
}
