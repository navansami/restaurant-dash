import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';

import '../app_config.dart';
import '../audio/sfx.dart';
import '../data/hotdog_content.dart';
import '../state/business.dart';
import '../state/profile.dart';
import 'art.dart';
import 'customers.dart';
import 'effects.dart';
import 'paint_utils.dart';
import 'scenery.dart';
import 'stand.dart';

/// Something sitting on the serving counter. Hidden while it's flying there.
class Plate {
  Item item;
  bool visible;
  Plate(this.item, {this.visible = false});
}

/// Where the HUD's cash counter sits, so coins can fly to it.
final hudCashTarget = Vector2(150, 50);

class DoughGame extends FlameGame {
  final Business biz;
  final Profile profile;
  final Sfx sfx;
  final VoidCallback onRunEnded;

  final List<Plate?> counter = [];
  final List<GrillSlot> grills = [];
  Fountain? fountain;
  ChiliPot? chiliPot;
  SodaTable? _sodaTable;
  late final Worker owner;
  final Map<String, Worker> staff = {};
  late final CustomerSpawner spawner;

  /// -1 = no tutorial, 0..3 = tutorial steps.
  late final tutorial = ValueNotifier<int>(profile.tutorialDone ? -1 : 0);

  /// Short alert for the HUD (e.g. "Out of Dogs & Buns!").
  final alert = ValueNotifier<String?>(null);

  double _cookCd = 0, _serveCd = 0, _fizzCd = 0;
  double _intro = 0;
  double _tutorialDoneTimer = 0;
  double _alertCd = 0;
  bool _ended = false;
  final _rnd = Random();

  DoughGame({required this.biz, required this.profile, required this.sfx, required this.onRunEnded})
      : super(camera: CameraComponent());

  /// Zoom that fits the core 1600x900 scene; wider or taller screens see
  /// more of the street around it instead of black bars.
  double _fitZoom = 1;

  /// Painted art for this level, or null to use code-drawn art.
  LevelArt? art;

