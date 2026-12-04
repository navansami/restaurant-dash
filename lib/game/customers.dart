import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';

import '../data/hotdog_content.dart';
import 'art.dart';
import 'dough_game.dart';
import 'effects.dart';
import 'paint_utils.dart';

enum CustomerState { arriving, waiting, leavingHappy, leavingAngry, passing }

/// Where people walk and queue, in floor units. Set per scene by DoughGame
/// (the painted backgrounds put the sidewalk and plaza in different places).
double sidewalkV = 340.0;
double queueV = 210.0;
const queueUs = [-150.0, -30.0, 90.0, 210.0, 330.0];
const _enterU = -960.0;
const _exitU = 1500.0;

class Customer extends PositionComponent with TapCallbacks, HasGameReference<DoughGame> {
  final PersonLook look;
  final List<Item> order;
  late final List<bool> delivered = List.filled(order.length, false);
  final int? spot;
  CustomerState state;
  final List<Vector2> _path = [];
  Vector2 uv;
  double speed;
  double patienceMax = 1;
  double patience = 1;
  double _walk = 0;
  double _shake = 0;
  double _hop = 0;
  bool _facingLeft = false;
  final int sprite = Random().nextInt(1 << 20);

  Customer({required this.look, required this.order, required this.spot, required this.state, required this.uv})
      : speed = 150 + Random().nextDouble() * 50,
        super(size: Vector2(110, 280), anchor: Anchor.bottomCenter);

  bool get isWaiting => state == CustomerState.waiting;
  bool get isInLine => state == CustomerState.arriving || state == CustomerState.waiting;
  bool get allDelivered => delivered.every((d) => d);
  double get patienceFrac => (patience / patienceMax).clamp(0, 1);

  int stillNeeds(Item item) {
    var n = 0;
    for (var i = 0; i < order.length; i++) {
      if (order[i] == item && !delivered[i]) n++;
    }
    return n;
  }

  void goTo(List<Vector2> points) {
    _path
      ..clear()
      ..addAll(points);
  }

  @override
  Future<void> onLoad() async => _syncPosition();

  void _syncPosition() {
    final p = iso(uv.x, uv.y);
    position.setValues(p.dx, p.dy);
    priority = depthOf(uv.x, uv.y);
  }

  @override
  void onTapDown(TapDownEvent event) => game.serve(this);

  void nope() {
    _shake = 0.35;
  }

  void leave({required bool happy}) {
    state = happy ? CustomerState.leavingHappy : CustomerState.leavingAngry;
    _hop = happy ? 1 : 0;
    goTo([Vector2(uv.x, sidewalkV), Vector2(_exitU, sidewalkV + 20)]);
    speed *= happy ? 1.1 : 1.35;
  }

  @override
  void update(double dt) {
    _shake = max(0, _shake - dt);
    _hop = max(0, _hop - dt * 2.5);
    if (_path.isNotEmpty) {
      final target = _path.first;
      final d = target - uv;
      final step = speed * dt;
      if (d.length <= step) {
        uv.setFrom(target);
        _path.removeAt(0);
        if (_path.isEmpty) _arrived();
      } else {
        uv += d.normalized() * step;
        final dx = d.x - d.y; // screen-space x direction of travel
        if (dx.abs() > 1) _facingLeft = dx < 0;
      }
      _walk += dt * 11;
      _syncPosition();
    }
    if (state == CustomerState.waiting) {
      patience -= dt;
      if (patience <= 0) game.customerGaveUp(this);
    }
  }

  void _arrived() {
    switch (state) {
      case CustomerState.arriving:
        state = CustomerState.waiting;
        _walk = 0;
        game.sfx.play('ding', volume: 0.25);
      case CustomerState.leavingHappy:
      case CustomerState.leavingAngry:
      case CustomerState.passing:
        removeFromParent();
      case CustomerState.waiting:
        break;
    }
  }

  Mood get mood {
    switch (state) {
      case CustomerState.leavingHappy:
        return Mood.happy;
      case CustomerState.leavingAngry:
        return Mood.angry;
      case CustomerState.waiting:
        final f = patienceFrac;
        if (f > 0.6) return Mood.happy;
        if (f > 0.3) return Mood.neutral;
        return Mood.worried;
      default:
        return Mood.neutral;
    }
  }

