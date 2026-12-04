import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/animation.dart' show Curves;

import '../data/hotdog_content.dart';
import 'art.dart';
import 'dough_game.dart';
import 'effects.dart';
import 'paint_utils.dart';

// Layout of the stand in isometric floor units.
const cartTop = 135.0;
const counterTop = 95.0;
const grillUs = [-130.0, -50.0, 30.0];
const counterSpots = [
  [340.0, 25.0], [280.0, 25.0], [220.0, 25.0], [340.0, -25.0], [280.0, -25.0], [220.0, -25.0],
];

/// The cart body, umbrella and tier decorations.
class CartBody extends Component with HasGameReference<DoughGame> {
  double _t = 0;
  CartBody() : super(priority: depthOf(0, 0));

  @override
  void update(double dt) => _t += dt;

  @override
  void render(Canvas c) {
    final tier = game.biz.tier;
    final deluxe = tier >= 4;
    final art = game.art;
    if (art != null) {
      _renderArt(c, art, tier, deluxe);
      return;
    }
    final body = deluxe ? const Color(0xFFD62828) : const Color(0xFFE63946);
    drawIsoShadow(c, -170, 170, -55, 55);
    // back wheels peek out
    for (final u in [-110.0, 110.0]) {
      _wheel(c, iso(u, -55, 30));
    }
    drawIsoBox(c, u0: -170, u1: 170, v0: -55, v1: 55, h0: 30, h1: cartTop - 5, color: body);
    // white stripe + gold trim on the deluxe stand
    drawIsoBox(c,
        u0: -171, u1: 171, v0: -56, v1: 56, h0: 70, h1: 84,
        color: deluxe ? const Color(0xFFFFC300) : const Color(0xFFFFFFFF), outline: false);
    drawIsoBox(c, u0: -175, u1: 175, v0: -60, v1: 60, h0: cartTop - 5, h1: cartTop,
        color: const Color(0xFFADB5BD), top: const Color(0xFFDEE2E6));
    // grill plate and prep area
    drawIsoBox(c, u0: -168, u1: 68, v0: -48, v1: 48, h0: cartTop, h1: cartTop + 4,
        color: const Color(0xFF343A40), top: const Color(0xFF495057), outline: false);
    final grate = Paint()
      ..color = const Color(0xFF212529)
      ..strokeWidth = 3;
    for (var u = -160.0; u < 66; u += 16) {
      c.drawLine(iso(u, -44, cartTop + 4), iso(u, 44, cartTop + 4), grate);
    }
    // wheels at the front
    for (final u in [-110.0, 110.0]) {
      _wheel(c, iso(u, 58, 30));
    }
    // handle
    final handle = Paint()
      ..color = const Color(0xFF6C757D)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    c.drawLine(iso(-170, 40, 100), iso(-215, 40, 112), handle);
    c.drawLine(iso(-170, -40, 100), iso(-215, -40, 112), handle);
    c.drawLine(iso(-215, -40, 112), iso(-215, 40, 112), handle);
    // name on the front face
    final title = '${game.profile.name.toUpperCase()}\'S ${tier >= 3 ? 'GOURMET ' : ''}DOGS';
    drawIsoFaceText(c, title, iso(-155, 56, 50), 26,
        deluxe ? const Color(0xFFFFE066) : const Color(0xFFFFFFFF), maxWidth: 320);
    if (deluxe) _bulbs(c);
    _umbrella(c, deluxe);
  }

  void _renderArt(Canvas c, LevelArt art, int tier, bool deluxe) {
    final r = art.cartRect;
    // soft contact shadow under the wheels
    c.drawOval(
      Rect.fromCenter(center: Offset(r.center.dx, r.bottom - r.height * 0.05), width: r.width * 0.9, height: r.height * 0.14),
      Paint()
        ..color = const Color(0x55000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    final img = art.cartFor(tier);
    c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), r,
        Paint()..filterQuality = FilterQuality.medium);
    final title = "${game.profile.name.toUpperCase()}'S ${tier >= 3 ? 'GOURMET ' : ''}DOGS";
    art.drawCartTitle(c, title, deluxe ? const Color(0xFFB8860B) : const Color(0xFFD62828));
  }

