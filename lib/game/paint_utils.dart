import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/painting.dart' show HSLColor, TextPainter, TextSpan, TextStyle, FontWeight, TextDirection;

import '../data/hotdog_content.dart';

/// Screen position of the world-space origin of the isometric floor.
const isoOrigin = Offset(760, 470);

/// Converts isometric floor coordinates (u to the lower-right, v to the
/// lower-left, h straight up) to screen coordinates (2:1 dimetric).
Offset iso(double u, double v, [double h = 0]) =>
    Offset(isoOrigin.dx + u - v, isoOrigin.dy + (u + v) * 0.5 - h);

/// Draw order for something standing at (u, v): further forward = higher.
/// Draw order for something whose feet are at world height [y].
int depthAtY(double y) => ((y - 470) * 20).round();

int depthOf(double u, double v) => ((u + v) * 10).round();

Color shade(Color c, double amount) {
  final hsl = HSLColor.fromColor(c);
  return hsl.withLightness((hsl.lightness + amount).clamp(0.0, 1.0)).toColor();
}

Paint fill(Color c) => Paint()..color = c;

Path poly(List<Offset> pts) => Path()..addPolygon(pts, true);

/// A 3D box on the isometric floor with lit top, mid-tone left and shaded
/// right faces, plus a soft outline.
void drawIsoBox(Canvas canvas,
    {required double u0,
    required double u1,
    required double v0,
    required double v1,
    double h0 = 0,
    required double h1,
    required Color color,
    Color? top,
    bool outline = true}) {
  final left = poly([iso(u0, v1, h0), iso(u1, v1, h0), iso(u1, v1, h1), iso(u0, v1, h1)]);
  final right = poly([iso(u1, v0, h0), iso(u1, v1, h0), iso(u1, v1, h1), iso(u1, v0, h1)]);
  final topFace = poly([iso(u0, v0, h1), iso(u1, v0, h1), iso(u1, v1, h1), iso(u0, v1, h1)]);
  canvas.drawPath(left, fill(color));
  canvas.drawPath(right, fill(shade(color, -0.14)));
  canvas.drawPath(topFace, fill(top ?? shade(color, 0.12)));
  if (outline) {
    final o = Paint()
      ..color = shade(color, -0.35).withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(left, o);
    canvas.drawPath(right, o);
    canvas.drawPath(topFace, o);
  }
}

