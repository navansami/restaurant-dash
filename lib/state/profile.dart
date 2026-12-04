import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A permanent upgrade bought with Mogul Points (the prestige currency
/// earned each time you sell a business).
class PerkDef {
  final String id;
  final String name;
  final String description;
  final IconData icon;
  final int maxLevel;
  final int baseCost;

  const PerkDef(this.id, this.name, this.description, this.icon, {this.maxLevel = 5, this.baseCost = 3});

  /// Each perk level costs more than the last.
  int costFor(int currentLevel) => baseCost + currentLevel * 3;
}

const perks = <PerkDef>[
  PerkDef('seed', 'Seed Money', '+\$40 starting cash per level.', Icons.savings),
  PerkDef('charm', 'Charm', 'Customers wait 8% longer per level.', Icons.favorite),
  PerkDef('hands', 'Quick Hands', 'Cook and pour 6% faster per level.', Icons.speed),
  PerkDef('tips', 'Big Tipper Magnet', 'Tips are 10% bigger per level.', Icons.paid),
  PerkDef('fame', 'Word of Mouth', 'Start each business with +0.1 rating per level.', Icons.campaign),
];

/// Everything about the player that survives between businesses.
class Profile extends ChangeNotifier {
  String name = '';
  int mogulPoints = 0;
  Map<String, int> perkLevels = {};
  Map<int, int> stars = {}; // level number -> best stars (1-3)
  Map<int, double> bestSale = {};
  bool legendary = false; // hidden goal at the final level

  /// Premium/pro status. Only the game owner can grant this (server-side,
  /// once Firebase is connected); the client never sets it.
  bool isPremium = false;

  bool musicOn = true;
  bool tutorialDone = false;
  bool sfxOn = true;

  /// A business in progress, saved so long levels can be continued.
  Map<String, dynamic>? activeRun;

  int perk(String id) => perkLevels[id] ?? 0;

  double get startCashBonus => 40.0 * perk('seed');
  double get patienceMult => 1 + 0.08 * perk('charm');
  double get speedMult => pow(0.94, perk('hands')).toDouble();
  double get tipMult => 1 + 0.10 * perk('tips');
  double get ratingBonus => 0.1 * perk('fame');

  int get totalStars => stars.values.fold(0, (a, b) => a + b);

  bool isUnlocked(int level) => level == 1 || (stars[level - 1] ?? 0) > 0;

  bool buyPerk(PerkDef p) {
    final lvl = perk(p.id);
    if (lvl >= p.maxLevel) return false;
    final cost = p.costFor(lvl);
    if (mogulPoints < cost) return false;
    mogulPoints -= cost;
    perkLevels[p.id] = lvl + 1;
    notifyListeners();
    return true;
  }

  /// Records a completed sale and returns the Mogul Points earned.
  int recordSale(int level, double salePrice, int earnedStars) {
    final points = (salePrice / 500).floor() + earnedStars * 5;
    mogulPoints += points;
    stars[level] = max(stars[level] ?? 0, earnedStars);
    bestSale[level] = max(bestSale[level] ?? 0, salePrice);
    activeRun = null;
    notifyListeners();
    return points;
  }

  void touch() => notifyListeners();

  /// Clears everything, e.g. when a different account signs in.
  void reset() {
    loadJson(const {});
    isPremium = false;
    notifyListeners();
  }

  /// Set from the server-side entitlement; see CloudSaveRepository.watchPremium.
  void setPremium(bool value) {
    if (value == isPremium) return;
    isPremium = value;
    notifyListeners();
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'mogulPoints': mogulPoints,
        'perkLevels': perkLevels,
        'stars': stars.map((k, v) => MapEntry('$k', v)),
        'bestSale': bestSale.map((k, v) => MapEntry('$k', v)),
        'legendary': legendary,
        'musicOn': musicOn,
        'sfxOn': sfxOn,
        'tutorialDone': tutorialDone,
        'activeRun': activeRun,
      };

  void loadJson(Map<String, dynamic> j) {
    name = j['name'] as String? ?? '';
    mogulPoints = j['mogulPoints'] as int? ?? 0;
    perkLevels = Map<String, int>.from(j['perkLevels'] as Map? ?? {});
    stars = (j['stars'] as Map? ?? {}).map((k, v) => MapEntry(int.parse('$k'), v as int));
    bestSale = (j['bestSale'] as Map? ?? {}).map((k, v) => MapEntry(int.parse('$k'), (v as num).toDouble()));
    legendary = j['legendary'] as bool? ?? false;
    musicOn = j['musicOn'] as bool? ?? true;
    sfxOn = j['sfxOn'] as bool? ?? true;
    tutorialDone = j['tutorialDone'] as bool? ?? false;
    activeRun = (j['activeRun'] as Map?)?.cast<String, dynamic>();
  }
}

/// Where the profile is stored: CloudSaveRepository for signed-in players,
/// LocalSaveRepository when no account is attached.
abstract class SaveRepository {
  Future<Map<String, dynamic>?> load();
  Future<void> save(Map<String, dynamic> data);
}

class LocalSaveRepository implements SaveRepository {
  static const _key = 'profile_v1';

  @override
  Future<Map<String, dynamic>?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(data));
  }
}