  /// Painted backgrounds are cropped to fill the screen ("cover"); the
  /// code-drawn world extends past the edges, so it is fitted ("contain").
  double _zoomFor(Vector2 s) =>
      art != null ? max(s.x / kWorldW, s.y / kWorldH) : min(s.x / kWorldW, s.y / kWorldH);

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _fitZoom = _zoomFor(size);
    _applyZoom();
  }

  void _applyZoom() {
    final e = 1 - pow(1 - _intro, 3);
    camera.viewfinder.zoom = _fitZoom * (1.18 - 0.18 * e);
  }

  @override
  Color backgroundColor() => biz.level.theme.skyBottom;

  @override
  Future<void> onLoad() async {
    images.prefix = 'assets/art/';
    art = await LevelArt.loadLevel1(images);
    _fitZoom = _zoomFor(size);
    camera.viewfinder.anchor = Anchor.center;
    camera.viewfinder.position = Vector2(kWorldW / 2, kWorldH / 2);
    _applyZoom();

    final theme = biz.level.theme;
    final a = art;
    sidewalkV = a != null ? LevelArt.sidewalkV : 340;
    queueV = a != null ? LevelArt.queueV : 210;
    if (a != null) {
      world.addAll([ArtBackdrop(a.background), TrafficArt(a.cars), CartBody(), CounterTable(), _HintArrow()]);
    } else {
      world.addAll([
        Backdrop(theme),
        Ground(theme),
        Shopfront(-440, 220, 300, const Color(0xFFFFADAD), const Color(0xFFE63946)),
        Shopfront(-200, 220, 250, const Color(0xFFCAFFBF), const Color(0xFF2A9D8F)),
        Shopfront(40, 220, 290, const Color(0xFFFFD6A5), const Color(0xFFF77F00)),
        Shopfront(280, 220, 230, const Color(0xFFBDB2FF), const Color(0xFF7209B7)),
        Tree(-470, -200),
        Tree(-440, 150, 0.9),
        Tree(640, 170, 1.05),
        Lamp(-560, 400),
        Lamp(110, 400),
        Lamp(620, 400),
        Planter(470, -80, const Color(0xFFFF4D6D)),
        Planter(-470, 20, const Color(0xFF9B5DE5)),
        Bench(540, -230),
        Hydrant(-60, 398),
        Car(-1500, 485, 240, const Color(0xFF3A86FF)),
        Car(300, 575, -210, const Color(0xFFFFBE0B)),
        CartBody(),
        CounterTable(),
        _HintArrow(),
      ]);
    }
    owner = Worker(a != null ? LevelArt.chefUV.$1 : 10, a != null ? LevelArt.chefUV.$2 : -105, const PersonLook(Color(0xFFF1C27D), Color(0xFFFFFFFF), Color(0xFF2B2D42), Color(0xFF2B1B17), 0),
        chef: true, nameTag: profile.name);
    world.add(owner);
    spawner = CustomerSpawner();
    world.add(spawner);
    _syncStations();
  }

  // ------------------------------------------------------------- stations
  void _syncStations() {
    while (grills.length < biz.grillSlots && grills.length < grillUs.length) {
      final g = GrillSlot(grills.length, at: art?.grillSpot(grills.length));
      grills.add(g);
      world.add(g);
    }
    while (counter.length < biz.counterSlots) {
      counter.add(null);
    }
    if (biz.tier >= 2 && fountain == null) {
      if (art != null) {
        fountain = Fountain(art: art);
        world.add(fountain!);
      } else {
        _sodaTable = SodaTable();
        fountain = Fountain();
        world.addAll([_sodaTable!, fountain!]);
      }
    }
    if (biz.tier >= 3 && chiliPot == null) {
      chiliPot = ChiliPot(at: art?.chiliSpot);
      world.add(chiliPot!);
    }
    const spots = {'cook': [-150.0, -105.0], 'server': [285.0, 125.0], 'fizz': [-275.0, -115.0]};
    for (final e in spots.entries) {
      if (biz.hasStaff(e.key) && !staff.containsKey(e.key)) {
        final uv = art != null ? LevelArt.staffUV[e.key]! : (e.value[0], e.value[1]);
        final w = Worker(uv.$1, uv.$2, PersonLook.random(_rnd), role: e.key);
        staff[e.key] = w;
        world.add(w);
        world.add(happyBurst(Vector2(iso(uv.$1, uv.$2).dx, iso(uv.$1, uv.$2).dy - 100)));
      }
    }
  }

  /// Called by the UI after anything is bought.
  void onPurchase() {
    _syncStations();
    sfx.play('upgrade', volume: 0.5);
  }

  // ---------------------------------------------------------- player taps
  void tapGrill(GrillSlot g) {
    switch (g.state) {
      case GrillState.empty:
        if (g.startCooking()) {
          owner.work();
          if (tutorial.value == 0) tutorial.value = 1;
        } else {
          _outOf(Supply.dogs, g.position);
        }
      case GrillState.cooking:
        sfx.play('nope', volume: 0.3);
      case GrillState.ready:
        if (addToCounter(Item.hotdog, g.position)) {
          g.state = GrillState.empty;
          owner.work();
          if (tutorial.value == 1) tutorial.value = 2;
        } else {
          say('Counter full!', g.position + Vector2(0, -60), const Color(0xFFFF8800));
          sfx.play('nope', volume: 0.4);
        }
      case GrillState.burnt:
        g.state = GrillState.empty;
        world.add(puff(g.position, color: const Color(0xFF6C757D)));
        sfx.play('pop', volume: 0.4);
    }
  }

  void tapFountain() {
    final f = fountain;
    if (f == null) return;
    if (f.pouring || f.holding) {
      sfx.play('nope', volume: 0.3);
    } else if (f.startPour()) {
      owner.work();
    } else {
      _outOf(Supply.cups, f.position);
    }
  }

  void tapChili(ChiliPot pot) {
    final idx = counter.indexWhere((p) => p != null && p.visible && p.item == Item.hotdog);
    if (idx < 0) {
      say('Put a hot dog on the counter first', pot.position + Vector2(0, -70), const Color(0xFFFF8800), size: 22);
      sfx.play('nope', volume: 0.4);
      return;
    }
    if (!biz.use(Supply.chili)) {
      _outOf(Supply.chili, pot.position);
      return;
    }
    _topWithChili(idx);
    owner.work();
  }

  void _topWithChili(int idx) {
    counter[idx]!.item = Item.chiliDog;
    world.add(burst(counterPos(idx), const [Color(0xFF9D0208), Color(0xFFDC2F02), Color(0xFFFFBA08)], count: 12, speed: 160));
    sfx.play('pop', volume: 0.5);
  }

  void _outOf(Supply s, Vector2 at) {
    say('Out of ${s.label}!', at + Vector2(0, -70), const Color(0xFFE63946), size: 24);
    sfx.play('nope', volume: 0.4);
    _raiseAlert('Out of ${s.label}! Restock below.');
  }

  void _raiseAlert(String msg) {
    if (_alertCd > 0) return;
    _alertCd = 4;
    alert.value = msg;
  }

  // -------------------------------------------------------------- counter
  Vector2 counterPos(int i) {
    final a = art;
    if (a != null) {
      final p = a.plateSpot(i);
      return Vector2(p.dx, p.dy - 10);
    }
    final s = counterSpots[i];
    final p = iso(s[0], s[1], counterTop);
    return Vector2(p.dx, p.dy - 10);
  }

  int countOnCounter(Item item) => counter.where((p) => p != null && p.item == item).length;

  bool addToCounter(Item item, Vector2 from) {
    for (var i = 0; i < biz.counterSlots && i < counter.length; i++) {
      if (counter[i] == null) {
        final plate = Plate(item);
        counter[i] = plate;
        world.add(FlyingItem(item, from.clone(), counterPos(i), onArrive: () => plate.visible = true));
        sfx.play('pop', volume: 0.3);
        return true;
      }
    }
    return false;
  }

  // -------------------------------------------------------------- serving
  /// Hands over every counter item this customer still needs. With
  /// [maxItems] staff serve one item at a time.
  bool serve(Customer c, {int maxItems = 99, bool byPlayer = true}) {
    if (!c.isWaiting) {
      if (byPlayer && c.isInLine) sfx.play('nope', volume: 0.3);
      return false;
    }
    var given = 0;
    final head = c.position + Vector2(0, -150);
    for (var i = 0; i < c.order.length && given < maxItems; i++) {
      if (c.delivered[i]) continue;
      final idx = counter.indexWhere((p) => p != null && p.visible && p.item == c.order[i]);
      if (idx < 0) continue;
      counter[idx] = null;
      c.delivered[i] = true;
      given++;
      world.add(FlyingItem(c.order[i], counterPos(idx), head));
    }
    if (given == 0) {
      if (byPlayer) {
        c.nope();
        sfx.play('nope', volume: 0.4);
        final missing = c.order.where((it) => c.stillNeeds(it) > 0).map((it) => it.label).toSet().join(' + ');
        say('Needs: $missing', head + Vector2(0, -60), const Color(0xFFFF8800), size: 22);
      }
      return false;
    }
    if (byPlayer) owner.work();
    if (c.allDelivered) _pay(c);
    return true;
  }

  void _pay(Customer c) {
    final total = biz.sell(c.order, c.patienceFrac);
    c.leave(happy: true);
    final head = c.position + Vector2(0, -170);
    say('+\$${total.toStringAsFixed(2)}', head, const Color(0xFF38B000), size: 34);
    world.add(happyBurst(head));
    final coins = min(7, 2 + total ~/ 3);
    for (var i = 0; i < coins; i++) {
      world.add(CoinFly(head.clone(), hudCashTarget.clone(), delay: i * 0.06, onArrive: i == 0 ? () => sfx.play('coin', volume: 0.45) : null));
    }
    if (c.patienceFrac > 0.7) say('Great!', head + Vector2(0, -44), const Color(0xFFFF4D6D), size: 26);
    if (tutorial.value == 2) tutorial.value = 3;
  }

  void customerGaveUp(Customer c) {
    biz.customerLeftAngry();
    c.leave(happy: false);
    final head = c.position + Vector2(0, -170);
    say('Too slow!', head, const Color(0xFFE63946), size: 30);
    world.add(puff(head, color: const Color(0xFFFF6B6B), count: 6, size: 10));
    sfx.play('angry', volume: 0.45);
  }

  void say(String text, Vector2 at, Color color, {double size = 30}) =>
      world.add(FloatingText(text, at.clone(), color: color, fontSize: size));

  // ---------------------------------------------------------------- staff
  void _runStaff(double dt) {
    final speed = profile.speedMult;
    if (staff.containsKey('cook')) {
      _cookCd -= dt;
      if (_cookCd <= 0) {
        _cookCd = 0.75 * speed;
        if (_cookAct()) staff['cook']!.work();
      }
    }
    if (staff.containsKey('server')) {
      _serveCd -= dt;
      if (_serveCd <= 0) {
        _serveCd = 0.85 * speed;
        for (final c in spawner.inLine.toList()..sort((a, b) => a.patienceFrac.compareTo(b.patienceFrac))) {
          if (serve(c, maxItems: 1, byPlayer: false)) {
            staff['server']!.work();
            break;
          }
        }
      }
    }
    if (staff.containsKey('fizz')) {
      _fizzCd -= dt;
      if (_fizzCd <= 0) {
        _fizzCd = 0.9 * speed;
        if (_fizzAct()) staff['fizz']!.work();
      }
    }
  }

  bool _cookAct() {
    for (final g in grills) {
      if (g.state == GrillState.burnt) {
        g.state = GrillState.empty;
        world.add(puff(g.position, color: const Color(0xFF6C757D)));
        return true;
      }
    }
    for (final g in grills) {
      if (g.state == GrillState.ready && addToCounter(Item.hotdog, g.position)) {
        g.state = GrillState.empty;
        return true;
      }
    }
    final onGrill = grills.where((g) => g.state == GrillState.cooking || g.state == GrillState.ready).length;
    final need = spawner.demand(Item.hotdog) +
        spawner.demand(Item.chiliDog) -
        countOnCounter(Item.hotdog) -
        countOnCounter(Item.chiliDog) -
        onGrill;
    final freeCounter = counter.where((p) => p == null).length;
    final buffer = onGrill == 0 && countOnCounter(Item.hotdog) == 0 && freeCounter >= 2;
    if (need > 0 || buffer) {
      for (final g in grills) {
        if (g.state == GrillState.empty) {
          if (g.startCooking()) return true;
          _raiseAlert('Out of ${Supply.dogs.label}! Restock below.');
          return false;
        }
      }
    }
    return false;
  }

  bool _fizzAct() {
    final f = fountain;
    if (f != null && !f.pouring && !f.holding) {
      if (spawner.demand(Item.soda) > countOnCounter(Item.soda)) {
        if (f.startPour()) return true;
        _raiseAlert('Out of ${Supply.cups.label}! Restock below.');
      }
    }
    if (chiliPot != null && spawner.demand(Item.chiliDog) > countOnCounter(Item.chiliDog)) {
      if (countOnCounter(Item.hotdog) > spawner.demand(Item.hotdog)) {
        final idx = counter.indexWhere((p) => p != null && p.visible && p.item == Item.hotdog);
        if (idx >= 0) {
          if (biz.use(Supply.chili)) {
            _topWithChili(idx);
            return true;
          }
          _raiseAlert('Out of ${Supply.chili.label}! Restock below.');
        }
      }
    }
    return false;
  }

  // ---------------------------------------------------------------- loop
  @override
  void update(double dt) {
    // smooth intro zoom-out
    if (_intro < 1) {
      _intro = min(1, _intro + dt / 1.6);
      _applyZoom();
    }
    super.update(dt);
    if (_ended) return;
    biz.tick(dt);
    _runStaff(dt);
    _alertCd = max(0, _alertCd - dt);
    if (tutorial.value == 3) {
      _tutorialDoneTimer += dt;
      if (_tutorialDoneTimer > 5) {
        tutorial.value = -1;
        profile.tutorialDone = true;
      }
    }
    if (biz.outcome != RunOutcome.playing) {
      _ended = true;
      onRunEnded();
    }
  }
}

