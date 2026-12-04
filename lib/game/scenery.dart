import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';

import '../app_config.dart';
import '../data/levels.dart';
import 'paint_utils.dart';

/// Sky, sun, drifting clouds and two skyline layers that sway at different
/// speeds for a gentle parallax depth effect.
class Backdrop extends Component {
  /// Horizontal extent of the sky, wide enough for 2.4:1 screens.
  static const _skyL = kWorldW / 2 - 1150, _skyR = kWorldW / 2 + 1150;

  final LevelTheme theme;
  double _t = 0;
  final _rnd = Random(3);
  late final List<_Cloud> _clouds;
  late final List<Rect> _farTowers;
  late final List<Rect> _nearTowers;

  Backdrop(this.theme) : super(priority: -1000000);

  @override
  Future<void> onLoad() async {
    _clouds = List.generate(
        7,
        (i) => _Cloud(_skyL + _rnd.nextDouble() * (_skyR - _skyL), 30 + _rnd.nextDouble() * 170, 0.6 + _rnd.nextDouble() * 0.8,
            8 + _rnd.nextDouble() * 18));
    _farTowers = _towers(Random(11), 60, 230, 30);
    _nearTowers = _towers(Random(12), 90, 160, 60);
  }

  List<Rect> _towers(Random r, double minH, double maxH, double baseY) {
    final out = <Rect>[];
    var x = _skyL - 80;
    while (x < _skyR + 80) {
      final w = 50 + r.nextDouble() * 70;
      final h = minH + r.nextDouble() * (maxH - minH);
      out.add(Rect.fromLTWH(x, 330 - h + baseY - 30, w, h + 60));
      x += w + r.nextDouble() * 12;
    }
    return out;
  }

  @override
  void update(double dt) {
    _t += dt;
    for (final c in _clouds) {
      c.x += c.speed * dt;
      if (c.x > _skyR + 200) c.x = _skyL - 200;
    }
  }

  @override
  void render(Canvas canvas) {
    final sky = Rect.fromLTRB(_skyL, -300, _skyR, 420);
    canvas.drawRect(
        sky,
        Paint()
          ..shader = Gradient.linear(const Offset(0, -300), const Offset(0, 420), [theme.skyTop, theme.skyBottom]));
    // sun with soft glow
    const sun = Offset(240, 95);
    canvas.drawCircle(sun, 120, Paint()..color = const Color(0x22FFF59D));
    canvas.drawCircle(sun, 80, Paint()..color = const Color(0x44FFF59D));
    canvas.drawCircle(sun, 50, Paint()..color = const Color(0xFFFFEE58));
    for (final c in _clouds) {
      _drawCloud(canvas, Offset(c.x, c.y), c.scale);
    }
    // parallax skyline: far layer moves least
    final farShift = sin(_t * 0.12) * 10;
    final nearShift = sin(_t * 0.12) * 24;
    final far = Paint()..color = shade(theme.skyline, 0.18);
    for (final r in _farTowers) {
      canvas.drawRect(r.shift(Offset(farShift, 0)), far);
    }
    final near = Paint()..color = theme.skyline;
    final win = Paint()..color = const Color(0x55FFFFFF);
    for (final r in _nearTowers) {
      final rr = r.shift(Offset(nearShift, 0));
      canvas.drawRect(rr, near);
      for (var y = rr.top + 12; y < rr.bottom - 20; y += 22) {
        for (var x = rr.left + 8; x < rr.right - 10; x += 16) {
          canvas.drawRect(Rect.fromLTWH(x, y, 7, 10), win);
        }
      }
    }
  }

  void _drawCloud(Canvas canvas, Offset o, double s) {
    final p = Paint()..color = const Color(0xF2FFFFFF);
    canvas.drawCircle(o + Offset(0, 8) * s, 26 * s, p);
    canvas.drawCircle(o + Offset(30, -6) * s, 34 * s, p);
    canvas.drawCircle(o + Offset(64, 6) * s, 26 * s, p);
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(o.dx - 10 * s, o.dy + 4 * s, 90 * s, 30 * s), Radius.circular(15 * s)),
        p);
  }
}

