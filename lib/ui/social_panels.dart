import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/levels.dart';
import '../services/social.dart';
import 'common.dart';

const _panelColor = Color(0xFF241A4A);
const _gold = Color(0xFFFFD60A);

/// Shared frame for the social overlays: dimmed backdrop, rounded panel,
/// title and close button.
class _Overlay extends StatelessWidget {
  final String title;
  final VoidCallback onClose;
  final Widget child;
  final List<Widget> actions;
  const _Overlay({required this.title, required this.onClose, required this.child, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xAA000000),
      alignment: Alignment.center,
      child: Container(
        width: 1180,
        height: 800,
        padding: const EdgeInsets.fromLTRB(34, 26, 34, 26),
        decoration: BoxDecoration(
          color: _panelColor,
          borderRadius: BorderRadius.circular(36),
          border: Border.all(color: _gold, width: 5),
          boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 40, offset: Offset(0, 16))],
        ),
        child: Column(children: [
          Row(children: [
            TitleText(title, size: 54),
            const Spacer(),
            ...actions,
            const SizedBox(width: 14),
            ChunkyButton(label: 'Close', color: const Color(0xFFE63946), fontSize: 22, onTap: onClose),
          ]),
          const SizedBox(height: 14),
          Expanded(child: child),
        ]),
      ),
    );
  }
}

/// Toggle chip used for tabs and filters.
class _Chip extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  final IconData? icon;
  const _Chip(this.label, {required this.on, required this.onTap, this.icon});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
        decoration: BoxDecoration(
          color: on ? const Color(0xFFFF8800) : Colors.white10,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: on ? Colors.white : Colors.white24, width: 2),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, color: Colors.white, size: 22), const SizedBox(width: 6)],
          Text(label, style: fun(21)),
        ]),
      ),
    );
  }
}

Color avatarColor(String uid) {
  const colors = [
    Color(0xFFFF5400), Color(0xFF7B2CBF), Color(0xFF2D6A4F), Color(0xFF0077B6),
    Color(0xFFD62828), Color(0xFFE85D04), Color(0xFF3A0CA3), Color(0xFF008F7A),
  ];
  return colors[uid.hashCode.abs() % colors.length];
}

class Avatar extends StatelessWidget {
  final PlayerCard p;
  final double size;
  const Avatar(this.p, {super.key, this.size = 52});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: avatarColor(p.uid),
          shape: BoxShape.circle,
          border: Border.all(color: p.legendary ? _gold : Colors.white, width: 3),
        ),
        child: Text(p.name.isEmpty ? '?' : p.name[0].toUpperCase(), style: fun(size * 0.5)),
      );
}

String metricText(RankMetric m, PlayerCard p) => switch (m) {
      RankMetric.empire => money(p.bestSaleTotal),
      RankMetric.stars => '${p.totalStars} ★',
      RankMetric.mogul => '${p.mogulPoints} MP',
    };

// =================================================================== RANKS
class RankingsPanel extends StatefulWidget {
  final AppServices app;
  final VoidCallback onClose;
  const RankingsPanel({super.key, required this.app, required this.onClose});

  @override
  State<RankingsPanel> createState() => _RankingsPanelState();
}

class _RankingsPanelState extends State<RankingsPanel> {
  bool _friendsOnly = false;
  RankMetric _metric = RankMetric.empire;
  late Future<_Board> _board = _load();
  PlayerCard? _viewing;

  SocialService get social => widget.app.social;

  Future<_Board> _load() async {
    final me = await social.card(social.uid);
    if (_friendsOnly) {
      final ids = await social.friendIds().first;
      final cards = await social.cards({...ids, social.uid});
      cards.sort((a, b) => b.value(_metric).compareTo(a.value(_metric)));
      return _Board(cards, null, me);
    }
    final top = await social.topPlayers(_metric);
    int? myRank;
    if (me != null && !top.any((c) => c.uid == me.uid)) myRank = await social.rankOf(_metric, me.value(_metric));
    return _Board(top, myRank, me);
  }

  void _reload() => setState(() => _board = _load());

