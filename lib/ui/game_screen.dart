import 'dart:async';
import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../data/hotdog_content.dart';
import '../data/levels.dart';
import '../game/dough_game.dart';
import '../state/business.dart';
import 'common.dart';

class GameScreen extends StatefulWidget {
  final AppServices app;
  final LevelDef level;
  const GameScreen({super.key, required this.app, required this.level});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

enum _Panel { none, shop, pause, sell, sold, failed }

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  late Business biz;
  late DoughGame game;
  _Panel panel = _Panel.none;
  String? _toast;
  Timer? _toastTimer;
  int _soldStars = 0;
  int _soldPoints = 0;
  double _soldPrice = 0;

  AppServices get app => widget.app;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startRun(resume: true);
    app.sfx.startMusic();
  }

  void _startRun({required bool resume}) {
    final saved = app.profile.activeRun;
    if (resume && saved != null && saved['level'] == widget.level.number) {
      biz = Business.fromJson(widget.level, app.profile, saved);
    } else {
      biz = Business(widget.level, app.profile);
    }
    biz.dayClosed.addListener(_onDayClosed);
    game = DoughGame(biz: biz, profile: app.profile, sfx: app.sfx, onRunEnded: _onRunEnded);
    game.alert.addListener(_onAlert);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _saveRun();
    _toastTimer?.cancel();
    app.sfx.stopMusic();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _saveRun();
      if (panel == _Panel.none) _open(_Panel.pause);
    }
  }

  void _saveRun() {
    if (biz.outcome == RunOutcome.playing && panel != _Panel.sold) {
      app.profile.activeRun = biz.toJson();
    }
    app.save();
  }

  void _showToast(String msg, {int seconds = 4}) {
    _toastTimer?.cancel();
    setState(() => _toast = msg);
    _toastTimer = Timer(Duration(seconds: seconds), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  void _onDayClosed() {
    final d = biz.lastDay;
    if (d == null) return;
    _saveRun();
    var msg = 'Day ${d.day} closed  ·  Sales ${money(d.revenue)}  −  Supplies ${money(d.supplies)}  −  '
        'Rent ${money(d.rent)}  −  Wages ${money(d.wages)}  =  ${d.profit >= 0 ? '' : ''}${money(d.profit)}';
    if (biz.debtDays == 1 && biz.outcome == RunOutcome.playing) {
      msg = 'You\'re in debt! Get back above \$0 by the end of tomorrow or go bankrupt.';
      app.sfx.play('angry');
    }
    _showToast(msg, seconds: 5);
  }

  void _onAlert() {
    final a = game.alert.value;
    if (a != null) _showToast(a, seconds: 3);
  }

  void _onRunEnded() {
    app.profile.activeRun = null;
    app.save();
    app.sfx.play('angry');
    setState(() => panel = _Panel.failed);
  }

  void _open(_Panel p) {
    setState(() => panel = p);
    if (p == _Panel.none) {
      game.resumeEngine();
    } else {
      game.pauseEngine();
    }
  }

  void _sell() {
    _soldStars = biz.starsIfSoldNow;
    _soldPrice = biz.valuation;
    _soldPoints = app.profile.recordSale(widget.level.number, _soldPrice, _soldStars);
    app.save();
    app.sfx.stopMusic();
    app.sfx.play('fanfare', volume: 0.8);
    _open(_Panel.sold);
  }

  void _restart() {
    biz.dayClosed.removeListener(_onDayClosed);
    game.alert.removeListener(_onAlert);
    app.profile.activeRun = null;
    setState(() {
      _startRun(resume: false);
      panel = _Panel.none;
    });
    app.sfx.startMusic();
  }

  @override
  Widget build(BuildContext context) {
    return Stage(
      background: widget.level.theme.skyTop,
      child: Stack(children: [
        GameWidget(key: ObjectKey(game), game: game),
        ListenableBuilder(listenable: biz, builder: (_, _) => _hud()),
        _tutorialBanner(),
        if (_toast != null)
          Positioned(
            top: 118,
            left: 0,
            right: 0,
            child: Center(
              child: Pill(color: const Color(0xF0241A4A), child: Text(_toast!, style: fun(22))),
            ),
          ),
        if (panel == _Panel.shop) _ShopPanel(biz: biz, onBuy: game.onPurchase, onClose: () => _open(_Panel.none)),
        if (panel == _Panel.pause) _pausePanel(),
        if (panel == _Panel.sell) _sellPanel(),
        if (panel == _Panel.sold) _soldPanel(),
        if (panel == _Panel.failed) _failedPanel(),
      ]),
    );
  }

  // --------------------------------------------------------------- HUD
  Widget _hud() {
    return Stack(children: [
      Positioned(
        left: 24,
        top: 20,
        child: Pill(
          width: 260,
          color: const Color(0xF02D6A4F),
          child: Row(children: [
            const Icon(Icons.monetization_on, color: Color(0xFFFFD60A), size: 38),
            const SizedBox(width: 10),
            Text(money(biz.cash), style: fun(34, shadows: textShadow)),
          ]),
        ),
      ),
      Positioned(
        left: 300,
        top: 20,
        child: Pill(
          child: Row(children: [
            StarsRow(value: biz.rating, size: 30),
            const SizedBox(width: 8),
            Text(biz.rating.toStringAsFixed(1), style: fun(28)),
          ]),
        ),
      ),
      Positioned(
        left: 24,
        top: 98,
        child: Pill(
          width: 260,
          child: Row(children: [
            const Icon(Icons.wb_sunny_rounded, color: Color(0xFFFFBE0B), size: 28),
            const SizedBox(width: 8),
            Text('Day ${biz.day}', style: fun(24)),
            const SizedBox(width: 12),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: biz.dayTime / Business.dayLength,
                  minHeight: 12,
                  backgroundColor: Colors.white24,
                  color: const Color(0xFFFFBE0B),
                ),
              ),
            ),
          ]),
        ),
      ),
      Positioned(left: 640, top: 16, width: 520, child: _valuationBar()),
      Positioned(
        right: 24,
        top: 20,
        child: Row(children: [
          _roundButton(app.profile.musicOn ? Icons.music_note : Icons.music_off, () async {
            await app.sfx.setMusic(!app.profile.musicOn);
            app.save();
            setState(() {});
          }),
          const SizedBox(width: 12),
          _roundButton(app.profile.sfxOn ? Icons.volume_up : Icons.volume_off, () {
            app.profile.sfxOn = !app.profile.sfxOn;
            app.save();
            setState(() {});
          }),
          const SizedBox(width: 12),
          _roundButton(Icons.pause_rounded, () => _open(_Panel.pause)),
        ]),
      ),
      Positioned(left: 24, bottom: 20, child: _supplies()),
      Positioned(right: 24, bottom: 20, child: _upgradeButton()),
    ]);
  }

  Widget _valuationBar() {
    final canSell = biz.canSell;
    return Column(children: [
      Pill(
        child: Column(children: [
          Row(children: [
            Text('Business value', style: fun(20, color: Colors.white70)),
            const Spacer(),
            Text('${money(biz.valuation)} / ${money(biz.level.targetValuation)}', style: fun(22)),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Stack(children: [
              Container(height: 20, color: Colors.white12),
              FractionallySizedBox(
                widthFactor: biz.progress,
                child: Container(
                  height: 20,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(colors: [Color(0xFFFFBE0B), Color(0xFFFF5400)]),
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 6),
          Text('${tierNames[biz.tier]}  ·  Rent ${money(biz.rent)}/day  ·  Wages ${money(biz.wages)}/day',
              style: fun(17, color: Colors.white70, weight: FontWeight.w500)),
        ]),
      ),
      if (canSell) ...[
        const SizedBox(height: 10),
        _Pulse(
          child: ChunkyButton(
            label: 'SELL BUSINESS',
            icon: Icons.handshake,
            color: const Color(0xFFFFB703),
            fontSize: 26,
            onTap: () => _open(_Panel.sell),
          ),
        ),
      ],
    ]);
  }

  Widget _roundButton(IconData icon, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: const Color(0xE6241A4A),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
          ),
          child: Icon(icon, color: Colors.white, size: 34),
        ),
      );

  Widget _supplies() {
    final icons = {Supply.dogs: Icons.lunch_dining, Supply.cups: Icons.local_drink, Supply.chili: Icons.soup_kitchen};
    const art = {Supply.dogs: 'food_hotdog', Supply.cups: 'food_soda', Supply.chili: 'prop_chili'};
    return Row(
      children: [
        for (final s in Supply.values)
          if (biz.supplyUnlocked(s))
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Pill(
                color: (biz.stock[s] ?? 0) <= 3 ? const Color(0xF0C1121F) : const Color(0xE6241A4A),
                child: Row(children: [
                  ArtIcon(art[s]!, size: 46, fallback: Icon(icons[s], color: Colors.white, size: 34)),
                  const SizedBox(width: 8),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.label, style: fun(16, color: Colors.white70)),
                    Text('${biz.stock[s]}', style: fun(30)),
                  ]),
                  const SizedBox(width: 12),
                  ChunkyButton(
                    label: '+${s.packSize}  ${money(s.packCost)}',
                    color: const Color(0xFF00A6FB),
                    fontSize: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    onTap: biz.cash >= s.packCost
                        ? () {
                            if (biz.restock(s)) app.sfx.play('coin', volume: 0.3);
                          }
                        : null,
                  ),
                ]),
              ),
            ),
      ],
    );
  }

  Widget _upgradeButton() {
    final affordable = hotdogUpgrades.where((u) {
      final c = biz.nextCost(u);
      return c != null && biz.isVisible(u) && !biz.isLockedTier(u) && biz.cash >= c;
    }).length;
    return Stack(clipBehavior: Clip.none, children: [
      ChunkyButton(
        label: 'UPGRADES',
        icon: Icons.rocket_launch,
        color: const Color(0xFFFF5400),
        fontSize: 32,
        onTap: () => _open(_Panel.shop),
      ),
      if (affordable > 0)
        Positioned(
          right: -10,
          top: -14,
          child: Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFF38B000),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
            ),
            child: Text('$affordable', style: fun(22)),
          ),
        ),
    ]);
  }

  Widget _tutorialBanner() {
    return ValueListenableBuilder<int>(
      valueListenable: game.tutorial,
      builder: (_, step, _) {
        if (step < 0) return const SizedBox.shrink();
        const texts = [
          'Tap the grill to cook a hot dog!',
          'When it glows, tap it to move it to the counter. Don\'t let it burn!',
          'Now tap the customer to serve them!',
          'Nice! Serve fast for big tips. Use UPGRADES to grow, and keep supplies stocked.',
        ];
        return Positioned(
          bottom: 130,
          left: 0,
          right: 0,
          child: Center(
            child: Pill(
              color: const Color(0xF0FF5400),
              child: Text(texts[step], style: fun(28, shadows: textShadow)),
            ),
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------ panels
  Widget _modal({required Widget child, double width = 760}) => Container(
        color: const Color(0x99000000),
        alignment: Alignment.center,
        child: Container(
          width: width,
          padding: const EdgeInsets.all(40),
          decoration: BoxDecoration(
            color: const Color(0xFF241A4A),
            borderRadius: BorderRadius.circular(36),
            border: Border.all(color: const Color(0xFFFFD60A), width: 5),
            boxShadow: const [BoxShadow(color: Color(0x88000000), offset: Offset(0, 14))],
          ),
          child: child,
        ),
      );

  Widget _pausePanel() => _modal(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const TitleText('Paused', size: 72),
          const SizedBox(height: 16),
          Text('Day ${biz.day}  ·  ${biz.served} served  ·  ${biz.angry} walked out', style: fun(24)),
          const SizedBox(height: 30),
          ChunkyButton(label: 'Resume', icon: Icons.play_arrow_rounded, color: const Color(0xFF38B000),
              onTap: () => _open(_Panel.none)),
          const SizedBox(height: 16),
          ChunkyButton(
            label: 'Save & exit to map',
            icon: Icons.map_rounded,
            color: const Color(0xFF00A6FB),
            onTap: () => Navigator.of(context).pop(),
          ),
        ]),
      );

  Widget _sellPanel() {
    final stars = biz.starsIfSoldNow;
    final points = (biz.valuation / 500).floor() + stars * 5;
    return _modal(
      width: 900,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const TitleText('Sell the business?', size: 60),
        const SizedBox(height: 16),
        Text('A buyer offers ${money(biz.valuation)} for your ${tierNames[biz.tier]}.', style: fun(28)),
        const SizedBox(height: 18),
        StarsRow(value: stars.toDouble(), max: 3, size: 70),
        const SizedBox(height: 12),
        Text('You\'ll earn $points Mogul Points.', style: fun(24, color: const Color(0xFFFFD60A))),
        const SizedBox(height: 14),
        Text(
          stars == 3
              ? 'Gold! A legendary run.'
              : stars == 2
                  ? 'For Gold: reach a 4.7 rating and sell by day ${biz.level.parDays} (now day ${biz.day}).'
                  : 'For Silver: get your rating to 4.2. For Gold: 4.7 by day ${biz.level.parDays}.',
          textAlign: TextAlign.center,
          style: fun(22, color: Colors.white70, weight: FontWeight.w500),
        ),
        const SizedBox(height: 30),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          ChunkyButton(label: 'Keep growing', color: const Color(0xFF00A6FB), onTap: () => _open(_Panel.none)),
          const SizedBox(width: 24),
          ChunkyButton(label: 'SELL', icon: Icons.handshake, color: const Color(0xFF38B000), onTap: _sell),
        ]),
      ]),
    );
  }

  Widget _soldPanel() => Stack(children: [
        _modal(
          width: 920,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const TitleText('SOLD!', size: 100),
            const SizedBox(height: 8),
            Text('${app.profile.name}\'s ${widget.level.business} sold for ${money(_soldPrice)}', style: fun(30)),
            const SizedBox(height: 20),
            _StarReveal(stars: _soldStars),
            const SizedBox(height: 16),
            Text('+$_soldPoints Mogul Points', style: fun(34, color: const Color(0xFFFFD60A))),
            const SizedBox(height: 10),
            Text(
              'Next up: ${levels.length > widget.level.number ? levels[widget.level.number].business : 'Legend status'}. '
              'Spend Mogul Points in the Mogul Tree to start stronger.',
              textAlign: TextAlign.center,
              style: fun(22, color: Colors.white70, weight: FontWeight.w500),
            ),
            const SizedBox(height: 30),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              ChunkyButton(label: 'Play again', color: const Color(0xFF00A6FB), onTap: _restart),
              const SizedBox(width: 24),
              ChunkyButton(
                label: 'To the map',
                icon: Icons.map_rounded,
                color: const Color(0xFF38B000),
                onTap: () => Navigator.of(context).pop(),
              ),
            ]),
          ]),
        ),
        const IgnorePointer(child: _Confetti()),
      ]);

  Widget _failedPanel() {
    final bankrupt = biz.outcome == RunOutcome.bankrupt;
    return _modal(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        TitleText(bankrupt ? 'Bankrupt!' : 'Shut down!', size: 80, color: const Color(0xFFFF6B6B)),
        const SizedBox(height: 16),
        Text(
          bankrupt
              ? 'You were in debt two days in a row. Watch rent and wages, and keep supplies stocked.'
              : 'Too many angry customers. Your rating dropped to 1 star.',
          textAlign: TextAlign.center,
          style: fun(26),
        ),
        const SizedBox(height: 30),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          ChunkyButton(label: 'Map', icon: Icons.map_rounded, color: const Color(0xFF00A6FB),
              onTap: () => Navigator.of(context).pop()),
          const SizedBox(width: 24),
          ChunkyButton(label: 'Try again', icon: Icons.refresh, color: const Color(0xFF38B000), onTap: _restart),
        ]),
      ]),
    );
  }
}