class _Cloud {
  double x;
  final double y;
  final double scale;
  final double speed;
  _Cloud(this.x, this.y, this.scale, this.speed);
}

/// The isometric plaza, road and lawn. Static, so it's recorded once into a
/// Picture and replayed every frame.
class Ground extends Component {
  final LevelTheme theme;
  late final Picture _picture;

  Ground(this.theme) : super(priority: -900000);

  @override
  Future<void> onLoad() async {
    final rec = PictureRecorder();
    final c = Canvas(rec);
    // park lawn behind the plaza
    c.drawPath(
        poly([iso(-2000, -2000), iso(2000, -2000), iso(2000, 2000), iso(-2000, 2000)]),
        Paint()..color = const Color(0xFF8BD17C));
    // grassy mounds on the horizon
    final hill = Paint()..color = const Color(0xFF6CC069);
    for (var i = 0; i < 22; i++) {
      c.drawCircle(Offset(-560 + i * 120.0, 390 - (i % 3) * 14), 90, hill);
    }
    // plaza tiles
    const step = 75.0;
    for (var u = -560.0; u < 900; u += step) {
      for (var v = -330.0; v < 420; v += step) {
        final even = ((u / step).round() + (v / step).round()).isEven;
        final tile = poly([iso(u, v), iso(u + step, v), iso(u + step, v + step), iso(u, v + step)]);
        c.drawPath(tile, Paint()..color = even ? theme.ground : theme.groundAlt);
      }
    }
    final grout = Paint()
      ..color = shade(theme.groundAlt, -0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var u = -560.0; u <= 900; u += step) {
      c.drawLine(iso(u, -330), iso(u, 420), grout);
    }
    for (var v = -330.0; v <= 420; v += step) {
      c.drawLine(iso(-560, v), iso(900, v), grout);
    }
    // hedge edge on the left of the plaza
    drawIsoBox(c, u0: -620, u1: -570, v0: -330, v1: 420, h1: 34, color: const Color(0xFF4CAF50));
    // curb + road + lane markings + far lawn strip
    drawIsoBox(c, u0: -2000, u1: 2000, v0: 420, v1: 440, h1: 6, color: const Color(0xFFCFD8DC), outline: false);
    c.drawPath(poly([iso(-2000, 440), iso(2000, 440), iso(2000, 620), iso(-2000, 620)]),
        Paint()..color = const Color(0xFF555B6E));
    final lane = Paint()..color = const Color(0xFFFFD166);
    for (var u = -2000.0; u < 2000; u += 120) {
      c.drawPath(poly([iso(u, 527), iso(u + 60, 527), iso(u + 60, 533), iso(u, 533)]), lane);
    }
    // crosswalk
    final zebra = Paint()..color = const Color(0xEEFFFFFF);
    for (var v = 450.0; v < 610; v += 26) {
      c.drawPath(poly([iso(-330, v), iso(-250, v), iso(-250, v + 14), iso(-330, v + 14)]), zebra);
    }
    drawIsoBox(c, u0: -2000, u1: 2000, v0: 620, v1: 640, h1: 6, color: const Color(0xFFCFD8DC), outline: false);
    _picture = rec.endRecording();
  }

  @override
  void render(Canvas canvas) => canvas.drawPicture(_picture);
}

/// A row of colorful shopfronts along the back of the plaza.
class Shopfront extends Component {
  final double u0;
  final double width;
  final double height;
  final Color color;
  final Color awning;
  Shopfront(this.u0, this.width, this.height, this.color, this.awning)
      : super(priority: depthOf(u0 + width / 2, -380));

  static const v0 = -420.0, v1 = -340.0;