  @override
  Widget build(BuildContext context) {
    if (_viewing != null) {
      return PlayerProfile(app: widget.app, player: _viewing!, onClose: () => setState(() => _viewing = null));
    }
    return _Overlay(
      title: 'Rankings',
      onClose: widget.onClose,
      child: Column(children: [
        Row(children: [
          _Chip('Everyone', icon: Icons.public, on: !_friendsOnly, onTap: () {
            _friendsOnly = false;
            _reload();
          }),
          const SizedBox(width: 10),
          _Chip('Friends', icon: Icons.group, on: _friendsOnly, onTap: () {
            _friendsOnly = true;
            _reload();
          }),
          const Spacer(),
          for (final m in RankMetric.values) ...[
            _Chip(m.label, on: _metric == m, onTap: () {
              _metric = m;
              _reload();
            }),
            const SizedBox(width: 8),
          ],
        ]),
        const SizedBox(height: 16),
        Expanded(
          child: FutureBuilder<_Board>(
            future: _board,
            builder: (context, snap) {
              if (snap.hasError) return _message('Couldn\'t load the rankings. Check your connection.');
              if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _gold));
              final b = snap.data!;
              if (b.rows.isEmpty) {
                return _message(_friendsOnly
                    ? 'No friends yet. Add some from the Friends button on the map!'
                    : 'No one is ranked yet. Be the first!');
              }
              return Column(children: [
                Expanded(
                  child: ListView.builder(
                    itemCount: b.rows.length,
                    itemBuilder: (_, i) => _row(i + 1, b.rows[i]),
                  ),
                ),
                if (b.myRank != null && b.me != null) ...[
                  const Divider(color: Colors.white24, height: 20),
                  _row(b.myRank!, b.me!),
                ],
              ]);
            },
          ),
        ),
      ]),
    );
  }

  Widget _message(String text) =>
      Center(child: Text(text, textAlign: TextAlign.center, style: fun(26, color: Colors.white70)));

  Widget _row(int rank, PlayerCard p) {
    final me = p.uid == social.uid;
    final medal = switch (rank) { 1 => _gold, 2 => const Color(0xFFCED4DA), 3 => const Color(0xFFE09F3E), _ => null };
    return GestureDetector(
      onTap: me ? null : () => setState(() => _viewing = p),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: me ? const Color(0x55FF8800) : Colors.white10,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: me ? const Color(0xFFFF8800) : Colors.transparent, width: 2),
        ),
        child: Row(children: [
          SizedBox(
            width: 70,
            child: medal != null
                ? Icon(Icons.emoji_events_rounded, color: medal, size: 40)
                : Text('#$rank', style: fun(26, color: Colors.white70)),
          ),
          Avatar(p),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(me ? '${p.name} (you)' : p.name, overflow: TextOverflow.ellipsis, style: fun(26))),
                if (p.legendary) ...[const SizedBox(width: 8), const Icon(Icons.auto_awesome, color: _gold, size: 24)],
              ]),
              Text('${p.levelsSold} of ${levels.length} businesses sold',
                  style: fun(17, color: Colors.white60, weight: FontWeight.w500)),
            ]),
          ),
          if (medal != null) Text('#$rank  ', style: fun(22, color: medal)),
          Text(metricText(_metric, p), style: fun(28, color: _gold)),
        ]),
      ),
    );
  }
}

class _Board {
  final List<PlayerCard> rows;
  final int? myRank;
  final PlayerCard? me;
  _Board(this.rows, this.myRank, this.me);
}

// ================================================================= FRIENDS
class FriendsPanel extends StatefulWidget {
  final AppServices app;
  final VoidCallback onClose;
  const FriendsPanel({super.key, required this.app, required this.onClose});

  @override
  State<FriendsPanel> createState() => _FriendsPanelState();
}

class _FriendsPanelState extends State<FriendsPanel> {
  final _query = TextEditingController();
  Future<List<PlayerCard>>? _results;
  PlayerCard? _viewing;
  String? _toast;

