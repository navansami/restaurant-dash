import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/particles.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle, FontWeight, TextDirection, Shadow;

final _rnd = Random();

/// Rising, fading text such as "+$5.40" or "Out of dogs!".
class FloatingText extends PositionComponent {
  final String text;
  final Color color;
  final double fontSize;
  double _life = 0;
  static const _duration = 1.3;
  late final TextPainter _tp;

  FloatingText(this.text, Vector2 at, {this.color = const Color(0xFF2DC653), this.fontSize = 30})
      : super(position: at, priority: 1 << 20, anchor: Anchor.center);

  @override
  Future<void> onLoad() async {
    _tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          color: color,
          shadows: const [Shadow(color: Color(0xCC000000), offset: Offset(2, 3), blurRadius: 2)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  @override
  void update(double dt) {
    _life += dt;
    position.y -= 55 * dt;
    if (_life >= _duration) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final t = _life / _duration;
    final pop = t < 0.15 ? 0.6 + t / 0.15 * 0.5 : 1.1 - min(0.1, (t - 0.15));
    final alpha = t > 0.7 ? 1 - (t - 0.7) / 0.3 : 1.0;
    canvas.save();
    canvas.scale(pop);
    canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, alpha));
    _tp.paint(canvas, Offset(-_tp.width / 2, -_tp.height / 2));
    canvas.restore();
    canvas.restore();
  }
}

/// A coin that arcs from a customer up to the cash counter in the HUD.
class CoinFly extends PositionComponent {
  final Vector2 from;
  final Vector2 to;
  final double delay;
  final void Function()? onArrive;
  double _t = 0;
  static const _flight = 0.75;

  CoinFly(this.from, this.to, {this.delay = 0, this.onArrive})
      : super(position: from.clone(), priority: 1 << 20);

  @override
  void update(double dt) {
    _t += dt;
    final k = ((_t - delay) / _flight).clamp(0.0, 1.0);
    final e = k * k * (3 - 2 * k);
    final mid = (from + to) / 2 + Vector2(0, -220);
    // quadratic bezier
    position = from * ((1 - e) * (1 - e)) + mid * (2 * (1 - e) * e) + to * (e * e);
    if (k >= 1) {
      onArrive?.call();
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    if (_t < delay) return;
    final squash = 0.55 + 0.45 * cos(_t * 14).abs();
    canvas.save();
    canvas.scale(squash, 1);
    canvas.drawCircle(Offset.zero, 13, Paint()..color = const Color(0xFFFFC300));
    canvas.drawCircle(
        Offset.zero,
        13,
        Paint()
          ..color = const Color(0xFFB8860B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
    canvas.drawCircle(const Offset(-4, -4), 4, Paint()..color = const Color(0xAAFFFFFF));
    canvas.restore();
  }
}

/// Burst of confetti / sparks.
ParticleSystemComponent burst(Vector2 at, List<Color> colors, {int count = 18, double speed = 260, double gravity = 520}) {
  return ParticleSystemComponent(
    position: at,
    priority: 1 << 19,
    particle: Particle.generate(
      count: count,
      lifespan: 0.9,
      generator: (i) {
        final a = _rnd.nextDouble() * pi * 2;
        final v = Vector2(cos(a), sin(a) - 0.8) * (speed * (0.4 + _rnd.nextDouble() * 0.6));
        final color = colors[i % colors.length];
        final size = 3.0 + _rnd.nextDouble() * 5;
        return AcceleratedParticle(
          speed: v,
          acceleration: Vector2(0, gravity),
          child: ComputedParticle(
            renderer: (canvas, p) {
              final paint = Paint()..color = color.withValues(alpha: 1 - p.progress);
              canvas.save();
              canvas.rotate(p.progress * 8);
              canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: size * 1.6, height: size), paint);
              canvas.restore();
            },
          ),
        );
      },
    ),
  );
}

/// Rising puffs of smoke or steam.
ParticleSystemComponent puff(Vector2 at, {Color color = const Color(0xFFEEEEEE), int count = 8, double size = 10}) {
  return ParticleSystemComponent(
    position: at,
    priority: 1 << 19,
    particle: Particle.generate(
      count: count,
      lifespan: 1.1,
      generator: (i) {
        final drift = Vector2((_rnd.nextDouble() - 0.5) * 50, -60 - _rnd.nextDouble() * 50);
        return MovingParticle(
          from: Vector2((_rnd.nextDouble() - 0.5) * 30, 0),
          to: drift,
          child: ComputedParticle(
            renderer: (canvas, p) {
              canvas.drawCircle(
                Offset.zero,
                size * (0.6 + p.progress),
                Paint()..color = color.withValues(alpha: 0.6 * (1 - p.progress)),
              );
            },
          ),
        );
      },
    ),
  );
}
