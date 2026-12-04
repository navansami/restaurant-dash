import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/cache.dart';
import 'package:flame/components.dart';

import '../data/hotdog_content.dart';
import 'paint_utils.dart';

/// Painted art for a level. When present, it replaces the code-drawn
/// scenery, cart and people. All positions here are in world units, where
/// the background covers the 1600x900 core view.
class LevelArt {
  final Image background;

  /// Cart art per business tier (1-4); all share the same layout.
  final List<Image> carts;
  final Image chef;
  final Image counter;
  final List<Image> people;
  final Map<String, Image> staff; // cook, server, fizz
  final Map<Item, Image> items;
  final Image sausageRaw, sausageGrilled, sausageBurnt;
  final Image fountain, chiliPot;
  final List<Image> moods; // happy, neutral, worried, angry
  final List<Image> cars; // [0] drives toward the bottom-right, [1] toward the top-left

  LevelArt._(this.background, this.carts, this.chef, this.counter, this.people, this.staff, this.items,
      this.sausageRaw, this.sausageGrilled, this.sausageBurnt, this.fountain, this.chiliPot, this.moods, this.cars);

  Image cartFor(int tier) => carts[(tier - 1).clamp(0, carts.length - 1)];

  static Future<LevelArt?> loadLevel1(Images images) async {
    Future<Image> l(String f) => images.load(f);
    try {
      final r = await Future.wait([
        l('l1_background.jpg'), // 0
        l('l1_cart.webp'), l('l1_cart_t2.webp'), l('l1_cart_t3.webp'), l('l1_cart_t4.webp'), // 1-4
        l('chef.webp'), l('l1_counter.webp'), // 5-6
        for (var i = 0; i < 12; i++) l('person$i.webp'), // 7-18
        l('staff_cook.webp'), l('staff_server.webp'), l('staff_fizz.webp'), // 19-21
        l('food_hotdog.webp'), l('food_soda.webp'), l('food_chilidog.webp'), // 22-24
        l('food_raw.webp'), l('food_grilled.webp'), l('food_burnt.webp'), // 25-27
        l('prop_fountain.webp'), l('prop_chili.webp'), // 28-29
        l('mood_happy.webp'), l('mood_neutral.webp'), l('mood_worried.webp'), l('mood_angry.webp'), // 30-33
        l('car_red.webp'), l('car_van.webp'), // 34-35
      ]);
      final art = LevelArt._(
        r[0], r.sublist(1, 5), r[5], r[6], r.sublist(7, 19),
        {'cook': r[19], 'server': r[20], 'fizz': r[21]},
        {Item.hotdog: r[22], Item.soda: r[23], Item.chiliDog: r[24]},
        r[25], r[26], r[27], r[28], r[29], r.sublist(30, 34), r.sublist(34, 36),
      );
      itemArt = art.items;
      return art;
    } catch (_) {
      itemArt = const {};
      return null; // fall back to code-drawn art
    }
  }

  // Street layout for this background (floor units; see customers.dart).
  static const sidewalkV = 385.0;
  static const queueV = 295.0;

  /// Where people stand (floor u, v). The owner chef is behind the griddle,
  /// the cook beside them, the server behind the table, the soda helper
  /// behind the fountain.
  static const chefUV = (-130.0, -10.0);
  static const staffUV = {'cook': (50.0, -250.0), 'server': (185.0, -285.0), 'fizz': (330.0, -330.0)};

  /// The soda fountain stands to the right of the serving table.
  static const fountainFeet = Offset(1350, 530);
  static const fountainHeight = 175.0;

  // ------------------------------------------------------------ the cart
  // The cart image is 1024x1024; these are measured in its pixels.
  static const cartScale = 0.56;
  static const _griddleCenter = Offset(445, 522);
  static const _griddleLeft = Offset(190, 480);
  static const _griddleRight = Offset(700, 565);
  static const _panelLeft = Offset(150, 655); // left end of the name panel's centre line
  static const _panelSlope = 0.19; // how much the panel's edges rise per pixel
  static const _panelWidth = 600.0;
  static const _chiliPx = Offset(860, 575);

  /// Where the middle of the griddle sits in the world.
  static const cartAnchor = Offset(720, 395);

  Offset _cartPx(Offset px) => cartAnchor + (px - _griddleCenter) * cartScale;

  Rect get cartRect {
    final tl = _cartPx(Offset.zero);
    return Rect.fromLTWH(tl.dx, tl.dy, 1024 * cartScale, 1024 * cartScale);
  }

  /// Centre of grill slot [i] (of 3) on the griddle.
  Offset grillSpot(int i) {
    final t = 0.18 + i * 0.32;
    return _cartPx(Offset.lerp(_griddleLeft, _griddleRight, t)!);
  }

  Offset get chiliSpot => _cartPx(_chiliPx);

