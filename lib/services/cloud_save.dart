import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../state/profile.dart';
import 'social.dart';

/// Saves the profile to Firestore under the signed-in account, with a local
/// copy so the game still loads offline. Whichever copy is newer wins.
///
/// Firestore layout:
///   saves/{uid}         the full profile (private to that player)
///   players/{uid}       public card for leaderboards and friends
///   entitlements/{uid}  premium status; written only by the owner (see firestore.rules)
class CloudSaveRepository implements SaveRepository {
  final String uid;
  final FirebaseFirestore _db;
  CloudSaveRepository(this.uid, [FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;

  /// Progress saved before accounts existed. The first account to sign in on
  /// this device inherits it.
  static const _legacyKey = 'profile_v1';
  String get _localKey => 'profile_$uid';

  DocumentReference<Map<String, dynamic>> get _saveDoc => _db.collection('saves').doc(uid);
  DocumentReference<Map<String, dynamic>> get _playerDoc => _db.collection('players').doc(uid);

  @override
  Future<Map<String, dynamic>?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final local = _decode(prefs.getString(_localKey));

    Map<String, dynamic>? cloud;
    try {
      final snap = await _saveDoc.get().timeout(const Duration(seconds: 8));
      final raw = snap.data()?['data'];
      if (raw is String) cloud = _decode(raw);
    } catch (e) {
      debugPrint('Cloud load failed, using local copy: $e');
    }

    if (local != null || cloud != null) {
      final lt = (local?['savedAt'] as num?) ?? 0;
      final ct = (cloud?['savedAt'] as num?) ?? 0;
      return ct >= lt ? (cloud ?? local) : local;
    }

    final legacy = _decode(prefs.getString(_legacyKey));
    if (legacy != null) {
      await prefs.remove(_legacyKey);
      return legacy;
    }
    return null;
  }

  @override
  Future<void> save(Map<String, dynamic> data) async {
    final stamped = {...data, 'savedAt': DateTime.now().millisecondsSinceEpoch};
    final encoded = jsonEncode(stamped);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_localKey, encoded);

    final batch = _db.batch()
      ..set(_saveDoc, {
        'data': encoded,
        'savedAt': stamped['savedAt'],
        'updatedAt': FieldValue.serverTimestamp(),
      });
    final card = publicCard(uid, data);
    if (card != null) batch.set(_playerDoc, card);
    // Don't hold up the game on the network; Firestore retries on its own.
    unawaited(batch.commit().catchError((Object e) => debugPrint('Cloud save failed: $e')));
  }

  /// What other players can see about this player.
  static Map<String, dynamic>? publicCard(String uid, Map<String, dynamic> data) {
    final name = (data['name'] as String? ?? '').trim();
    if (name.isEmpty) return null;
    final stars = (data['stars'] as Map? ?? {}).values.fold<int>(0, (a, b) => a + (b as int));
    final sales = (data['bestSale'] as Map? ?? {}).values.fold<double>(0, (a, b) => a + (b as num));
    return {
      'name': name,
      'nameLower': name.toLowerCase(),
      'code': friendCodeFor(uid),
      'stars': data['stars'] ?? const {},
      'totalStars': stars,
      'levelsSold': (data['stars'] as Map? ?? {}).length,
      'bestSaleTotal': sales,
      'mogulPoints': data['mogulPoints'] ?? 0,
      'legendary': data['legendary'] ?? false,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// Streams premium status. Only the game owner can write this document.
  Stream<bool> watchPremium() => _db
      .collection('entitlements')
      .doc(uid)
      .snapshots()
      .map((s) => s.data()?['premium'] == true)
      .handleError((Object e) => debugPrint('Premium check failed: $e'));

  static Map<String, dynamic>? _decode(String? raw) {
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }
}