/// The upgrade shop: business tiers, equipment and staff.
class _ShopPanel extends StatefulWidget {
  final Business biz;
  final VoidCallback onBuy;
  final VoidCallback onClose;
  const _ShopPanel({required this.biz, required this.onBuy, required this.onClose});

  @override
  State<_ShopPanel> createState() => _ShopPanelState();
}

class _ShopPanelState extends State<_ShopPanel> {
  UpgradeKind tab = UpgradeKind.tier;

  @override
  Widget build(BuildContext context) {
    final biz = widget.biz;
    final items = hotdogUpgrades.where((u) => u.kind == tab).toList();
    return Stack(children: [
      GestureDetector(onTap: widget.onClose, child: Container(color: const Color(0x66000000))),
      Positioned(
        right: 0,
        top: 0,
        bottom: 0,
        width: 720,
        child: Container(
          padding: const EdgeInsets.fromLTRB(30, 28, 30, 20),
          decoration: const BoxDecoration(
            color: Color(0xFF241A4A),
            borderRadius: BorderRadius.horizontal(left: Radius.circular(36)),
            border: Border(left: BorderSide(color: Color(0xFFFFD60A), width: 5)),
          ),
          child: ListenableBuilder(
            listenable: biz,
            builder: (_, _) => Column(children: [
              Row(children: [
                const TitleText('Upgrades', size: 52),
                const Spacer(),
                Pill(
                  color: const Color(0xF02D6A4F),
                  child: Text(money(biz.cash), style: fun(28)),
                ),
                const SizedBox(width: 12),
                ChunkyButton(label: '✕', color: const Color(0xFFE63946), fontSize: 24, onTap: widget.onClose),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                _tab('Business', UpgradeKind.tier),
                _tab('Equipment', UpgradeKind.equipment),
                _tab('Staff', UpgradeKind.staff),
              ]),
              const SizedBox(height: 14),
              Expanded(
                child: ListView(children: [for (final u in items) _card(u)]),
              ),
            ]),
          ),
        ),
      ),
    ]);
  }