  void _wheel(Canvas c, Offset p) {
    c.drawOval(Rect.fromCenter(center: p, width: 44, height: 56), fill(const Color(0xFF212529)));
    c.drawOval(Rect.fromCenter(center: p, width: 20, height: 26), fill(const Color(0xFFCED4DA)));
    c.drawCircle(p, 4, fill(const Color(0xFF495057)));
  }

  void _bulbs(Canvas c) {
    for (var i = 0; i <= 12; i++) {
      final u = -170 + i * 340 / 12;
      final on = ((_t * 4).floor() + i).isEven;
      final p = iso(u, 60, cartTop + 2);
      c.drawCircle(p, 9, fill(on ? const Color(0x55FFE066) : const Color(0x00000000)));
      c.drawCircle(p, 4.5, fill(on ? const Color(0xFFFFE066) : const Color(0xFFB08900)));
    }
  }

  void _umbrella(Canvas c, bool deluxe) {
    const cu = 0.0, cv = -70.0, rimH = 400.0, apexH = 455.0, r = 215.0;
    final pole = Paint()
      ..color = const Color(0xFFDEE2E6)
      ..strokeWidth = 8;
    c.drawLine(iso(cu, cv, cartTop), iso(cu, cv, apexH), pole);
    const n = 12;
    final apex = iso(cu, cv, apexH);
    final colors = deluxe
        ? [const Color(0xFFFFC300), const Color(0xFFD62828)]
        : [const Color(0xFFFF4D6D), const Color(0xFFFFFFFF)];
    // draw back panels first so front panels overlap them
    final order = List.generate(n, (i) => i)..sort((a, b) => sin((a + 0.5) / n * 2 * pi + pi / 4).compareTo(sin((b + 0.5) / n * 2 * pi + pi / 4)));
    for (final i in order) {
      final a0 = i / n * 2 * pi, a1 = (i + 1) / n * 2 * pi;
      final p0 = iso(cu + r * cos(a0), cv + r * sin(a0), rimH);
      final p1 = iso(cu + r * cos(a1), cv + r * sin(a1), rimH);
      final panel = Path()
        ..moveTo(apex.dx, apex.dy)
        ..lineTo(p0.dx, p0.dy)
        ..quadraticBezierTo((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2 + 14, p1.dx, p1.dy)
        ..close();
      final col = colors[i % 2];
      c.drawPath(panel, fill(shade(col, (sin((i + 0.5) / n * 2 * pi + pi / 4)) * 0.06)));
      c.drawPath(
          panel,
          Paint()
            ..color = shade(col, -0.25)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5);
    }
    c.drawCircle(apex, 8, fill(const Color(0xFFFFD60A)));
  }
}

/// Serving counter (a wooden table) showing plated items.
class CounterTable extends Component with HasGameReference<DoughGame> {
  CounterTable() : super(priority: depthOf(280, 0));

