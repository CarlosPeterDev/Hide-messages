import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// Animated cyber grid, floating colour orbs and CRT scan-lines.
///
/// The expensive line layers are painted once and cached; only the cheap orb
/// layer and an opacity value animate, which keeps the battery happy.
class CyberBackground extends StatefulWidget {
  const CyberBackground({super.key, this.animate = true});

  /// When false the background is drawn once and never animates.
  final bool animate;

  @override
  State<CyberBackground> createState() => _CyberBackgroundState();
}

class _CyberBackgroundState extends State<CyberBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(seconds: 10), value: 0.5);

  @override
  void initState() {
    super.initState();
    if (widget.animate) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(CyberBackground old) {
    super.didUpdateWidget(old);
    if (widget.animate && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.animate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  late final Animation<double> _gridPulse =
      Tween<double>(begin: 0.45, end: 1).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Neon.bgDark),
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => CustomPaint(painter: _OrbPainter(_controller.value)),
          ),
        ),
        RepaintBoundary(
          child: FadeTransition(
            opacity: _gridPulse,
            child: const CustomPaint(painter: _GridPainter()),
          ),
        ),
        const RepaintBoundary(child: CustomPaint(painter: _ScanlinePainter())),
      ],
    );
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.t);

  /// 0..1 ping-pong animation value.
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final ease = Curves.easeInOut.transform(t);
    void orb(Offset center, double radius, Color color, double phase) {
      final angle = (ease + phase) * math.pi;
      final c = center + Offset(30 * math.sin(angle), -30 * math.cos(angle));
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: c, radius: radius));
      canvas.drawCircle(c, radius, paint);
    }

    orb(const Offset(40, 20), 320, Neon.cyan.withValues(alpha: 0.10), 0);
    orb(Offset(size.width - 20, size.height - 40), 300, Neon.pink.withValues(alpha: 0.10), 0.33);
    orb(Offset(size.width / 2, size.height / 2), 220, Neon.purple.withValues(alpha: 0.08), 0.66);
  }

  @override
  bool shouldRepaint(_OrbPainter old) => old.t != t;
}

class _GridPainter extends CustomPainter {
  const _GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = Neon.cyan.withValues(alpha: 0.07)
      ..strokeWidth = 1;
    const step = 40.0;
    for (double x = 0; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = 0; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => false;
}

class _ScanlinePainter extends CustomPainter {
  const _ScanlinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final scan = Paint()
      ..color = Colors.black.withValues(alpha: 0.08)
      ..strokeWidth = 2;
    for (double y = 2; y <= size.height; y += 4) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), scan);
    }
  }

  @override
  bool shouldRepaint(_ScanlinePainter old) => false;
}