  SocialService get social => widget.app.social;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _search() {
    if (_query.text.trim().isEmpty) return;
    setState(() => _results = social.search(_query.text));
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    try {
      await action();
      if (mounted) setState(() => _toast = done);
    } catch (e) {
      if (mounted) setState(() => _toast = 'That didn\'t work. Try again in a moment.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_viewing != null) {
      return PlayerProfile(app: widget.app, player: _viewing!, onClose: () => setState(() => _viewing = null));
    }
    return _Overlay(
      title: 'Friends',
      onClose: widget.onClose,
      actions: [_codeBadge()],
      child: StreamBuilder<List<String>>(
        stream: social.friendIds(),
        builder: (context, friendsSnap) {
          final friendIds = friendsSnap.data ?? const <String>[];
          return StreamBuilder<List<FriendRequest>>(
            stream: social.outgoing(),
            builder: (context, outSnap) {
              final sentTo = {for (final r in outSnap.data ?? const <FriendRequest>[]) r.to};
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: _findColumn(friendIds.toSet(), sentTo)),
                const SizedBox(width: 26),
                Expanded(child: _listsColumn(friendIds, outSnap.data ?? const [])),
              ]);
            },
          );
        },
      ),
    );
  }

  Widget _codeBadge() => GestureDetector(
        onTap: () {
          Clipboard.setData(ClipboardData(text: social.myCode));
          setState(() => _toast = 'Your friend code ${social.myCode} was copied.');
        },
        child: Pill(
          color: const Color(0xFF3A0CA3),
          child: Row(children: [
            Text('Your code ', style: fun(20, color: Colors.white70)),
            Text(social.myCode, style: fun(28, color: _gold)),
            const SizedBox(width: 8),
            const Icon(Icons.copy_rounded, color: Colors.white, size: 22),
          ]),
        ),
      );

  Widget _findColumn(Set<String> friends, Set<String> sentTo) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Find chefs', style: fun(30)),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: TextField(
            controller: _query,
            style: fun(24, color: const Color(0xFF241A4A)),
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              hintText: 'Name or friend code',
              hintStyle: fun(24, color: Colors.black38),
              filled: true,
              fillColor: const Color(0xFFFFF3E0),
              contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
            ),
          ),
        ),
        const SizedBox(width: 10),
        ChunkyButton(label: 'Search', icon: Icons.search, fontSize: 22, color: const Color(0xFF00A6FB), onTap: _search),
      ]),
      if (_toast != null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(_toast!, style: fun(19, color: const Color(0xFF80ED99))),
        ),
      const SizedBox(height: 12),
      Expanded(
        child: _results == null
            ? Text('Share your code with friends, or search for their name.',
                style: fun(20, color: Colors.white60, weight: FontWeight.w500))
            : FutureBuilder<List<PlayerCard>>(
                future: _results,
                builder: (context, snap) {
                  if (snap.hasError) return Text('Search failed. Try again.', style: fun(20, color: Colors.white70));
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _gold));
                  if (snap.data!.isEmpty) return Text('No chefs found.', style: fun(22, color: Colors.white70));
                  return ListView(children: [
                    for (final p in snap.data!)
                      _personRow(p,
                          trailing: friends.contains(p.uid)
                              ? Text('Friends', style: fun(20, color: const Color(0xFF80ED99)))
                              : sentTo.contains(p.uid)
                                  ? Text('Requested', style: fun(20, color: Colors.white60))
                                  : _smallButton('Add', const Color(0xFF38B000), () => _run(() async {
                                        final now = await social.addFriend(p.uid, widget.app.profile.name);
                                        if (now) _toast = 'You and ${p.name} are now friends!';
                                      }, 'Friend request sent to ${p.name}.'))),
                  ]);
                },
              ),
      ),
    ]);
  }

  Widget _listsColumn(List<String> friendIds, List<FriendRequest> sent) {
    return StreamBuilder<List<FriendRequest>>(
      stream: social.incoming(),
      builder: (context, inSnap) {
        final incoming = inSnap.data ?? const <FriendRequest>[];
        return ListView(children: [
          if (incoming.isNotEmpty) ...[
            Text('Friend requests', style: fun(30)),
            const SizedBox(height: 8),
            for (final r in incoming)
              _requestRow(r.fromName, [
                _smallButton('Accept', const Color(0xFF38B000),
                    () => _run(() => social.accept(r.from), 'You and ${r.fromName} are now friends!')),
                const SizedBox(width: 8),
                _smallButton('No', const Color(0xFF6C757D), () => _run(() => social.decline(r.from), 'Request declined.')),
              ]),
            const SizedBox(height: 16),
          ],
          Text('Your friends (${friendIds.length})', style: fun(30)),
          const SizedBox(height: 8),
          if (friendIds.isEmpty)
            Text('No friends yet.', style: fun(20, color: Colors.white60, weight: FontWeight.w500))
          else
            FutureBuilder<List<PlayerCard>>(
              future: social.cards(friendIds),
              builder: (context, snap) {
                final cards = snap.data ?? const <PlayerCard>[];
                return Column(children: [
                  for (final p in cards)
                    _personRow(p,
                        trailing: _smallButton('Remove', const Color(0xFF6C757D),
                            () => _run(() => social.removeFriend(p.uid), '${p.name} was removed.'))),
                ]);
              },
            ),
          if (sent.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Waiting for an answer', style: fun(24, color: Colors.white70)),
            const SizedBox(height: 6),
            FutureBuilder<List<PlayerCard>>(
              future: social.cards(sent.map((r) => r.to)),
              builder: (context, snap) => Column(children: [
                for (final p in snap.data ?? const <PlayerCard>[])
                  _personRow(p,
                      trailing: _smallButton('Cancel', const Color(0xFF6C757D),
                          () => _run(() => social.cancel(p.uid), 'Request cancelled.'))),
              ]),
            ),
          ],
        ]);
      },
    );
  }

  Widget _personRow(PlayerCard p, {required Widget trailing}) => GestureDetector(
        onTap: () => setState(() => _viewing = p),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(18)),
          child: Row(children: [
            Avatar(p, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, overflow: TextOverflow.ellipsis, style: fun(24)),
                Text('${p.totalStars} ★  ·  ${p.code}', style: fun(16, color: Colors.white60, weight: FontWeight.w500)),
              ]),
            ),
            trailing,
          ]),
        ),
      );

  Widget _requestRow(String name, List<Widget> buttons) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0x33FF8800),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFFF8800), width: 2),
        ),
        child: Row(children: [
          const Icon(Icons.person_add_alt_1, color: Colors.white, size: 30),
          const SizedBox(width: 12),
          Expanded(child: Text(name, overflow: TextOverflow.ellipsis, style: fun(24))),
          ...buttons,
        ]),
      );

  Widget _smallButton(String label, Color color, VoidCallback onTap) => ChunkyButton(
        label: label,
        color: color,
        fontSize: 18,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        onTap: onTap,
      );
}