/// Soft drop shadow on the floor beneath a box.
void drawIsoShadow(Canvas canvas, double u0, double u1, double v0, double v1, {double spread = 18}) {
  final p = poly([
    iso(u0 - spread, v0, 0),
    iso(u1 + spread, v0, 0),
    iso(u1 + spread, v1 + spread * 2, 0),
    iso(u0 - spread, v1 + spread * 2, 0),
  ]);
  canvas.drawPath(
      p,
      Paint()
        ..color = const Color(0x33000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
}

void drawShadowEllipse(Canvas canvas, Offset c, double w, {double alpha = 0.25}) {
  canvas.drawOval(
      Rect.fromCenter(center: c, width: w, height: w * 0.4),
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, alpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
}

/// Caches laid-out text so per-frame labels stay cheap.
class TextPainterCache {
  static final _cache = <String, TextPainter>{};

  static TextPainter get(String text, double size, Color color) {
    final key = '$text|$size|${color.toARGB32()}';
    return _cache.putIfAbsent(
        key,
        () => TextPainter(
              text: TextSpan(text: text, style: TextStyle(fontSize: size, color: color, fontWeight: FontWeight.w800)),
              textDirection: TextDirection.ltr,
            )..layout());
  }
}

/// Draws text skewed onto the front-left face of an isometric box.
void drawIsoFaceText(Canvas canvas, String text, Offset start, double size, Color color, {double maxWidth = 400}) {
  final tp = TextPainter(
    text: TextSpan(
        text: text,
        style: TextStyle(fontSize: size, color: color, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
    textDirection: TextDirection.ltr,
  )..layout();
  canvas.save();
  canvas.translate(start.dx, start.dy);
  canvas.transform(Float64List.fromList([1, 0.5, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]));
  if (tp.width > maxWidth) canvas.scale(maxWidth / tp.width); // shrink to fit on one line
  tp.paint(canvas, Offset(0, -tp.height / 2));
  canvas.restore();
}

// ---------------------------------------------------------------- food ----

const _bun = Color(0xFFF2B266);
const _bunDark = Color(0xFFD48A3A);
const _mustard = Color(0xFFFFD60A);
const _ketchup = Color(0xFFE63946);

Color sausageColor(double cooked) {
  // raw pink -> grilled brown
  return Color.lerp(const Color(0xFFF4A3A8), const Color(0xFFB5441B), cooked.clamp(0, 1))!;
}

void _capsule(Canvas c, Offset center, double w, double h, Color color, {double angle = 0}) {
  c.save();
  c.translate(center.dx, center.dy);
  c.rotate(angle);
  final r = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: w, height: h), Radius.circular(h / 2));
  c.drawRRect(r, fill(color));
  c.drawRRect(
      r,
      Paint()
        ..color = shade(color, -0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2);
  // highlight
  c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(-w / 2 + h * 0.4, -h / 2 + 2, w - h * 0.8, h * 0.22), Radius.circular(h)),
      fill(const Color(0x55FFFFFF)));
  c.restore();
}

/// Painted item images, set when a level's art loads (empty = draw in code).
Map<Item, Image> itemArt = const {};

/// Draws a menu item centered at [p]. [s] = 1 is about 64px wide.
void drawItem(Canvas c, Item item, Offset p, {double s = 1}) {
  final img = itemArt[item];
  if (img != null) {
    final box = (item == Item.soda ? 62 : 76) * s;
    final k = box / (img.width > img.height ? img.width : img.height);
    c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromCenter(center: p, width: img.width * k, height: img.height * k), Paint()..filterQuality = FilterQuality.medium);
    return;
  }
  c.save();
  c.translate(p.dx, p.dy);
  c.scale(s);
  switch (item) {
    case Item.hotdog:
    case Item.chiliDog:
      _capsule(c, const Offset(0, 6), 60, 20, _bunDark);
      _capsule(c, const Offset(0, 2), 58, 18, _bun);
      _capsule(c, const Offset(0, -2), 66, 13, sausageColor(1));
      if (item == Item.hotdog) {
        final m = Path()..moveTo(-24, -3);
        for (var i = 0; i < 8; i++) {
          m.lineTo(-24 + (i + 1) * 6.0, i.isEven ? -7 : 1);
        }
        c.drawPath(
            m,
            Paint()
              ..color = _mustard
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..strokeCap = StrokeCap.round);
      } else {
        final chili = fill(const Color(0xFF8E2C15));
        for (var i = 0; i < 7; i++) {
          c.drawCircle(Offset(-21 + i * 7.0, -6 + (i.isEven ? 0 : 2)), 5.5, chili);
        }
        final cheese = fill(const Color(0xFFFFB703));
        for (var i = 0; i < 5; i++) {
          c.drawRect(Rect.fromLTWH(-18 + i * 9.0, -11 + (i % 2) * 3.0, 4, 2.5), cheese);
        }
        final onion = fill(const Color(0xFFF1FAEE));
        c.drawCircle(const Offset(-8, -10), 1.8, onion);
        c.drawCircle(const Offset(10, -9), 1.8, onion);
      }
    case Item.soda:
      final cup = poly([const Offset(-14, -16), const Offset(14, -16), const Offset(10, 22), const Offset(-10, 22)]);
      c.drawPath(cup, fill(_ketchup));
      c.drawPath(
          cup,
          Paint()
            ..color = shade(_ketchup, -0.3)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
      c.drawRect(const Rect.fromLTWH(-13, -2, 25, 7), fill(const Color(0xFFFFFFFF)));
      c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-16, -21, 32, 6), const Radius.circular(3)),
          fill(const Color(0xFFF1F1F1)));
      c.drawLine(
          const Offset(4, -21),
          const Offset(10, -36),
          Paint()
            ..color = const Color(0xFF2EC4B6)
            ..strokeWidth = 4
            ..strokeCap = StrokeCap.round);
  }
  c.restore();
}

