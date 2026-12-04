import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../app_config.dart';
import '../audio/sfx.dart';
import '../services/auth_service.dart';
import '../services/cloud_save.dart';
import '../services/social.dart';
import '../state/profile.dart';

/// Shared services passed down to every screen.
class AppServices {
  final Profile profile;
  final Sfx sfx;
  final AuthService auth;
  SaveRepository repo = LocalSaveRepository();
  StreamSubscription<bool>? _premiumSub;
  String? _attachedUid;

  AppServices(this.profile, this.sfx, this.auth);

  Future<void> save() => repo.save(profile.toJson());

  SocialService? _social;

  /// Leaderboards and friends for the signed-in player.
  SocialService get social {
    final uid = auth.uid;
    if (_social?.uid != uid) _social = SocialService(uid);
    return _social!;
  }

  /// Loads the signed-in account's progress and starts watching its premium
  /// status. Safe to call again for the same account.
  Future<void> attachAccount() async {
    final uid = auth.uid;
    if (_attachedUid == uid) return;
    await _premiumSub?.cancel();
    final cloud = CloudSaveRepository(uid);
    repo = cloud;
    profile.reset();
    final saved = await cloud.load();
    if (saved != null) profile.loadJson(saved);
    _attachedUid = uid;
    _premiumSub = cloud.watchPremium().listen(profile.setPremium);
    if (saved != null) await save(); // push migrated or offline progress up
  }

  Future<void> signOut() async {
    await save();
    await _premiumSub?.cancel();
    _premiumSub = null;
    _attachedUid = null;
    repo = LocalSaveRepository();
    profile.reset();
    await auth.signOut();
  }
}

TextStyle fun(double size, {Color color = Colors.white, FontWeight weight = FontWeight.w700, List<Shadow>? shadows}) =>
    GoogleFonts.fredoka(fontSize: size, color: color, fontWeight: weight, shadows: shadows, height: 1.1);

const textShadow = [Shadow(color: Color(0x99000000), offset: Offset(0, 3), blurRadius: 0)];

String money(double v) {
  final neg = v < 0;
  v = v.abs();
  String s;
  if (v >= 1e6) {
    s = '${(v / 1e6).toStringAsFixed(v >= 1e7 ? 1 : 2)}M';
  } else if (v >= 10000) {
    s = '${(v / 1000).toStringAsFixed(1)}K';
  } else {
    final whole = v.floor().toString();
    final b = StringBuffer();
    for (var i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) b.write(',');
      b.write(whole[i]);
    }
    s = b.toString();
  }
  return '${neg ? '-' : ''}\$$s';
}

/// Lays out a screen in design units and scales it to fill the screen, with a
/// "rotate your device" message in portrait. The design is 1600x900 at
/// 16:9; wider screens (most phones are ~20:9) get extra width, taller ones
/// (tablets) extra height, so nothing is letterboxed. Layouts should anchor
/// to the edges and keep key content inside the central 1600x900.
class Stage extends StatelessWidget {
  final Widget child;
  final Color background;
  const Stage({super.key, required this.child, this.background = const Color(0xFF1B1035)});

  /// The design-unit size used for a screen of [screen] logical pixels.
  static Size designSize(Size screen) {
    final aspect = screen.width / max(1.0, screen.height);
    const maxAspect = 2.4; // beyond this (ultra-wide), letterbox
    const minAspect = 4 / 3;
    final a = aspect.clamp(minAspect, maxAspect);
    return a >= kWorldW / kWorldH ? Size(kWorldH * a, kWorldH) : Size(kWorldW, kWorldW / a);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      // The on-screen keyboard floats over the game instead of shrinking it.
      resizeToAvoidBottomInset: false,
      body: LayoutBuilder(builder: (context, box) {
        if (box.maxHeight > box.maxWidth * 1.05) {
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.screen_rotation, size: 72, color: Colors.white),
              const SizedBox(height: 16),
              Text('Turn your device sideways to play', style: fun(22), textAlign: TextAlign.center),
            ]),
          );
        }
        final d = designSize(box.biggest);
        return Center(
          child: FittedBox(
            child: SizedBox(width: d.width, height: d.height, child: child),
          ),
        );
      }),
    );
  }
}

