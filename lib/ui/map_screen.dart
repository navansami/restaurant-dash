import 'package:flutter/material.dart';

import '../app_config.dart';
import '../data/levels.dart';
import '../state/profile.dart';
import '../services/social.dart';
import 'account_panel.dart';
import 'common.dart';
import 'game_screen.dart';
import 'social_panels.dart';

/// The rags-to-riches journey: all 10 businesses, stars earned and the
/// Mogul Points prestige tree.
class MapScreen extends StatefulWidget {
  final AppServices app;
  const MapScreen({super.key, required this.app});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  bool _showPerks = false;
  bool _showAccount = false;
  bool _showRankings = false;
  bool _showFriends = false;

  void _openFriends() => setState(() => _showFriends = true);

  Profile get profile => widget.app.profile;

  Future<void> _play(LevelDef level) async {
    await widget.app.sfx.preload();
    widget.app.sfx.play('pop');
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GameScreen(app: widget.app, level: level)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Stage(
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF3A0CA3), Color(0xFF7209B7), Color(0xFFF72585)],
          ),
        ),
        child: Stack(children: [
          Positioned(
            left: 50,
            top: 36,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const TitleText(kGameTitle, size: 64),
              const SizedBox(height: 6),
              Text('Chef ${profile.name}\'s road from a cart to a Golden Star', style: fun(26, shadows: textShadow)),
            ]),
          ),
          Positioned(
            right: 50,
            top: 44,
            child: Row(children: [
              AccountButton(app: widget.app, onTap: () => setState(() => _showAccount = true)),
              const SizedBox(width: 16),
              Pill(
                child: Row(children: [
                  const Icon(Icons.star_rounded, color: Color(0xFFFFD60A), size: 32),
                  const SizedBox(width: 8),
                  Text('${profile.totalStars} / 30', style: fun(28)),
                ]),
              ),
              const SizedBox(width: 16),
              ChunkyButton(
                label: 'Mogul Tree  ·  ${profile.mogulPoints} MP',
                icon: Icons.account_tree,
                color: const Color(0xFF7B2CBF),
                fontSize: 24,
                onTap: () => setState(() => _showPerks = true),
              ),
            ]),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 200,
            height: 560,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 20),
              itemCount: levels.length,
              separatorBuilder: (_, _) => const SizedBox(width: 28),
              itemBuilder: (_, i) => _LevelCard(
                level: levels[i],
                profile: profile,
                onPlay: () => _play(levels[i]),
              ),
            ),
          ),
          Positioned(
            left: 50,
            right: 50,
            bottom: 34,
            child: Row(children: [
              ChunkyButton(
                label: 'Rankings',
                icon: Icons.emoji_events_rounded,
                color: const Color(0xFFFFB703),
                fontSize: 24,
                onTap: () => setState(() => _showRankings = true),
              ),
              const SizedBox(width: 16),
              _friendsButton(),
              const SizedBox(width: 30),
              Expanded(
                child: Text(
                  'Grow each business until its value hits the target, then SELL it to unlock the next. '
                  'Bronze: sell. Silver: 4.2+ rating. Gold: 4.7+ rating within the par days.',
                  style: fun(19, color: Colors.white70, weight: FontWeight.w500),
                ),
              ),
            ]),
          ),
          if (_showPerks)
            _PerkTree(
              app: widget.app,
              onClose: () => setState(() => _showPerks = false),
            ),
          if (_showRankings) RankingsPanel(app: widget.app, onClose: () => setState(() => _showRankings = false)),
          if (_showFriends) FriendsPanel(app: widget.app, onClose: () => setState(() => _showFriends = false)),
          if (_showAccount)
            AccountPanel(
              app: widget.app,
              onClose: () => setState(() => _showAccount = false),
            ),
        ]),
      ),
    );
  }
}

extension on _MapScreenState {
  Widget _friendsButton() => StreamBuilder<List<FriendRequest>>(
        stream: widget.app.social.incoming(),
        builder: (context, snap) {
          final n = snap.data?.length ?? 0;
          return Stack(clipBehavior: Clip.none, children: [
            ChunkyButton(
              label: 'Friends',
              icon: Icons.group_rounded,
              color: const Color(0xFF00A6FB),
              fontSize: 24,
              onTap: _openFriends,
            ),
            if (n > 0)
              Positioned(
                right: -10,
                top: -12,
                child: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE63946),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                  child: Text('$n', style: fun(18)),
                ),
              ),
          ]);
        },
      );
}

class _LevelCard extends StatelessWidget {
  final LevelDef level;
  final Profile profile;
  final VoidCallback onPlay;
  const _LevelCard({required this.level, required this.profile, required this.onPlay});