// ================================================================= PROFILE
/// Another player's public profile: stars per business and stats.
class PlayerProfile extends StatefulWidget {
  final AppServices app;
  final PlayerCard player;
  final VoidCallback onClose;
  const PlayerProfile({super.key, required this.app, required this.player, required this.onClose});

  @override
  State<PlayerProfile> createState() => _PlayerProfileState();
}

class _PlayerProfileState extends State<PlayerProfile> {
  String? _status;

  @override
  Widget build(BuildContext context) {
    final p = widget.player;
    final social = widget.app.social;
    return _Overlay(
      title: 'Chef ${p.name}',
      onClose: widget.onClose,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Avatar(p, size: 96),
          const SizedBox(width: 22),
          Expanded(
            child: Wrap(spacing: 14, runSpacing: 10, children: [
              _stat(Icons.star_rounded, '${p.totalStars} / ${levels.length * 3}', 'Stars'),
              _stat(Icons.storefront, '${p.levelsSold}', 'Businesses sold'),
              _stat(Icons.paid, money(p.bestSaleTotal), 'Empire value'),
              _stat(Icons.account_tree, '${p.mogulPoints}', 'Mogul Points'),
              if (p.legendary) _stat(Icons.auto_awesome, 'Legendary', 'Hidden goal'),
            ]),
          ),
          StreamBuilder<List<String>>(
            stream: social.friendIds(),
            builder: (context, snap) {
              final isFriend = snap.data?.contains(p.uid) ?? false;
              if (p.uid == social.uid) return const SizedBox.shrink();
              if (isFriend) return Pill(color: const Color(0xFF2D6A4F), child: Text('Friends', style: fun(22)));
              return ChunkyButton(
                label: _status ?? 'Add friend',
                icon: Icons.person_add_alt_1,
                color: const Color(0xFF38B000),
                fontSize: 22,
                onTap: _status != null
                    ? null
                    : () async {
                        try {
                          final now = await social.addFriend(p.uid, widget.app.profile.name);
                          setState(() => _status = now ? 'Friends!' : 'Request sent');
                        } catch (_) {
                          setState(() => _status = 'Already requested');
                        }
                      },
              );
            },
          ),
        ]),
        const SizedBox(height: 22),
        Text('Businesses', style: fun(30)),
        const SizedBox(height: 10),
        Expanded(
          child: GridView.count(
            crossAxisCount: 5,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.45,
            children: [
              for (final l in levels)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [l.theme.skyTop.withValues(alpha: 0.85), l.theme.skyBottom.withValues(alpha: 0.85)],
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white38, width: 2),
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('${l.number}. ${l.business}',
                        textAlign: TextAlign.center, maxLines: 2, style: fun(18, shadows: textShadow)),
                    const SizedBox(height: 6),
                    StarsRow(value: (p.stars[l.number] ?? 0).toDouble(), max: 3, size: 28),
                  ]),
                ),
            ],
          ),
        ),
      ]),
    );
  }

  Widget _stat(IconData icon, String value, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(18)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: _gold, size: 30),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: fun(24)),
            Text(label, style: fun(15, color: Colors.white60, weight: FontWeight.w500)),
          ]),
        ]),
      );
}