  Widget _tab(String label, UpgradeKind k) {
    final on = tab == k;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => tab = k),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? const Color(0xFFFF5400) : Colors.white10,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(label, style: fun(24)),
        ),
      ),
    );
  }

  /// Painted pictures for shop items (others use their icon).
  static const _upgradeArt = {
    'tier2': 'l1_cart_t2', 'tier3': 'l1_cart_t3', 'tier4': 'l1_cart_t4',
    'cook': 'staff_cook', 'server': 'staff_server', 'fizz': 'staff_fizz',
    'grill': 'food_grilled', 'counter': 'l1_counter', 'premium': 'food_chilidog',
  };

  Widget _card(UpgradeDef u) {
    final biz = widget.biz;
    final visible = biz.isVisible(u);
    final maxed = biz.isMaxed(u);
    final cost = biz.nextCost(u);
    final lockedTier = biz.isLockedTier(u) && !maxed;
    final level = u.kind == UpgradeKind.tier ? (maxed ? 1 : 0) : biz.lvl(u.id);
    String? lockText;
    if (!visible) lockText = 'Needs ${tierNames[u.requiresTier]}';
    if (lockedTier) lockText = 'Needs ${tierNames[u.requiresTier]} first';
    final canBuy = !maxed && lockText == null && cost != null && biz.cash >= cost;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: maxed ? const Color(0x3338B000) : Colors.white10,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: canBuy ? const Color(0xFFFFD60A) : Colors.white24, width: 2),
      ),
      child: Row(children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: lockText != null ? Colors.white12 : const Color(0xFFFF8800),
            shape: BoxShape.circle,
          ),
          child: lockText == null && _upgradeArt.containsKey(u.id)
              ? Padding(
                  padding: const EdgeInsets.all(5),
                  child: ArtIcon(_upgradeArt[u.id]!, size: 54, fallback: Icon(u.icon, color: Colors.white, size: 34)),
                )
              : Icon(lockText != null ? Icons.lock : u.icon, color: Colors.white, size: 34),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(u.name, style: fun(24)),
            const SizedBox(height: 2),
            Text(
              lockText ?? (u.wage > 0 ? '${u.description}  Wage ${money(u.wage)}/day.' : u.description),
              style: fun(17, color: Colors.white70, weight: FontWeight.w500),
            ),
            if (u.maxLevel > 1)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: List.generate(
                    u.maxLevel,
                    (i) => Container(
                      width: 16,
                      height: 16,
                      margin: const EdgeInsets.only(right: 5),
                      decoration: BoxDecoration(
                        color: i < level ? const Color(0xFFFFD60A) : Colors.white12,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 170,
          child: ChunkyButton(
            label: maxed ? (u.kind == UpgradeKind.staff ? 'HIRED' : 'OWNED') : money(cost ?? 0),
            color: const Color(0xFF38B000),
            fontSize: 22,
            onTap: canBuy
                ? () {
                    if (biz.buy(u)) {
                      widget.onBuy();
                      setState(() {});
                    }
                  }
                : null,
          ),
        ),
      ]),
    );
  }
}