/// Bouncing arrow that points at the next thing to tap during the tutorial.
class _HintArrow extends Component with HasGameReference<DoughGame> {
  double _t = 0;
  _HintArrow() : super(priority: 1 << 21);

  Vector2? get _target {
    final step = game.tutorial.value;
    if (step == 0 || step == 1) {
      final g = game.grills.first;
      if (step == 1 && g.state != GrillState.ready) return null;
      return g.position + Vector2(0, -60);
    }
    if (step == 2) {
      final c = game.spawner.firstWaiting;
      if (c == null) return null;
      return c.position + Vector2(0, -280);
    }
    return null;
  }

  @override
  void update(double dt) => _t += dt;

  @override
  void render(Canvas c) {
    final t = _target;
    if (t == null) return;
    final y = t.y - 30 - (sin(_t * 6).abs() * 22);
    final arrow = Path()
      ..moveTo(t.x, y + 30)
      ..lineTo(t.x - 24, y)
      ..lineTo(t.x - 10, y)
      ..lineTo(t.x - 10, y - 34)
      ..lineTo(t.x + 10, y - 34)
      ..lineTo(t.x + 10, y)
      ..lineTo(t.x + 24, y)
      ..close();
    c.drawPath(arrow.shift(const Offset(3, 4)), Paint()..color = const Color(0x55000000));
    c.drawPath(arrow, Paint()..color = const Color(0xFFFFD60A));
    c.drawPath(
        arrow,
        Paint()
          ..color = const Color(0xFFB07D00)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
  }
}