  @override
  void render(Canvas c) {
    final u1 = u0 + width;
    drawIsoBox(c, u0: u0, u1: u1, v0: v0, v1: v1, h1: height, color: color);
    // roof trim
    drawIsoBox(c, u0: u0 - 4, u1: u1 + 4, v0: v0 - 4, v1: v1 + 4, h0: height, h1: height + 12, color: shade(color, -0.2));
    // windows on the front face
    final glass = Paint()..color = const Color(0xFFBDE0FE);
    final frame = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    for (var row = 0; row < 2; row++) {
      final h = height - 50 - row * 70;
      if (h < 110) continue;
      for (var u = u0 + 25; u < u1 - 45; u += 60) {
        final w = poly([iso(u, v1, h), iso(u + 34, v1, h), iso(u + 34, v1, h - 40), iso(u, v1, h - 40)]);
        c.drawPath(w, glass);
        c.drawPath(w, frame);
      }
    }
    // door + display window
    final door = poly([iso(u0 + 20, v1), iso(u0 + 60, v1), iso(u0 + 60, v1, 70), iso(u0 + 20, v1, 70)]);
    c.drawPath(door, fill(shade(color, -0.3)));
    final shop = poly([iso(u0 + 80, v1, 15), iso(u1 - 20, v1, 15), iso(u1 - 20, v1, 70), iso(u0 + 80, v1, 70)]);
    c.drawPath(shop, glass);
    c.drawPath(shop, frame);
    // striped awning
    final n = (width / 30).floor();
    for (var i = 0; i < n; i++) {
      final a = u0 + i * width / n;
      final b = u0 + (i + 1) * width / n;
      final stripe = poly([iso(a, v1, 92), iso(b, v1, 92), iso(b, v1 + 34, 70), iso(a, v1 + 34, 70)]);
      c.drawPath(stripe, fill(i.isEven ? awning : const Color(0xFFFFFFFF)));
    }
  }
}

class Tree extends Component {
  final double u, v, size;
  Tree(this.u, this.v, [this.size = 1]) : super(priority: depthOf(u, v));

  @override
  void render(Canvas c) {
    final base = iso(u, v);
    drawShadowEllipse(c, base + const Offset(0, 4), 110 * size, alpha: 0.2);
    drawIsoBox(c, u0: u - 26, u1: u + 26, v0: v - 26, v1: v + 26, h1: 26, color: const Color(0xFFB5838D));
    c.drawRect(Rect.fromCenter(center: base + Offset(0, -70 * size), width: 14 * size, height: 90 * size),
        fill(const Color(0xFF7F5539)));
    final leaf = [const Color(0xFF2D6A4F), const Color(0xFF40916C), const Color(0xFF52B788), const Color(0xFF74C69D)];
    final blobs = [
      [0.0, -150.0, 48.0], [-34.0, -126.0, 36.0], [34.0, -126.0, 36.0], [-14.0, -180.0, 32.0], [18.0, -172.0, 30.0],
    ];
    for (var i = 0; i < blobs.length; i++) {
      final b = blobs[i];
      c.drawCircle(base + Offset(b[0], b[1]) * size, b[2] * size, fill(leaf[i % leaf.length]));
    }
    c.drawCircle(base + Offset(-12, -166) * size, 10 * size, fill(const Color(0x55FFFFFF)));
  }
}

class Lamp extends Component {
  final double u, v;
  double _t = 0;
  Lamp(this.u, this.v) : super(priority: depthOf(u, v));

  @override
  void update(double dt) => _t += dt;

  @override
  void render(Canvas c) {
    final b = iso(u, v);
    drawShadowEllipse(c, b, 40);
    c.drawRect(Rect.fromLTWH(b.dx - 4, b.dy - 190, 8, 190), fill(const Color(0xFF2B2D42)));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(b.dx - 14, b.dy - 224, 28, 36), const Radius.circular(8)),
        fill(const Color(0xFF2B2D42)));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(b.dx - 9, b.dy - 219, 18, 26), const Radius.circular(5)),
        fill(const Color(0xFFFFF3B0)));
    c.drawCircle(b + const Offset(0, -206), 30 + sin(_t * 2) * 2, fill(const Color(0x22FFF3B0)));
    // hanging flower basket
    c.drawCircle(b + const Offset(16, -150), 12, fill(const Color(0xFF52B788)));
    c.drawCircle(b + const Offset(12, -154), 4, fill(const Color(0xFFFF4D6D)));
    c.drawCircle(b + const Offset(20, -148), 4, fill(const Color(0xFFFFBE0B)));
  }
}

