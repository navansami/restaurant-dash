import 'dart:math';

import 'package:flutter/material.dart';

import '../app_config.dart';
import '../data/hotdog_content.dart';
import '../game/paint_utils.dart';
import 'common.dart';
import 'map_screen.dart';

/// First launch: ask the player's name. It's printed on their cart and shown
/// over their chef's head.
class StartScreen extends StatefulWidget {
  final AppServices app;
  const StartScreen({super.key, required this.app});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> with SingleTickerProviderStateMixin {
  late final _name = TextEditingController(text: widget.app.auth.suggestedName ?? '');
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(seconds: 3))
    ..repeat();

  @override
  void dispose() {
    _anim.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final app = widget.app;
    app.profile.name = name.length > 14 ? name.substring(0, 14) : name;
    await app.save();
    await app.sfx.preload();
    app.sfx.play('upgrade');
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => MapScreen(app: app)));
  }

  @override
  Widget build(BuildContext context) {
    return Stage(
      child: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.3),
            radius: 1.2,
            colors: [Color(0xFFFF9E00), Color(0xFFFF5400), Color(0xFF9D0208)],
          ),
        ),
        child: Stack(children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _anim,
              builder: (_, _) => CustomPaint(painter: FoodRain(_anim.value)),
            ),
          ),
          Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const TitleText(kGameTitle, size: 120),
              const SizedBox(height: 4),
              Text(kGameSubtitle, style: fun(34, shadows: textShadow)),
              const SizedBox(height: 50),
              Container(
                width: 720,
                padding: const EdgeInsets.all(30),
                decoration: BoxDecoration(
                  color: const Color(0xF2FFFFFF),
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: const [BoxShadow(color: Color(0x66000000), offset: Offset(0, 12), blurRadius: 0)],
                ),
                child: Column(children: [
                  Text('What\'s your name, chef?', style: fun(36, color: const Color(0xFF3A0CA3))),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _name,
                    autofocus: true,
                    maxLength: 14,
                    textAlign: TextAlign.center,
                    style: fun(40, color: const Color(0xFF241A4A)),
                    onSubmitted: (_) => _start(),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: 'Type your name',
                      hintStyle: fun(40, color: Colors.black26),
                      filled: true,
                      fillColor: const Color(0xFFFFF3E0),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 22),
                  ChunkyButton(
                    label: 'Open my first stand',
                    icon: Icons.storefront,
                    color: const Color(0xFF38B000),
                    onTap: _name.text.trim().isEmpty ? null : _start,
                  ),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Hot dogs and sodas tumbling down the title screen.
class FoodRain extends CustomPainter {
  final double t;
  FoodRain(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Random(5);
    for (var i = 0; i < 22; i++) {
      final x = r.nextDouble() * size.width;
      final speed = 0.6 + r.nextDouble() * 0.8;
      final y = ((r.nextDouble() + t * speed) % 1.0) * (size.height + 200) - 100;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * 2 * pi * (r.nextBool() ? 1 : -1) * 0.3 + i);
      drawItem(canvas, Item.values[i % 3], Offset.zero, s: 0.9 + r.nextDouble() * 0.6);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(FoodRain old) => old.t != t;
}
