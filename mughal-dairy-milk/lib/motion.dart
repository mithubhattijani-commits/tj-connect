import 'package:flutter/material.dart';

/// Saari app ki shared motion: card/box screen par aate hi halka
/// fade + upar slide. Rebuild par dobara nahi chalti (state rehta hai),
/// tab/date badalne par page dobara banta hai to phir chalti hai.
class MotionIn extends StatefulWidget {
  const MotionIn({super.key, required this.child, this.index = 0});

  final Widget child;

  /// Stagger ke liye: jitna bara index, utni dair se aayega (cap laga hai).
  final int index;

  @override
  State<MotionIn> createState() => _MotionInState();
}

class _MotionInState extends State<MotionIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutCubic,
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.06),
    end: Offset.zero,
  ).animate(_fade);

  @override
  void initState() {
    super.initState();
    final delay = Duration(milliseconds: 45 * widget.index.clamp(0, 8));
    if (delay == Duration.zero) {
      _c.forward();
    } else {
      Future.delayed(delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _fade,
    child: SlideTransition(position: _slide, child: widget.child),
  );
}

/// Paisay/kg ki value badle to purani upar jaaye, nayi neeche se aaye.
class AnimatedValue extends StatelessWidget {
  const AnimatedValue(this.value, {super.key, required this.style});

  final String value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 320),
    switchInCurve: Curves.easeOutCubic,
    switchOutCurve: Curves.easeInCubic,
    transitionBuilder: (child, anim) => FadeTransition(
      opacity: anim,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.35),
          end: Offset.zero,
        ).animate(anim),
        child: child,
      ),
    ),
    child: Text(value, key: ValueKey(value), maxLines: 1, style: style),
  );
}
