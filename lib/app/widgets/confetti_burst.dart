import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A single, short confetti shower drawn over [child]. No package, no
/// pointer interception, and skipped when the system asks for reduced
/// motion.
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({
    super.key,
    required this.child,
    this.particleCount = 42,
    this.duration = const Duration(milliseconds: 1800),
  });

  final Widget child;
  final int particleCount;
  final Duration duration;

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    // Fixed seed: deterministic in tests, still looks random to the eye.
    final random = math.Random(7);
    _particles = List.generate(widget.particleCount, (_) => _Particle(random));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (!_controller.isAnimating && _controller.value == 0) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = [
      scheme.primary,
      scheme.tertiary,
      scheme.secondary,
      const Color(0xFFFFC107),
      const Color(0xFFEF5350),
    ];
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => _controller.isCompleted
                  ? const SizedBox.shrink()
                  : CustomPaint(
                      painter: _ConfettiPainter(
                        particles: _particles,
                        progress: _controller.value,
                        colors: colors,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Particle {
  _Particle(math.Random random)
    : x = random.nextDouble(),
      delay = random.nextDouble() * 0.25,
      speed = 0.7 + random.nextDouble() * 0.6,
      drift = (random.nextDouble() - 0.5) * 0.25,
      spin = (random.nextDouble() - 0.5) * 14,
      size = 6 + random.nextDouble() * 6,
      colorIndex = random.nextInt(1 << 16);

  final double x;
  final double delay;
  final double speed;
  final double drift;
  final double spin;
  final double size;
  final int colorIndex;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({
    required this.particles,
    required this.progress,
    required this.colors,
  });

  final List<_Particle> particles;
  final double progress;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in particles) {
      final t = ((progress - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (t <= 0) continue;
      // Falls from just above the top, accelerating, and fades at the end.
      final dy = -0.1 + t * t * p.speed * 1.2;
      final dx = p.x + p.drift * t + math.sin(t * 6 + p.x * 10) * 0.02;
      final opacity = t < 0.8 ? 1.0 : (1 - (t - 0.8) / 0.2);
      paint.color = colors[p.colorIndex % colors.length].withValues(
        alpha: opacity,
      );
      canvas
        ..save()
        ..translate(dx * size.width, dy * size.height)
        ..rotate(p.spin * t)
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.size,
              height: p.size * 0.55,
            ),
            const Radius.circular(1.5),
          ),
          paint,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
