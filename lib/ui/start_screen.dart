import 'package:flutter/material.dart';

import '../app_config.dart';
import 'common.dart';
import 'map_screen.dart';
import 'title_backdrop.dart';

/// First launch: ask the player's name. It's printed on their cart and shown
/// over their chef's head.
class StartScreen extends StatefulWidget {
  final AppServices app;
  const StartScreen({super.key, required this.app});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  late final _name = TextEditingController(text: widget.app.auth.suggestedName ?? '');

  @override
  void dispose() {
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
    // Kept in the top half so the on-screen keyboard never covers it.
    return Stage(
      child: TitleBackdrop(
        image: const AssetImage('assets/art/title_keyart.jpg'),
        child: Column(children: [
          const SizedBox(height: 40),
          const TitleText(kGameTitle, size: 84),
          const SizedBox(height: 22),
          GlassCard(
            width: 760,
            child: Column(children: [
              Text("What's your name, chef?", style: fun(38, color: const Color(0xFF3A0CA3))),
              const SizedBox(height: 4),
              Text('It goes on your cart, your sign and the leaderboards.',
                  style: fun(20, color: const Color(0xFF6B5B95), weight: FontWeight.w500)),
              const SizedBox(height: 18),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _name,
                    autofocus: true,
                    maxLength: 14,
                    textAlign: TextAlign.center,
                    textCapitalization: TextCapitalization.words,
                    style: fun(38, color: const Color(0xFF241A4A)),
                    onSubmitted: (_) => _start(),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: 'Type your name',
                      hintStyle: fun(38, color: Colors.black26),
                      filled: true,
                      fillColor: const Color(0xFFFFF3E0),
                      contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                ChunkyButton(
                  label: "Let's cook!",
                  icon: Icons.storefront,
                  color: const Color(0xFF38B000),
                  onTap: _name.text.trim().isEmpty ? null : _start,
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