  @override
  Widget build(BuildContext context) {
    final unlocked = profile.isUnlocked(level.number);
    final stars = profile.stars[level.number] ?? 0;
    final run = profile.activeRun;
    final resuming = run != null && run['level'] == level.number;
    final t = level.theme;
    return Opacity(
      opacity: unlocked ? 1 : 0.75,
      child: Container(
        width: 300,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [t.skyTop, t.skyBottom, t.ground],
          ),
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: Colors.white, width: 5),
          boxShadow: const [BoxShadow(color: Color(0x66000000), offset: Offset(0, 12))],
        ),
        child: Stack(children: [
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 54,
                  height: 54,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: t.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                  child: Text('${level.number}', style: fun(28, shadows: textShadow)),
                ),
                const Spacer(),
                StarsRow(value: stars.toDouble(), max: 3, size: 34),
              ]),
              const SizedBox(height: 16),
              Center(
                child: Container(
                  width: 130,
                  height: 130,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.85),
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: t.accent.withValues(alpha: 0.6), blurRadius: 24)],
                  ),
                  child: level.art != null
                      ? Padding(
                          padding: const EdgeInsets.all(8),
                          child: ArtIcon(level.art!, size: 114, fallback: Icon(level.icon, size: 80, color: t.accent)),
                        )
                      : Icon(level.icon, size: 80, color: t.accent),
                ),
              ),
              const SizedBox(height: 18),
              Text(level.business, style: fun(32, color: const Color(0xFF241A4A))),
              const SizedBox(height: 4),
              Text(level.location, style: fun(20, color: const Color(0xFF3A3A5A), weight: FontWeight.w500)),
              const SizedBox(height: 8),
              Text(level.tagline, style: fun(18, color: const Color(0xFF555577), weight: FontWeight.w400)),
              const Spacer(),
              Text('Target value: ${money(level.targetValuation)}',
                  style: fun(18, color: const Color(0xFF241A4A), weight: FontWeight.w600)),
              const SizedBox(height: 10),
              if (unlocked && level.playable)
                Center(
                  child: ChunkyButton(
                    label: resuming ? 'Continue · Day ${run['day']}' : (stars > 0 ? 'Play again' : 'Play'),
                    icon: Icons.play_arrow_rounded,
                    color: const Color(0xFF38B000),
                    fontSize: 24,
                    onTap: onPlay,
                  ),
                )
              else
                Center(
                  child: Pill(
                    color: const Color(0xCC241A4A),
                    child: Text(unlocked ? 'Coming soon' : 'Sell the previous business',
                        style: fun(18)),
                  ),
                ),
            ]),
          ),
          if (!unlocked)
            const Positioned(
              right: 18,
              top: 90,
              child: Icon(Icons.lock_rounded, size: 46, color: Color(0xFF241A4A)),
            ),
        ]),
      ),
    );
  }
}

/// Spend Mogul Points on permanent perks that apply to every business.
class _PerkTree extends StatefulWidget {
  final AppServices app;
  final VoidCallback onClose;
  const _PerkTree({required this.app, required this.onClose});

  @override
  State<_PerkTree> createState() => _PerkTreeState();
}

class _PerkTreeState extends State<_PerkTree> {
  @override
  Widget build(BuildContext context) {
    final p = widget.app.profile;
    return Container(
      color: const Color(0xAA000000),
      alignment: Alignment.center,
      child: Container(
        width: 1100,
        padding: const EdgeInsets.all(36),
        decoration: BoxDecoration(
          color: const Color(0xFF241A4A),
          borderRadius: BorderRadius.circular(36),
          border: Border.all(color: const Color(0xFFFFD60A), width: 5),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            const TitleText('Mogul Tree', size: 56),
            const Spacer(),
            Pill(
              color: const Color(0xFF7B2CBF),
              child: Text('${p.mogulPoints} Mogul Points', style: fun(28)),
            ),
            const SizedBox(width: 16),
            ChunkyButton(label: 'Close', color: const Color(0xFFE63946), fontSize: 22, onTap: widget.onClose),
          ]),
          const SizedBox(height: 8),
          Text('Perks are permanent and apply to every business you build.',
              style: fun(22, color: Colors.white70, weight: FontWeight.w500)),
          const SizedBox(height: 24),
          for (final perk in perks) _row(perk, p),
        ]),
      ),
    );
  }

  Widget _row(PerkDef perk, Profile p) {
    final lvl = p.perk(perk.id);
    final maxed = lvl >= perk.maxLevel;
    final cost = perk.costFor(lvl);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Container(
          width: 64,
          height: 64,
          decoration: const BoxDecoration(color: Color(0xFF7B2CBF), shape: BoxShape.circle),
          child: Icon(perk.icon, color: Colors.white, size: 36),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(perk.name, style: fun(28)),
            Text(perk.description, style: fun(20, color: Colors.white70, weight: FontWeight.w500)),
          ]),
        ),
        Row(
          children: List.generate(
            perk.maxLevel,
            (i) => Container(
              width: 22,
              height: 22,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: i < lvl ? const Color(0xFFFFD60A) : Colors.white12,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
        const SizedBox(width: 20),
        SizedBox(
          width: 190,
          child: ChunkyButton(
            label: maxed ? 'MAX' : '$cost MP',
            color: const Color(0xFF38B000),
            fontSize: 22,
            onTap: maxed || p.mogulPoints < cost
                ? null
                : () {
                    if (p.buyPerk(perk)) {
                      widget.app.sfx.play('upgrade');
                      widget.app.save();
                      setState(() {});
                    }
                  },
          ),
        ),
      ]),
    );
  }
}