/// A chunky, pressable 3D button.
class ChunkyButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final Color color;
  final VoidCallback? onTap;
  final double fontSize;
  final EdgeInsets padding;

  const ChunkyButton({
    super.key,
    required this.label,
    this.icon,
    this.color = const Color(0xFFFF8800),
    this.onTap,
    this.fontSize = 28,
    this.padding = const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
  });

  @override
  State<ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<ChunkyButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final base = enabled ? widget.color : const Color(0xFF9E9E9E);
    final hsl = HSLColor.fromColor(base);
    final dark = hsl.withLightness((hsl.lightness - 0.18).clamp(0, 1)).toColor();
    const depth = 7.0;
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: () => setState(() => _down = false),
      onTapUp: enabled
          ? (_) {
              setState(() => _down = false);
              widget.onTap!();
            }
          : null,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 60),
          margin: EdgeInsets.only(top: _down ? depth : 0, bottom: _down ? 0 : depth),
          decoration: BoxDecoration(
            color: base,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 3),
            boxShadow: [BoxShadow(color: dark, offset: Offset(0, _down ? 0 : depth))],
          ),
          padding: widget.padding,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (widget.icon != null) ...[
              Icon(widget.icon, color: Colors.white, size: widget.fontSize * 1.05),
              const SizedBox(width: 10),
            ],
            Text(widget.label, style: fun(widget.fontSize, shadows: textShadow)),
          ]),
        ),
      ),
    );
  }
}

/// Rounded HUD capsule.
class Pill extends StatelessWidget {
  final Widget child;
  final Color color;
  final double? width;
  const Pill({super.key, required this.child, this.color = const Color(0xE6241A4A), this.width});

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(40),
          border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 3),
          boxShadow: const [BoxShadow(color: Color(0x55000000), offset: Offset(0, 5), blurRadius: 0)],
        ),
        child: child,
      );
}

class StarsRow extends StatelessWidget {
  final double value; // 0..max, fractional allowed
  final int max;
  final double size;
  const StarsRow({super.key, required this.value, this.max = 5, this.size = 28});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(max, (i) {
        final f = (value - i).clamp(0.0, 1.0);
        return SizedBox(
          width: size,
          height: size,
          child: Stack(children: [
            Icon(Icons.star_rounded, size: size, color: Colors.white24),
            ClipRect(
              clipper: _FractionClip(f),
              child: Icon(Icons.star_rounded, size: size, color: const Color(0xFFFFD60A)),
            ),
          ]),
        );
      }),
    );
  }
}

class _FractionClip extends CustomClipper<Rect> {
  final double f;
  _FractionClip(this.f);
  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * f, size.height);
  @override
  bool shouldReclip(_FractionClip old) => old.f != f;
}

/// Big title text with a chunky 3D extrusion.
class TitleText extends StatelessWidget {
  final String text;
  final double size;
  final Color color;
  const TitleText(this.text, {super.key, this.size = 96, this.color = const Color(0xFFFFD60A)});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: TextAlign.center,
      style: fun(size, color: color, weight: FontWeight.w700, shadows: [
        for (var i = 1; i <= 8; i++) Shadow(color: const Color(0xFFD9480F), offset: Offset(0, i.toDouble())),
        const Shadow(color: Color(0x88000000), offset: Offset(0, 14), blurRadius: 10),
      ]),
    );
  }
}

/// A painted art image from assets/art/ (e.g. 'food_hotdog'), or [fallback]
/// if it is missing.
class ArtIcon extends StatelessWidget {
  final String name;
  final double size;
  final Widget fallback;
  const ArtIcon(this.name, {super.key, this.size = 48, required this.fallback});

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/art/$name.webp',
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => fallback,
      );
}