  // ------------------------------------------------------- serving table
  static const counterScale = 0.34;
  static const _tableTopFront = Offset(70, 350); // front-left corner of the top
  static const _tableTopRight = Offset(790, 612); // front-right corner
  static const _tableTopBack = Offset(255, 165); // back-left corner
  static const _tableTopCenter = Offset(520, 385);
  static const counterAnchor = Offset(1110, 520);

  Offset _tablePx(Offset px) => counterAnchor + (px - _tableTopCenter) * counterScale;

  Rect get counterRect {
    final tl = _tablePx(Offset.zero);
    return Rect.fromLTWH(tl.dx, tl.dy, 1024 * counterScale, 1024 * counterScale);
  }

  /// Plate [i] of 6: front row left-to-right, then the back row.
  Offset plateSpot(int i) {
    final a = 0.2 + (i % 3) * 0.3;
    final b = i < 3 ? 0.3 : 0.72;
    final px = _tableTopFront + (_tableTopRight - _tableTopFront) * a + (_tableTopBack - _tableTopFront) * b;
    return _tablePx(px);
  }

  /// Draws [text] on the cart's blank side panel, skewed to follow it.
  void drawCartTitle(Canvas c, String text, Color color) {
    final start = _cartPx(_panelLeft);
    final maxW = _panelWidth * cartScale;
    final tp = TextPainterCache.get(text, 30, color);
    c.save();
    c.translate(start.dx, start.dy);
    c.transform(_skewY(_panelSlope));
    final scale = min(1.0, maxW / tp.width);
    c.scale(scale);
    tp.paint(c, Offset((maxW / scale - tp.width) / 2, -tp.height / 2));
    c.restore();
  }

  /// Draws [img] scaled to fit a [box]-sized square, centred at [center].
  static void drawFitted(Canvas c, Image img, Offset center, double box, {double opacity = 1}) {
    final k = box / max(img.width, img.height);
    final w = img.width * k, h = img.height * k;
    final paint = Paint()..filterQuality = FilterQuality.medium;
    if (opacity < 1) paint.color = Color.fromRGBO(0, 0, 0, opacity);
    c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromCenter(center: center, width: w, height: h), paint);
  }

  /// Draws a sprite with its feet at [feet], [height] world units tall.
  static void drawSprite(Canvas c, Image img, Offset feet, double height,
      {bool flip = false, double tilt = 0, Paint? paint}) {
    final w = img.width * height / img.height;
    c.save();
    c.translate(feet.dx, feet.dy);
    if (tilt != 0) c.rotate(tilt);
    if (flip) c.scale(-1, 1);
    c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromLTWH(-w / 2, -height, w, height), paint ?? (Paint()..filterQuality = FilterQuality.medium));
    c.restore();
  }
}

/// Column-major 4x4 matrix that shears y by [k] per unit of x.
Float64List _skewY(double k) => Float64List.fromList([1, k, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);

/// Draws the painted background under everything.
class ArtBackdrop extends Component {
  final Image image;
  ArtBackdrop(this.image) : super(priority: -1000000);

  @override
  void render(Canvas c) {
    c.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      const Rect.fromLTWH(0, 0, 1600, 900),
      Paint()..filterQuality = FilterQuality.medium,
    );
  }
}

/// Painted cars driving along the road in the background.
class TrafficArt extends Component {
  final List<Image> cars;
  final _rnd = Random();
  final _active = <_Car>[];
  double _next = 2;

  // The road's centre line in world units (from the painted background).
  static const _a = Offset(16, 656), _b = Offset(547, 890);

  TrafficArt(this.cars) : super(priority: 1 << 17);

  @override
  void update(double dt) {
    _next -= dt;
    if (_next <= 0) {
      _next = 4 + _rnd.nextDouble() * 6;
      final down = _rnd.nextBool();
      _active.add(_Car(down ? 0 : 1, down ? -0.6 : 1.6, (down ? 1 : -1) * (0.11 + _rnd.nextDouble() * 0.05)));
    }
    for (final car in _active) {
      car.t += car.speed * dt;
    }
    _active.removeWhere((car) => car.t < -0.8 || car.t > 1.8);
  }

  @override
  void render(Canvas c) {
    final dir = _b - _a;
    final normal = Offset(-dir.dy, dir.dx) / dir.distance;
    for (final car in _active) {
      // the car heading down-right uses the near lane, the van the far lane
      final lane = car.image == 0 ? 42.0 : -40.0;
      final p = _a + dir * car.t + normal * lane;
      final img = cars[car.image];
      c.drawOval(Rect.fromCenter(center: p + const Offset(0, -6), width: 150, height: 40),
          Paint()
            ..color = const Color(0x40000000)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
      LevelArt.drawSprite(c, img, p, 115);
    }
  }
}

class _Car {
  final int image;
  double t;
  final double speed;
  _Car(this.image, this.t, this.speed);
}