// ----------------------------------------------------------- characters ----

class PersonLook {
  final Color skin;
  final Color shirt;
  final Color pants;
  final Color hair;
  final int hairStyle; // 0 short, 1 long, 2 bun, 3 bald, 4 cap
  final double scale;

  const PersonLook(this.skin, this.shirt, this.pants, this.hair, this.hairStyle, [this.scale = 1]);

  static const _skins = [
    Color(0xFFFFDBAC), Color(0xFFF1C27D), Color(0xFFE0AC69), Color(0xFFC68642), Color(0xFF8D5524), Color(0xFF5C3A21),
  ];
  static const _shirts = [
    Color(0xFF3A86FF), Color(0xFFFF006E), Color(0xFF8338EC), Color(0xFFFB5607), Color(0xFF06D6A0),
    Color(0xFFFFBE0B), Color(0xFF118AB2), Color(0xFFEF476F), Color(0xFF7BDFF2), Color(0xFF9B5DE5),
  ];
  static const _pants = [Color(0xFF264653), Color(0xFF3D405B), Color(0xFF6D597A), Color(0xFF2B2D42), Color(0xFF8D6346)];
  static const _hairs = [
    Color(0xFF2B1B17), Color(0xFF5A3825), Color(0xFFA0522D), Color(0xFFE6BE8A), Color(0xFFB7410E), Color(0xFF9E9E9E),
  ];

  factory PersonLook.random(Random r) => PersonLook(
        _skins[r.nextInt(_skins.length)],
        _shirts[r.nextInt(_shirts.length)],
        _pants[r.nextInt(_pants.length)],
        _hairs[r.nextInt(_hairs.length)],
        r.nextInt(5),
        0.92 + r.nextDouble() * 0.16,
      );
}

enum Mood { happy, neutral, worried, angry }