  @override
  void render(Canvas c) {
    final art = game.art;
    if (art != null) {
      final r = art.counterRect;
      c.drawOval(
        Rect.fromCenter(center: Offset(r.center.dx, r.bottom - r.height * 0.1), width: r.width * 0.85, height: r.height * 0.16),
        Paint()
          ..color = const Color(0x44000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
      c.drawImageRect(art.counter, Rect.fromLTWH(0, 0, art.counter.width.toDouble(), art.counter.height.toDouble()), r,
          Paint()..filterQuality = FilterQuality.medium);
      final slots = game.biz.counterSlots;
      for (var i = 0; i < slots && i < 6; i++) {
        final p = art.plateSpot(i);
        c.drawOval(Rect.fromCenter(center: p + const Offset(0, 3), width: 60, height: 24), fill(const Color(0x33000000)));
        c.drawOval(Rect.fromCenter(center: p, width: 58, height: 24), fill(const Color(0xFFFDFDFD)));
        c.drawOval(Rect.fromCenter(center: p, width: 40, height: 15), fill(const Color(0xFFEDEDED)));
        final plate = i < game.counter.length ? game.counter[i] : null;
        if (plate != null && plate.visible) drawItem(c, plate.item, p + const Offset(0, -10), s: 0.75);
      }
      return;
    }
    drawIsoShadow(c, 195, 365, -55, 55);
    for (final u in [205.0, 350.0]) {
      for (final v in [-45.0, 40.0]) {
        drawIsoBox(c, u0: u, u1: u + 10, v0: v, v1: v + 10, h1: counterTop - 10, color: const Color(0xFF6F4518));
      }
    }
    drawIsoBox(c, u0: 195, u1: 365, v0: -55, v1: 55, h0: counterTop - 12, h1: counterTop,
        color: const Color(0xFFB07D48), top: const Color(0xFFDDB892));
    final slots = game.biz.counterSlots;
    for (var i = 0; i < slots && i < counterSpots.length; i++) {
      final s = counterSpots[i];
      final p = iso(s[0], s[1], counterTop);
      c.drawOval(Rect.fromCenter(center: p, width: 58, height: 24), fill(const Color(0xFFF8F9FA)));
      c.drawOval(
          Rect.fromCenter(center: p, width: 58, height: 24),
          Paint()
            ..color = const Color(0xFFADB5BD)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
      final plate = i < game.counter.length ? game.counter[i] : null;
      if (plate != null && plate.visible) {
        drawItem(c, plate.item, p + const Offset(0, -10), s: 0.75);
      }
    }
  }
}

/// Soda fountain table (from tier 2).
class SodaTable extends Component {
  SodaTable() : super(priority: depthOf(-270, 0));

  @override
  void render(Canvas c) {
    drawIsoShadow(c, -335, -205, -55, 55);
    drawIsoBox(c, u0: -335, u1: -205, v0: -55, v1: 55, h1: counterTop, color: const Color(0xFF118AB2));
    drawIsoBox(c, u0: -320, u1: -230, v0: -45, v1: 10, h0: counterTop, h1: counterTop + 95, color: const Color(0xFFEF233C));
    drawIsoBox(c, u0: -312, u1: -238, v0: 8, v1: 12, h0: counterTop + 40, h1: counterTop + 85,
        color: const Color(0xFFF1FAEE), outline: false);
    drawIsoFaceText(c, 'FIZZ', iso(-305, 12, counterTop + 62), 20, const Color(0xFFEF233C));
    // nozzle
    drawIsoBox(c, u0: -282, u1: -266, v0: 10, v1: 26, h0: counterTop + 28, h1: counterTop + 40,
        color: const Color(0xFF6C757D), outline: false);
  }
}

enum GrillState { empty, cooking, ready, burnt }

class GrillSlot extends PositionComponent with TapCallbacks, HasGameReference<DoughGame> {
  final int index;
  GrillState state = GrillState.empty;
  double t = 0;
  double _smoke = 0;

  GrillSlot(this.index, {Offset? at})
      : super(
          position: Vector2((at ?? iso(grillUs[index], 0, cartTop)).dx, (at ?? iso(grillUs[index], 0, cartTop)).dy),
          size: Vector2(96, 80),
          anchor: Anchor.center,
          priority: depthOf(0, 0) + 1 + index,
        );

  double get cookProgress => (t / game.biz.cookTime).clamp(0, 1);

  @override
  void onTapDown(TapDownEvent event) => game.tapGrill(this);

  bool startCooking() {
    if (state != GrillState.empty) return false;
    if (!game.biz.use(Supply.dogs)) return false;
    state = GrillState.cooking;
    t = 0;
    game.sfx.play('sizzle', volume: 0.35);
    return true;
  }

  @override
  void update(double dt) {
    final biz = game.biz;
    switch (state) {
      case GrillState.cooking:
        t += dt;
        _smoke += dt;
        if (_smoke > 0.35) {
          _smoke = 0;
          game.world.add(puff(position + Vector2(0, -10), count: 2, size: 6));
        }
        if (t >= biz.cookTime) {
          state = GrillState.ready;
          t = 0;
          game.sfx.play('pop', volume: 0.4);
        }
      case GrillState.ready:
        t += dt;
        if (t >= biz.burnTime) {
          state = GrillState.burnt;
          game.sfx.play('burn', volume: 0.5);
          game.world.add(puff(position, color: const Color(0xFF495057), count: 10, size: 12));
          game.say('Burnt!', position + Vector2(0, -60), const Color(0xFF495057));
        }
      case GrillState.burnt:
        _smoke += dt;
        if (_smoke > 0.5) {
          _smoke = 0;
          game.world.add(puff(position, color: const Color(0xFF6C757D), count: 2, size: 8));
        }
      case GrillState.empty:
        break;
    }
  }

  @override
  void render(Canvas c) {
    final center = Offset(size.x / 2, size.y / 2 + 4);
    if (state == GrillState.empty) {
      // dashed hint ring where a dog can go
      c.drawOval(
          Rect.fromCenter(center: center, width: 74, height: 30),
          Paint()
            ..color = const Color(0x66FFFFFF)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5);
      return;
    }
    if (state == GrillState.ready) {
      final pulse = 0.5 + 0.5 * sin(t * 8);
      c.drawOval(Rect.fromCenter(center: center, width: 92, height: 42),
          fill(Color.fromRGBO(255, 214, 10, 0.35 + 0.3 * pulse)));
    }
    final cooked = state == GrillState.cooking ? cookProgress : 1.0;
    final art = game.art;
    if (art != null) {
      final at = center + const Offset(0, -4);
      if (state == GrillState.burnt) {
        LevelArt.drawFitted(c, art.sausageBurnt, at, 80);
      } else {
        // raw fades into grilled as it cooks
        LevelArt.drawFitted(c, art.sausageRaw, at, 80);
        if (cooked > 0) LevelArt.drawFitted(c, art.sausageGrilled, at, 80, opacity: Curves.easeIn.transform(cooked));
      }
      _rings(c, center);
      return;
    }
    final sausage = state == GrillState.burnt ? const Color(0xFF2B2B2B) : sausageColor(cooked);
    final rr = RRect.fromRectAndRadius(Rect.fromCenter(center: center + const Offset(0, -4), width: 70, height: 18),
        const Radius.circular(9));
    c.drawRRect(rr, fill(sausage));
    c.drawRRect(
        rr,
        Paint()
          ..color = shade(sausage, -0.25)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    if (cooked > 0.4 && state != GrillState.burnt) {
      final mark = Paint()
        ..color = const Color(0xAA5A1E0A)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      for (var i = -2; i <= 2; i++) {
        c.drawLine(center + Offset(i * 11.0 - 3, -10), center + Offset(i * 11.0 + 3, 2), mark);
      }
    }
    _rings(c, center);
  }

  void _rings(Canvas c, Offset center) {
    if (state == GrillState.cooking) {
      drawRing(c, center + const Offset(0, -46), 15, cookProgress, const Color(0xFF80ED99));
    } else if (state == GrillState.ready) {
      final danger = t / game.biz.burnTime;
      drawRing(c, center + const Offset(0, -46), 15, 1 - danger,
          Color.lerp(const Color(0xFFFFD60A), const Color(0xFFE63946), danger)!);
    }
  }
}

/// Pours sodas onto the counter.
class Fountain extends PositionComponent with TapCallbacks, HasGameReference<DoughGame> {
  bool pouring = false;
  bool holding = false;
  double t = 0;

  final LevelArt? art;

  Fountain({this.art})
      : super(
          position: art != null
              ? Vector2(LevelArt.fountainFeet.dx, LevelArt.fountainFeet.dy - LevelArt.fountainHeight / 2)
              : Vector2(iso(-275, 0, counterTop + 50).dx, iso(-275, 0, counterTop + 50).dy),
          size: art != null ? Vector2(120, LevelArt.fountainHeight) : Vector2(140, 170),
          anchor: Anchor.center,
          priority: art != null ? depthAtY(LevelArt.fountainFeet.dy) : depthOf(-270, 0) + 1,
        );

  int get pending => (pouring || holding) ? 1 : 0;

  @override
  void onTapDown(TapDownEvent event) => game.tapFountain();

  bool startPour() {
    if (pouring || holding) return false;
    if (!game.biz.use(Supply.cups)) return false;
    pouring = true;
    t = 0;
    game.sfx.play('pour', volume: 0.5);
    return true;
  }

  @override
  void update(double dt) {
    if (pouring) {
      t += dt;
      if (t >= game.biz.pourTime) {
        pouring = false;
        holding = true;
      }
    }
    if (holding && game.addToCounter(Item.soda, position + Vector2(0, 30))) {
      holding = false;
    }
  }

  @override
  void render(Canvas c) {
    final a = art;
    if (a != null) {
      final feet = Offset(size.x / 2, size.y);
      c.drawOval(Rect.fromCenter(center: feet + const Offset(0, -4), width: 110, height: 26),
          Paint()
            ..color = const Color(0x44000000)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
      LevelArt.drawSprite(c, a.fountain, feet, size.y);
      // the cup sits on the drip tray under the taps
      final tray = Offset(size.x * 0.5, size.y * 0.53);
      if (pouring) {
        c.drawLine(tray + const Offset(0, -30), tray + const Offset(0, -6),
            Paint()
              ..color = const Color(0xCC6F1D1B)
              ..strokeWidth = 5);
        drawItem(c, Item.soda, tray, s: 0.55);
        drawRing(c, tray + const Offset(58, -40), 13, t / game.biz.pourTime, const Color(0xFF80ED99));
      } else if (holding) {
        drawItem(c, Item.soda, tray, s: 0.55);
      }
      return;
    }
    final cup = iso(-274, 34, counterTop) - Offset(position.x - size.x / 2, position.y - size.y / 2);
    if (pouring) {
      c.drawLine(
          cup + const Offset(0, -46),
          cup + const Offset(0, -18),
          Paint()
            ..color = const Color(0xCC6F1D1B)
            ..strokeWidth = 5);
      drawItem(c, Item.soda, cup + const Offset(0, -8), s: 0.7);
      drawRing(c, cup + const Offset(48, -40), 13, t / game.biz.pourTime, const Color(0xFF80ED99));
    } else if (holding) {
      drawItem(c, Item.soda, cup + const Offset(0, -8), s: 0.7);
    }
  }
}

/// Tops a plain hot dog on the counter with chili (from tier 3).
class ChiliPot extends PositionComponent with TapCallbacks, HasGameReference<DoughGame> {
  double _t = 0;
  ChiliPot({Offset? at})
      : super(
          position: Vector2((at ?? iso(118, 0, cartTop)).dx, (at ?? iso(118, 0, cartTop)).dy - 18),
          size: Vector2(90, 80),
          anchor: Anchor.center,
          priority: depthOf(0, 0) + 5,
        );

  @override
  void onTapDown(TapDownEvent event) => game.tapChili(this);

  @override
  void update(double dt) {
    _t += dt;
    if (_t > 0.6) {
      _t = 0;
      game.world.add(puff(position + Vector2(0, -22), count: 1, size: 7));
    }
  }

  @override
  void render(Canvas c) {
    final art = game.art;
    if (art != null) {
      LevelArt.drawSprite(c, art.chiliPot, Offset(size.x / 2, size.y + 8), 96);
      return;
    }
    final o = Offset(size.x / 2, size.y / 2 + 6);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o + const Offset(0, 10), width: 64, height: 40),
        const Radius.circular(10)), fill(const Color(0xFF495057)));
    c.drawOval(Rect.fromCenter(center: o + const Offset(0, -8), width: 66, height: 24), fill(const Color(0xFF343A40)));
    c.drawOval(Rect.fromCenter(center: o + const Offset(0, -8), width: 56, height: 18), fill(const Color(0xFF9D0208)));
    final bubble = 2 + sin(_t * 10) * 2;
    c.drawCircle(o + Offset(-10, -9 - bubble), 4, fill(const Color(0xFFDC2F02)));
    c.drawCircle(o + Offset(12, -7 + bubble / 2), 3, fill(const Color(0xFFDC2F02)));
    final label = Paint()..color = const Color(0xFFFFBA08);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o + const Offset(0, 14), width: 40, height: 14),
        const Radius.circular(4)), label);
  }
}

