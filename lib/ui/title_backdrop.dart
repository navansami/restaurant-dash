import 'dart:math';

import 'package:flutter/material.dart';

/// Animated background for the title and sign-in screens: a warm dusk
/// gradient, slowly turning light rays, soft drifting glow particles and a
/// vignette. When key art exists ([image]), it is shown under the lighting.
class TitleBackdrop extends StatefulWidget {
  final Widget child;
  final ImageProvider? image;
  const TitleBackdrop({super.key, required this.child, this.image});

  @override
  State<TitleBackdrop> createState() => _TitleBackdropState();
}

class _TitleBackdropState extends State<TitleBackdrop> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(seconds: 60))
    ..repeat();

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.expand, children: [
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1B0B3A), Color(0xFF5A189A), Color(0xFFC0306A), Color(0xFFFF7B39)],
            stops: [0, 0.45, 0.78, 1],
          ),
        ),
      ),
      if (widget.image != null) Image(image: widget.image!, fit: BoxFit.cover),
      RepaintBoundary(
        child: AnimatedBuilder(
          animation: _anim,
          builder: (_, _) => CustomPaint(painter: _LightPainter(_anim.value, hasArt: widget.image != null)),
        ),
      ),
      widget.child,
    ]);
  }
}

class _LightPainter extends CustomPainter {
  final double t; // 0..1 over a minute
  final bool hasArt;
  _LightPainter(this.t, {required this.hasArt});

  static final _motes = List.generate(46, (i) {
    final r = Random(i * 7919 + 3);
    return (r.nextDouble(), r.nextDouble(), 2 + r.nextDouble() * 7, 0.5 + r.nextDouble(), r.nextDouble());
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.34);
    final radius = size.longestSide;

    // Light rays turning slowly behind the logo.
    if (!hasArt) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(t * 2 * pi);
      const rays = 18;
      final ray = Paint()
        ..shader = RadialGradient(colors: [const Color(0x33FFE6A7), const Color(0x00FFE6A7)])
            .createShader(Rect.fromCircle(center: Offset.zero, radius: radius * 0.75));
      for (var i = 0; i < rays; i++) {
        final a = i * 2 * pi / rays;
        final path = Path()
          ..moveTo(0, 0)
          ..lineTo(cos(a - 0.07) * radius, sin(a - 0.07) * radius)
          ..lineTo(cos(a + 0.07) * radius, sin(a + 0.07) * radius)
          ..close();
        canvas.drawPath(path, ray);
      }
      canvas.restore();
    }

    // Warm glow behind the logo.
    canvas.drawCircle(
      center,
      size.height * 0.55,
      Paint()
        ..shader = RadialGradient(colors: const [Color(0x55FFC857), Color(0x00FFC857)])
            .createShader(Rect.fromCircle(center: center, radius: size.height * 0.55)),
    );

    // Soft glowing motes drifting upward.
    for (final (x, y0, s, speed, phase) in _motes) {
      final y = (y0 - t * 6 * speed) % 1.0;
      final px = x * size.width + sin((t * 20 + phase) * 2 * pi) * 18;
      final py = y * size.height;
      final fade = sin(y * pi); // fade in/out at edges
      final paint = Paint()
        ..color = const Color(0xFFFFE6A7).withValues(alpha: 0.10 + 0.35 * fade)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.9);
      canvas.drawCircle(Offset(px, py), s, paint);
    }

    // Vignette.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          radius: 0.9,
          colors: const [Color(0x00000000), Color(0x88000000)],
          stops: const [0.55, 1],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_LightPainter old) => old.t != t;
}

/// Frosted-glass card used for the sign-in and name panels.
class GlassCard extends StatelessWidget {
  final Widget child;
  final double width;
  const GlassCard({super.key, required this.child, this.width = 700});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.fromLTRB(36, 30, 36, 30),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xF2FFFFFF), Color(0xEEFFF4E6)],
        ),
        borderRadius: BorderRadius.circular(36),
        border: Border.all(color: const Color(0xFFFFD60A), width: 4),
        boxShadow: const [
          BoxShadow(color: Color(0x66000000), offset: Offset(0, 18), blurRadius: 40),
          BoxShadow(color: Color(0x55FFB703), blurRadius: 60, spreadRadius: 4),
        ],
      ),
      child: child,
    );
  }
}