class _Pulse extends StatefulWidget {
  final Widget child;
  const _Pulse({required this.child});
  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
        scale: Tween(begin: 0.95, end: 1.07).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
        child: widget.child,
      );
}

/// Stars pop in one at a time.
class _StarReveal extends StatefulWidget {
  final int stars;
  const _StarReveal({required this.stars});
  @override
  State<_StarReveal> createState() => _StarRevealState();
}

class _StarRevealState extends State<_StarReveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..forward();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const labels = ['Bronze', 'Silver', 'Gold'];
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(3, (i) {
          final start = i * 0.3;
          final k = ((_c.value - start) / 0.3).clamp(0.0, 1.0);
          final earned = i < widget.stars;
          final scale = earned ? Curves.elasticOut.transform(k) : 1.0;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(children: [
              Transform.scale(
                scale: scale,
                child: Icon(Icons.star_rounded, size: 110,
                    color: earned ? const Color(0xFFFFD60A) : Colors.white24),
              ),
              Text(labels[i], style: fun(20, color: earned ? Colors.white : Colors.white38)),
            ]),
          );
        }),
      ),
    );
  }
}

class _Confetti extends StatefulWidget {
  const _Confetti();
  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AnimatedBuilder(animation: _c, builder: (_, _) => CustomPaint(size: Size.infinite, painter: _ConfettiPainter(_c.value)));
}

class _ConfettiPainter extends CustomPainter {
  final double t;
  _ConfettiPainter(this.t);
  static const _colors = [Color(0xFFFFD60A), Color(0xFFFF4D6D), Color(0xFF4CC9F0), Color(0xFF80ED99), Color(0xFFB5179E)];

  @override
  void paint(Canvas canvas, Size size) {
    final r = Random(9);
    for (var i = 0; i < 90; i++) {
      final x = r.nextDouble() * size.width + sin(t * 2 * pi + i) * 30;
      final y = ((r.nextDouble() + t * (0.5 + r.nextDouble())) % 1.0) * size.height;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * 10 + i);
      canvas.drawRect(const Rect.fromLTWH(-6, -3, 12, 6), Paint()..color = _colors[i % _colors.length]);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => true;
}
