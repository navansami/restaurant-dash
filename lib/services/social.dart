import 'package:cloud_firestore/cloud_firestore.dart';

/// What everyone can see about a player (players/{uid}, written by
/// CloudSaveRepository whenever the player's progress is saved).
class PlayerCard {
  final String uid;
  final String name;
  final String code;
  final int totalStars;
  final int levelsSold;
  final double bestSaleTotal;
  final int mogulPoints;
  final bool legendary;
  final Map<int, int> stars;

  const PlayerCard({
    required this.uid,
    required this.name,
    required this.code,
    this.totalStars = 0,
    this.levelsSold = 0,
    this.bestSaleTotal = 0,
    this.mogulPoints = 0,
    this.legendary = false,
    this.stars = const {},
  });

  factory PlayerCard.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final j = d.data() ?? const {};
    return PlayerCard(
      uid: d.id,
      name: j['name'] as String? ?? 'Chef',
      code: j['code'] as String? ?? friendCodeFor(d.id),
      totalStars: (j['totalStars'] as num?)?.toInt() ?? 0,
      levelsSold: (j['levelsSold'] as num?)?.toInt() ?? 0,
      bestSaleTotal: (j['bestSaleTotal'] as num?)?.toDouble() ?? 0,
      mogulPoints: (j['mogulPoints'] as num?)?.toInt() ?? 0,
      legendary: j['legendary'] as bool? ?? false,
      stars: (j['stars'] as Map? ?? const {}).map((k, v) => MapEntry(int.parse('$k'), (v as num).toInt())),
    );
  }

  double value(RankMetric m) => switch (m) {
        RankMetric.empire => bestSaleTotal,
        RankMetric.stars => totalStars.toDouble(),
        RankMetric.mogul => mogulPoints.toDouble(),
      };
}

/// Short code players can share to find each other (unique enough for
/// search; the full uid is what friendships are keyed by).
String friendCodeFor(String uid) {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // no 0/O/1/I
  var h = 0;
  for (final c in uid.codeUnits) {
    h = (h * 31 + c) & 0x3FFFFFFF;
  }
  final b = StringBuffer();
  for (var i = 0; i < 6; i++) {
    b.write(alphabet[h % alphabet.length]);
    h = (h ~/ alphabet.length) ^ (uid.codeUnitAt(i % uid.length) * 7919);
    h &= 0x3FFFFFFF;
  }
  return b.toString();
}

enum RankMetric {
  empire('Empire Value', 'bestSaleTotal'),
  stars('Stars', 'totalStars'),
  mogul('Mogul Points', 'mogulPoints');

  final String label;
  final String field;
  const RankMetric(this.label, this.field);
}

class FriendRequest {
  final String from, to, fromName;
  const FriendRequest(this.from, this.to, this.fromName);
}

/// Leaderboards and friends for the signed-in player.
///
/// Firestore layout (see firestore.rules):
///   friendRequests/{from}_{to}   pending request {from, to, fromName}
///   friends/{uid}/list/{other}   accepted friendship, stored on both sides
class SocialService {
  final String uid;
  final FirebaseFirestore _db;
  SocialService(this.uid, [FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _players => _db.collection('players');
  CollectionReference<Map<String, dynamic>> get _requests => _db.collection('friendRequests');
  CollectionReference<Map<String, dynamic>> _friendsOf(String id) =>
      _db.collection('friends').doc(id).collection('list');

  String get myCode => friendCodeFor(uid);

  // -------------------------------------------------------------- ranking
  Future<List<PlayerCard>> topPlayers(RankMetric m, {int limit = 50}) async {
    final q = await _players.orderBy(m.field, descending: true).limit(limit).get();
    return q.docs.map(PlayerCard.fromDoc).toList();
  }

  /// 1-based position of [value] among all players.
  Future<int> rankOf(RankMetric m, double value) async {
    final agg = await _players.where(m.field, isGreaterThan: value).count().get();
    return (agg.count ?? 0) + 1;
  }

  Future<PlayerCard?> card(String id) async {
    final d = await _players.doc(id).get();
    return d.exists ? PlayerCard.fromDoc(d) : null;
  }

  /// Cards for many players (Firestore allows 30 ids per query).
  Future<List<PlayerCard>> cards(Iterable<String> ids) async {
    final list = ids.toList();
    final out = <PlayerCard>[];
    for (var i = 0; i < list.length; i += 30) {
      final chunk = list.sublist(i, i + 30 > list.length ? list.length : i + 30);
      final q = await _players.where(FieldPath.documentId, whereIn: chunk).get();
      out.addAll(q.docs.map(PlayerCard.fromDoc));
    }
    return out;
  }

  /// Players whose name starts with [query], or whose friend code matches it.
  Future<List<PlayerCard>> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) return [];
    final results = <String, PlayerCard>{};
    final code = q.toUpperCase();
    if (code.length == 6) {
      final byCode = await _players.where('code', isEqualTo: code).limit(5).get();
      for (final d in byCode.docs) {
        results[d.id] = PlayerCard.fromDoc(d);
      }
    }
    final lower = q.toLowerCase();
    final byName = await _players
        .orderBy('nameLower')
        .startAt([lower])
        .endAt(['$lower'])
        .limit(20)
        .get();
    for (final d in byName.docs) {
      results[d.id] = PlayerCard.fromDoc(d);
    }
    results.remove(uid);
    return results.values.toList();
  }

  // -------------------------------------------------------------- friends
  Stream<List<String>> friendIds() => _friendsOf(uid).snapshots().map((s) => s.docs.map((d) => d.id).toList());

  Stream<List<FriendRequest>> incoming() => _requests
      .where('to', isEqualTo: uid)
      .snapshots()
      .map((s) => s.docs.map((d) => FriendRequest(d['from'], d['to'], d['fromName'] ?? 'Chef')).toList());

  Stream<List<FriendRequest>> outgoing() => _requests
      .where('from', isEqualTo: uid)
      .snapshots()
      .map((s) => s.docs.map((d) => FriendRequest(d['from'], d['to'], d['fromName'] ?? 'Chef')).toList());

  /// Sends a friend request, or accepts theirs if they already asked.
  /// Returns true if that made you friends straight away.
  Future<bool> addFriend(String other, String myName) async {
    if (other == uid) return false;
    final theirs = await _requests.doc('${other}_$uid').get();
    if (theirs.exists) {
      await accept(other);
      return true;
    }
    await _requests.doc('${uid}_$other').set({
      'from': uid,
      'to': other,
      'fromName': myName,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return false;
  }

  /// Accepts [from]'s request: both sides get each other on their list.
  Future<void> accept(String from) async {
    final now = FieldValue.serverTimestamp();
    final batch = _db.batch()
      ..set(_friendsOf(uid).doc(from), {'since': now})
      ..set(_friendsOf(from).doc(uid), {'since': now})
      ..delete(_requests.doc('${from}_$uid'));
    await batch.commit();
  }

  Future<void> decline(String from) => _requests.doc('${from}_$uid').delete();

  Future<void> cancel(String to) => _requests.doc('${uid}_$to').delete();

  Future<void> removeFriend(String other) async {
    final batch = _db.batch()
      ..delete(_friendsOf(uid).doc(other))
      ..delete(_friendsOf(other).doc(uid));
    await batch.commit();
  }
}