  @override
  void render(Canvas c) {
    final feet = Offset(size.x / 2, size.y);
    final shakeX = _shake > 0 ? sin(_shake * 60) * 5 : 0.0;
    final hop = -sin(_hop * pi) * 26;
    final art = game.art;
    final h = 205 * look.scale;
    c.save();
    c.translate(shakeX, 0);
    if (art != null) {
      final walking = _path.isNotEmpty;
      final step = walking ? sin(_walk) : 0.0;
      // soft shadow
      c.drawOval(Rect.fromCenter(center: feet, width: 64, height: 16), fill(const Color(0x33000000)));
      LevelArt.drawSprite(c, art.people[sprite % art.people.length], feet + Offset(0, hop - step.abs() * 5), h,
          flip: _facingLeft,
          tilt: step * 0.04,
          paint: Paint()
            ..filterQuality = FilterQuality.medium
            ..colorFilter = mood == Mood.angry
                ? const ColorFilter.mode(Color.fromRGBO(255, 60, 60, 0.22), BlendMode.srcATop)
                : null);
      // mood face: beside the order bubble while waiting, over the head when leaving
      final face = switch (mood) {
        Mood.happy => art.moods[0],
        Mood.neutral => art.moods[1],
        Mood.worried => art.moods[2],
        Mood.angry => art.moods[3],
      };
      if (state == CustomerState.waiting || state == CustomerState.leavingHappy || state == CustomerState.leavingAngry) {
        final waiting = state == CustomerState.waiting;
        final w = 24.0 + order.length * 58;
        final at = waiting ? Offset(size.x / 2 - w / 2 - 20, size.y - h - 48) : Offset(size.x / 2, size.y - h - 24 + hop);
        final pulse = mood == Mood.worried || mood == Mood.angry ? 1 + 0.08 * sin(_walk + patience * 8) : 1.0;
        LevelArt.drawFitted(c, face, at, 44 * pulse);
      }
    } else {
      drawPerson(c, feet, look, walk: _path.isEmpty ? 0 : _walk, mood: mood, bob: hop);
    }
    c.restore();
    if (state == CustomerState.waiting || state == CustomerState.arriving) {
      _drawBubble(c, Offset(size.x / 2 + shakeX, size.y - (art != null ? h + 8 : 205 * look.scale)));
    }
    if (state == CustomerState.leavingAngry) {
      final steam = Paint()
        ..color = const Color(0xCCFF4D4D)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      final top = Offset(size.x / 2, size.y - 175 * look.scale);
      c.drawLine(top + const Offset(-14, 0), top + const Offset(-20, -14), steam);
      c.drawLine(top + const Offset(14, 0), top + const Offset(20, -14), steam);
    }
  }

  void _drawBubble(Canvas c, Offset bottom) {
    final w = 24.0 + order.length * 58;
    final rect = Rect.fromCenter(center: bottom + const Offset(0, -40), width: w, height: 62);
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(18));
    final urgent = state == CustomerState.waiting && patienceFrac < 0.3;
    c.drawRRect(rr.shift(const Offset(0, 4)), fill(const Color(0x33000000)));
    c.drawRRect(rr, fill(urgent ? const Color(0xFFFFE3E3) : const Color(0xFFFFFFFF)));
    final tail = Path()
      ..moveTo(bottom.dx - 9, rect.bottom - 1)
      ..lineTo(bottom.dx, rect.bottom + 12)
      ..lineTo(bottom.dx + 9, rect.bottom - 1)
      ..close();
    c.drawPath(tail, fill(urgent ? const Color(0xFFFFE3E3) : const Color(0xFFFFFFFF)));
    for (var i = 0; i < order.length; i++) {
      final p = Offset(rect.left + 12 + 29 + i * 58, rect.center.dy + 2);
      if (delivered[i]) {
        c.drawCircle(p, 20, fill(const Color(0xFFB7E4C7)));
        final check = Paint()
          ..color = const Color(0xFF2D6A4F)
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
        c.drawPath(
            Path()
              ..moveTo(p.dx - 9, p.dy)
              ..lineTo(p.dx - 2, p.dy + 7)
              ..lineTo(p.dx + 10, p.dy - 8),
            check);
      } else {
        drawItem(c, order[i], p, s: 0.72);
      }
    }
    if (state == CustomerState.waiting) {
      final f = patienceFrac;
      final bar = Rect.fromLTWH(rect.left + 10, rect.bottom + 14, (w - 20), 9);
      c.drawRRect(RRect.fromRectAndRadius(bar, const Radius.circular(5)), fill(const Color(0x88000000)));
      final col = f > 0.5
          ? Color.lerp(const Color(0xFFFFD60A), const Color(0xFF38B000), (f - 0.5) * 2)!
          : Color.lerp(const Color(0xFFE63946), const Color(0xFFFFD60A), f * 2)!;
      c.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(bar.left, bar.top, bar.width * f, bar.height), const Radius.circular(5)),
          fill(col));
    }
  }
}