class Planter extends Component {
  final double u, v;
  final Color flower;
  Planter(this.u, this.v, this.flower) : super(priority: depthOf(u, v));

  @override
  void render(Canvas c) {
    drawIsoShadow(c, u - 40, u + 40, v - 22, v + 22, spread: 6);
    drawIsoBox(c, u0: u - 40, u1: u + 40, v0: v - 22, v1: v + 22, h1: 34, color: const Color(0xFFE76F51));
    final top = iso(u, v, 34);
    for (var i = 0; i < 9; i++) {
      final o = top + Offset((i - 4) * 9.0, -6 - (i % 3) * 7.0 + (i - 4).abs() * 2);
      c.drawCircle(o + const Offset(0, 8), 9, fill(const Color(0xFF40916C)));
      c.drawCircle(o, 6, fill(i.isEven ? flower : const Color(0xFFFFFFFF)));
      c.drawCircle(o, 2, fill(const Color(0xFFFFD60A)));
    }
  }
}

class Bench extends Component {
  final double u, v;
  Bench(this.u, this.v) : super(priority: depthOf(u, v));

  @override
  void render(Canvas c) {
    drawIsoShadow(c, u - 60, u + 60, v - 18, v + 18, spread: 6);
    for (final du in [-50.0, 44.0]) {
      drawIsoBox(c, u0: u + du, u1: u + du + 8, v0: v - 16, v1: v + 16, h1: 30, color: const Color(0xFF3D405B));
    }
    drawIsoBox(c, u0: u - 60, u1: u + 60, v0: v - 18, v1: v + 18, h0: 30, h1: 38, color: const Color(0xFFDDA15E));
    drawIsoBox(c, u0: u - 60, u1: u + 60, v0: v - 20, v1: v - 14, h0: 38, h1: 76, color: const Color(0xFFBC6C25));
  }
}

class Hydrant extends Component {
  final double u, v;
  Hydrant(this.u, this.v) : super(priority: depthOf(u, v));

  @override
  void render(Canvas c) {
    final b = iso(u, v);
    drawShadowEllipse(c, b, 34);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(b.dx - 11, b.dy - 46, 22, 46), const Radius.circular(6)),
        fill(const Color(0xFFE63946)));
    c.drawCircle(b + const Offset(0, -48), 12, fill(const Color(0xFFE63946)));
    c.drawRect(Rect.fromLTWH(b.dx - 17, b.dy - 32, 34, 8), fill(const Color(0xFFC1121F)));
    c.drawCircle(b + const Offset(-4, -52), 4, fill(const Color(0x66FFFFFF)));
  }
}

/// Cars cruising along the street for a lively city feel.
class Car extends Component {
  double u;
  final double v;
  final double speed;
  final Color color;
  Car(this.u, this.v, this.speed, this.color) : super(priority: depthOf(u, v));

  @override
  void update(double dt) {
    u += speed * dt;
    if (speed > 0 && u > 1400) u = -2200;
    if (speed < 0 && u < -2200) u = 1400;
    priority = depthOf(u, v);
  }

  @override
  void render(Canvas c) {
    drawIsoShadow(c, u - 70, u + 70, v - 30, v + 30, spread: 8);
    for (final du in [-45.0, 45.0]) {
      final w = iso(u + du, v + 32, 14);
      c.drawOval(Rect.fromCenter(center: w, width: 26, height: 30), fill(const Color(0xFF1B1B1B)));
      c.drawOval(Rect.fromCenter(center: w, width: 10, height: 12), fill(const Color(0xFFADB5BD)));
    }
    drawIsoBox(c, u0: u - 75, u1: u + 75, v0: v - 32, v1: v + 32, h0: 14, h1: 48, color: color);
    drawIsoBox(c, u0: u - 38, u1: u + 30, v0: v - 28, v1: v + 28, h0: 48, h1: 80, color: const Color(0xFFBDE0FE),
        top: shade(color, 0.1));
    final head = Paint()..color = const Color(0xFFFFF3B0);
    final front = speed > 0 ? u + 75 : u - 75;
    c.drawCircle(iso(front, v + 20, 34), 5, head);
    c.drawCircle(iso(front, v - 20, 34), 5, head);
  }
}
