import 'package:flutter/material.dart';

/// Count that rolls up from 0, then keeps a soft blinking glow so it stands out.
class PulseCount extends StatefulWidget {
  const PulseCount(
    this.count, {
    super.key,
    required this.color,
    this.fontSize = 22,
    this.weight = FontWeight.w900,
    this.glow = true,
  });

  final int count;
  final Color color;
  final double fontSize;
  final FontWeight weight;
  final bool glow;

  @override
  State<PulseCount> createState() => _PulseCountState();
}

class _PulseCountState extends State<PulseCount>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: widget.count.toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => AnimatedBuilder(
        animation: _c,
        builder: (_, _) {
          final t = Curves.easeInOut.transform(_c.value);
          final active = widget.count > 0;
          return Opacity(
            opacity: active ? 0.65 + 0.35 * t : 1,
            child: Text(
              '${v.round()}',
              style: TextStyle(
                fontSize: widget.fontSize,
                height: 1,
                fontWeight: widget.weight,
                color: widget.color,
                shadows: active && widget.glow
                    ? [
                        Shadow(
                          color: widget.color.withValues(alpha: 0.55 * t),
                          blurRadius: 4 + 10 * t,
                        ),
                      ]
                    : null,
              ),
            ),
          );
        },
      ),
    );
  }
}
