import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/cache.dart';
import 'package:flame/components.dart';

import 'paint_utils.dart';

/// Painted art for a level. When present, it replaces the code-drawn
/// scenery, cart and people. All positions here are in world units, where
/// the background covers the 1600x900 core view.
class LevelArt {
  final Image background;
  final Image cart;
  final Image chef;
  final Image counter;
  final List<Image> people;

  LevelArt(this.background, this.cart, this.chef, this.counter, this.people);

  // Street layout for this background (floor units; see customers.dart).
  static const sidewalkV = 385.0;
  static const queueV = 295.0;

  /// The owner chef stands behind the griddle.
  static const chefUV = (-130.0, -10.0);

  static Future<LevelArt?> loadLevel1(Images images) async {
    try {
      final loaded = await Future.wait([
        images.load('l1_background.jpg'),
        images.load('l1_cart.webp'),
        images.load('chef.webp'),
        images.load('l1_counter.webp'),
        for (var i = 0; i < 4; i++) images.load('person$i.webp'),
      ]);
      return LevelArt(loaded[0], loaded[1], loaded[2], loaded[3], loaded.sublist(4));
    } catch (_) {
      return null; // fall back to code-drawn art
    }
  }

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