/// Draws a chunky cartoon person whose feet are at [feet].
void drawPerson(Canvas c, Offset feet, PersonLook look,
    {double walk = 0, Mood mood = Mood.neutral, bool chef = false, bool apron = false, double bob = 0}) {
  final s = look.scale;
  drawShadowEllipse(c, feet, 56 * s);
  c.save();
  c.translate(feet.dx, feet.dy + bob);
  c.scale(s);
  final swing = sin(walk) * 7;
  final legPaint = fill(look.pants);
  final shoe = fill(const Color(0xFF222222));
  // legs
  for (final side in [-1, 1]) {
    final dx = side * 9.0 + (side == -1 ? swing : -swing);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(dx - 7, -52, 14, 48), const Radius.circular(6)), legPaint);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(dx - 9, -8, 19, 9), const Radius.circular(4)), shoe);
  }
  // torso
  final shirtColor = chef ? const Color(0xFFFDFDFD) : look.shirt;
  final torso = RRect.fromRectAndRadius(const Rect.fromLTWH(-25, -112, 50, 64), const Radius.circular(18));
  c.drawRRect(torso, fill(shirtColor));
  c.drawRRect(
      torso,
      Paint()
        ..color = shade(shirtColor, -0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5);
  if (chef || apron) {
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-17, -92, 34, 44), const Radius.circular(8)),
        fill(apron && !chef ? const Color(0xFFE63946) : const Color(0xFFE9ECEF)));
    if (chef) {
      for (final y in [-100.0, -86.0]) {
        c.drawCircle(Offset(-7, y), 2.5, fill(const Color(0xFF555555)));
        c.drawCircle(Offset(7, y), 2.5, fill(const Color(0xFF555555)));
      }
    }
  }
  // arms
  final armSwing = -swing * 0.6;
  for (final side in [-1, 1]) {
    c.save();
    c.translate(side * 25.0, -104);
    c.rotate(side * 0.18 + (side == -1 ? armSwing : -armSwing) * 0.04);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-6, 0, 12, 44), const Radius.circular(6)),
        fill(shade(shirtColor, -0.06)));
    c.drawCircle(const Offset(0, 46), 7, fill(look.skin));
    c.restore();
  }
  // head
  const head = Offset(0, -136);
  if (look.hairStyle == 1 && !chef) {
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: head + const Offset(0, 8), width: 50, height: 52),
        const Radius.circular(20)), fill(look.hair));
  }
  c.drawCircle(head, 23, fill(look.skin));
  c.drawCircle(
      head,
      23,
      Paint()
        ..color = shade(look.skin, -0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2);
  // hair
  if (!chef) {
    switch (look.hairStyle) {
      case 0:
      case 1:
        c.drawArc(Rect.fromCircle(center: head, radius: 24), pi * 1.05, pi * 0.9, true, fill(look.hair));
      case 2:
        c.drawArc(Rect.fromCircle(center: head, radius: 24), pi * 1.1, pi * 0.8, true, fill(look.hair));
        c.drawCircle(head + const Offset(0, -26), 11, fill(look.hair));
      case 4:
        c.drawArc(Rect.fromCircle(center: head + const Offset(0, -2), radius: 25), pi, pi, true, fill(look.shirt));
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(-4, -142, 34, 7), const Radius.circular(4)),
            fill(shade(look.shirt, -0.15)));
      default:
        break;
    }
  } else {
    // chef toque
    final hat = fill(const Color(0xFFFFFFFF));
    final edge = Paint()
      ..color = const Color(0xFFCED4DA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    c.drawRect(const Rect.fromLTWH(-18, -172, 36, 18), hat);
    for (final o in [const Offset(-14, -178), const Offset(0, -186), const Offset(14, -178)]) {
      c.drawCircle(o, 14, hat);
      c.drawCircle(o, 14, edge);
    }
    c.drawRect(const Rect.fromLTWH(-18, -172, 36, 18), edge);
  }
  // face
  final eye = fill(const Color(0xFF1B1B1B));
  final eyeY = mood == Mood.angry ? -137.0 : -138.0;
  c.drawCircle(Offset(-8, eyeY), 3, eye);
  c.drawCircle(Offset(8, eyeY), 3, eye);
  final mouth = Paint()
    ..color = const Color(0xFF6B2D2D)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5
    ..strokeCap = StrokeCap.round;
  switch (mood) {
    case Mood.happy:
      c.drawArc(Rect.fromCenter(center: const Offset(0, -128), width: 16, height: 12), 0.2, pi - 0.4, false, mouth);
      c.drawCircle(const Offset(-14, -129), 4, fill(const Color(0x55FF6B6B)));
      c.drawCircle(const Offset(14, -129), 4, fill(const Color(0x55FF6B6B)));
    case Mood.neutral:
      c.drawLine(const Offset(-5, -125), const Offset(5, -125), mouth);
    case Mood.worried:
      c.drawArc(Rect.fromCenter(center: const Offset(0, -122), width: 12, height: 8), pi + 0.3, pi - 0.6, false, mouth);
    case Mood.angry:
      c.drawArc(Rect.fromCenter(center: const Offset(0, -120), width: 16, height: 12), pi + 0.2, pi - 0.4, false, mouth);
      final brow = Paint()
        ..color = const Color(0xFF1B1B1B)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      c.drawLine(const Offset(-13, -147), const Offset(-4, -143), brow);
      c.drawLine(const Offset(13, -147), const Offset(4, -143), brow);
      c.drawCircle(head, 23, fill(const Color(0x30FF0000)));
  }
  c.restore();
}

/// Round progress ring (cooking timers, patience).
void drawRing(Canvas c, Offset center, double r, double t, Color color, {double width = 6}) {
  c.drawCircle(
      center,
      r,
      Paint()
        ..color = const Color(0x66000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width + 2);
  c.drawArc(
      Rect.fromCircle(center: center, radius: r),
      -pi / 2,
      2 * pi * t.clamp(0, 1),
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round);
}