/// A person working at the stand: the player's chef or a hired helper.
class Worker extends Component with HasGameReference<DoughGame> {
  final double u, v;
  final PersonLook look;
  final bool chef;
  final String? nameTag;

  /// cook, server or fizz for hired helpers; null for the owner.
  final String? role;
  double _bounce = 0;
  double _t = Random().nextDouble() * 5;

  Worker(this.u, this.v, this.look, {this.chef = false, this.nameTag, this.role}) : super(priority: depthOf(u, v));

  void work() => _bounce = 1;

  @override
  void update(double dt) {
    _t += dt;
    _bounce = max(0, _bounce - dt * 4);
  }

  @override
  void render(Canvas c) {
    final hop = -sin(_bounce * pi) * 14;
    final breathe = sin(_t * 2.4) * 1.5;
    final art = game.art;
    final height = chef ? 250.0 : 215.0;
    if (art != null) {
      final img = role != null ? art.staff[role] ?? art.chef : art.chef;
      LevelArt.drawSprite(c, img, iso(u, v) + Offset(0, hop + breathe), height * (1 + breathe / 300));
    } else {
      drawPerson(c, iso(u, v), look, chef: chef, apron: !chef, mood: Mood.happy, bob: hop + breathe);
    }
    if (nameTag != null && art == null) {
      final head = iso(u, v) +
          (art != null ? Offset(-height * 0.42, -height * 0.86) : Offset(0, (chef ? -230 : -190) * look.scale)) +
          Offset(0, hop);
      final tp = TextPainterCache.get(nameTag!, 18, const Color(0xFFFFFFFF));
      final r = RRect.fromRectAndRadius(
          Rect.fromCenter(center: head, width: tp.width + 22, height: tp.height + 8), const Radius.circular(14));
      c.drawRRect(r, fill(const Color(0xDD3A0CA3)));
      tp.paint(c, head - Offset(tp.width / 2, tp.height / 2));
    }
  }
}

/// Item sliding through the air between stations.
class FlyingItem extends PositionComponent {
  final Item item;
  final Vector2 from, to;
  final void Function()? onArrive;
  double _t = 0;
  static const dur = 0.28;

  FlyingItem(this.item, this.from, this.to, {this.onArrive}) : super(position: from.clone(), priority: 1 << 18);

  @override
  void update(double dt) {
    _t += dt;
    final k = (_t / dur).clamp(0.0, 1.0);
    position = from + (to - from) * k + Vector2(0, -sin(k * pi) * 60);
    if (k >= 1) {
      onArrive?.call();
      removeFromParent();
    }
  }

  @override
  void render(Canvas c) => drawItem(c, item, Offset.zero, s: 0.75);
}