/// Spawns customers, assigns queue spots and generates orders.
class CustomerSpawner extends Component with HasGameReference<DoughGame> {
  final _rnd = Random();
  final spots = List<Customer?>.filled(queueUs.length, null);
  double _timer = 2.0;
  double _ambient = 4;

  @override
  void update(double dt) {
    // free spots whose customer has left the line
    for (var i = 0; i < spots.length; i++) {
      final c = spots[i];
      if (c != null && !c.isInLine) spots[i] = null;
    }
    _timer -= dt;
    if (_timer <= 0) {
      _timer = game.biz.spawnInterval * (0.7 + _rnd.nextDouble() * 0.6);
      spawnCustomer();
    }
    // background passers-by keep the street lively
    _ambient -= dt;
    if (_ambient <= 0) {
      _ambient = 5 + _rnd.nextDouble() * 6;
      _spawnPasserby();
    }
  }

  Iterable<Customer> get inLine => spots.whereType<Customer>().where((c) => c.isInLine);

  void spawnCustomer() {
    final free = <int>[];
    for (var i = 0; i < game.biz.queueSlots; i++) {
      if (spots[i] == null) free.add(i);
    }
    if (free.isEmpty) {
      _spawnPasserby();
      return;
    }
    final spot = free[_rnd.nextInt(free.length)];
    final order = _makeOrder();
    final c = Customer(
      look: PersonLook.random(_rnd),
      order: order,
      spot: spot,
      state: CustomerState.arriving,
      uv: Vector2(_enterU, sidewalkV + (_rnd.nextDouble() - 0.5) * 30),
    );
    c.patienceMax = game.biz.basePatience + (order.length - 1) * 7;
    c.patience = c.patienceMax;
    c.goTo([Vector2(queueUs[spot], sidewalkV), Vector2(queueUs[spot], queueV)]);
    spots[spot] = c;
    game.world.add(c);
  }

  void _spawnPasserby() {
    final fromLeft = _rnd.nextBool();
    final v = sidewalkV + 30 + _rnd.nextDouble() * 40;
    final c = Customer(
      look: PersonLook.random(_rnd),
      order: const [],
      spot: null,
      state: CustomerState.passing,
      uv: Vector2(fromLeft ? _enterU : _exitU, v),
    );
    c.goTo([Vector2(fromLeft ? _exitU : _enterU, v)]);
    game.world.add(c);
  }

  List<Item> _makeOrder() {
    final tier = game.biz.tier;
    final r = _rnd.nextDouble();
    if (tier == 1) return [Item.hotdog];
    if (tier == 2) {
      if (r < 0.45) return [Item.hotdog];
      if (r < 0.7) return [Item.soda];
      return [Item.hotdog, Item.soda];
    }
    if (tier == 3) {
      if (r < 0.25) return [Item.hotdog];
      if (r < 0.45) return [Item.chiliDog];
      if (r < 0.6) return [Item.soda];
      if (r < 0.8) return [Item.chiliDog, Item.soda];
      return [Item.hotdog, Item.soda];
    }
    // deluxe: bigger family orders
    if (r < 0.15) return [Item.chiliDog];
    if (r < 0.3) return [Item.hotdog, Item.soda];
    if (r < 0.5) return [Item.chiliDog, Item.soda];
    if (r < 0.7) return [Item.hotdog, Item.chiliDog];
    if (r < 0.85) return [Item.hotdog, Item.hotdog, Item.soda];
    return [Item.chiliDog, Item.chiliDog, Item.soda];
  }

  /// Total still needed by customers who are in line.
  int demand(Item item) => inLine.fold(0, (a, c) => a + c.stillNeeds(item));

  Customer? get firstWaiting {
    Customer? best;
    for (final c in inLine) {
      if (!c.isWaiting) continue;
      if (best == null || c.patienceFrac < best.patienceFrac) best = c;
    }
    return best;
  }
}

// Re-exported for convenience of the game file.
ParticleSystemComponent happyBurst(Vector2 at) =>
    burst(at, const [Color(0xFFFFD60A), Color(0xFFFF4D6D), Color(0xFF4CC9F0), Color(0xFF80ED99)]);
