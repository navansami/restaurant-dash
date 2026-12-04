import 'dart:math';

import 'package:flutter/foundation.dart';

import '../data/hotdog_content.dart';
import '../data/levels.dart';
import 'profile.dart';

enum RunOutcome { playing, bankrupt, badReviews }

/// Summary shown when a business day closes.
class DaySummary {
  final int day;
  final double revenue;
  final double supplies;
  final double rent;
  final double wages;
  double get profit => revenue - supplies - rent - wages;
  const DaySummary(this.day, this.revenue, this.supplies, this.rent, this.wages);
}

/// The economy of one business (one level run). The Flame game reads and
/// changes it; the Flutter HUD listens to it.
class Business extends ChangeNotifier {
  static const dayLength = 60.0; // seconds of real time per business day

  final LevelDef level;
  final Profile profile;

  double cash;
  double rating;
  int day = 1;
  double dayTime = 0;
  int tier = 1;
  Map<String, int> owned = {}; // upgrade id -> level
  Map<Supply, int> stock = {Supply.dogs: 100, Supply.cups: 0, Supply.chili: 0};
  double invested = 0;

  double _todayRevenue = 0;
  double _todaySupplies = 0;
  List<double> profitHistory = [];
  int served = 0;
  int angry = 0;
  int debtDays = 0;
  RunOutcome outcome = RunOutcome.playing;
  DaySummary? lastDay;

  /// Increments whenever a day closes so the HUD can show a toast.
  final dayClosed = ValueNotifier<int>(0);

  int _lastNotifiedSecond = -1;

  Business(this.level, this.profile)
      : cash = level.startCash + profile.startCashBonus,
        rating = min(5.0, 3.5 + profile.ratingBonus);

  // ---------------- derived stats ----------------
  int lvl(String id) => owned[id] ?? 0;
  bool hasStaff(String id) => lvl(id) > 0;

  int get grillSlots => 1 + lvl('grill');
  int get counterSlots => 2 + lvl('counter') + (tier >= 4 ? 1 : 0);
  double get cookTime => 3.4 * pow(0.8, lvl('turbo')) * profile.speedMult;
  double get burnTime => 7.0 * (lvl('warmer') > 0 ? 2.0 : 1.0);
  double get pourTime => 1.3 * profile.speedMult;
  int get queueSlots => tier >= 4 ? 5 : 3;

  /// Days get busier and customers less patient over time (gentle ramp).
  double get _rush => min(1.6, 1 + (day - 1) * 0.025);

  double get basePatience =>
      22.0 * (1 + 0.2 * lvl('music')) * profile.patienceMult / sqrt(_rush);

  double get spawnInterval {
    final ratingFactor = 0.45 + rating / 5 * 0.75; // great reviews bring crowds
    final signFactor = 1 + 0.25 * lvl('sign');
    final tierFactor = tier >= 4 ? 1.4 : 1.0;
    return 6.5 / (ratingFactor * signFactor * tierFactor * _rush);
  }

  double price(Item item) {
    var p = item.basePrice;
    if (lvl('premium') > 0 && item != Item.soda) p += 1.5;
    if (tier >= 4) p *= 1.2;
    return p;
  }

  double get rent => const {1: 10.0, 2: 20.0, 3: 35.0, 4: 60.0}[tier]!;

  double get wages => hotdogUpgrades
      .where((u) => u.kind == UpgradeKind.staff && hasStaff(u.id))
      .fold(0.0, (a, u) => a + u.wage);

  double get avgDailyProfit {
    if (profitHistory.isEmpty) return 0;
    final recent = profitHistory.length > 3 ? profitHistory.sublist(profitHistory.length - 3) : profitHistory;
    return recent.reduce((a, b) => a + b) / recent.length;
  }

  /// What a buyer would pay: cash + used equipment + a multiple of profits,
  /// scaled by reputation. Investing lowers it short-term but grows profits.
  double get valuation =>
      max(0, cash) + invested * 0.6 + max(0, avgDailyProfit) * 12 * (rating / 5);

  bool get canSell => valuation >= level.targetValuation && outcome == RunOutcome.playing;

  double get progress => (valuation / level.targetValuation).clamp(0, 1).toDouble();

  // ---------------- star rules ----------------
  /// Bronze: sell. Silver: sell with rating 4.2+. Gold (hard): rating 4.7+
  /// and sold within par days.
  int get starsIfSoldNow {
    if (rating >= 4.7 && day <= level.parDays) return 3;
    if (rating >= 4.2) return 2;
    return 1;
  }

  // ---------------- actions ----------------
  void tick(double dt) {
    if (outcome != RunOutcome.playing) return;
    dayTime += dt;
    if (dayTime >= dayLength) {
      dayTime -= dayLength;
      _closeDay();
    }
    final sec = dayTime.floor();
    if (sec != _lastNotifiedSecond) {
      _lastNotifiedSecond = sec;
      notifyListeners();
    }
  }

  void _closeDay() {
    final summary = DaySummary(day, _todayRevenue, _todaySupplies, rent, wages);
    cash -= rent + wages;
    profitHistory.add(summary.profit);
    lastDay = summary;
    _todayRevenue = 0;
    _todaySupplies = 0;
    day++;
    if (cash < 0) {
      debtDays++;
      if (debtDays >= 2) outcome = RunOutcome.bankrupt;
    } else {
      debtDays = 0;
    }
    dayClosed.value++;
    notifyListeners();
  }

  /// Called when a customer pays. Returns the total including tip.
  double sell(List<Item> items, double patienceLeft) {
    final base = items.fold(0.0, (a, i) => a + price(i));
    final tip = base * 0.5 * patienceLeft * profile.tipMult;
    final total = base + tip;
    cash += total;
    _todayRevenue += total;
    served++;
    final gain = 0.035 * (0.3 + patienceLeft) * (lvl('premium') > 0 ? 1.3 : 1.0);
    rating = min(5.0, rating + gain);
    notifyListeners();
    return total;
  }

  void customerLeftAngry() {
    angry++;
    rating = max(0, rating - 0.2);
    if (rating <= 1.0) outcome = RunOutcome.badReviews;
    notifyListeners();
  }

  bool use(Supply s) {
    final n = stock[s] ?? 0;
    if (n <= 0) {
      if (lvl('supplier') > 0 && restock(s)) return use(s);
      return false;
    }
    stock[s] = n - 1;
    if (stock[s] == 2 && lvl('supplier') > 0) restock(s);
    notifyListeners();
    return true;
  }

  bool supplyUnlocked(Supply s) =>
      s == Supply.dogs || (s == Supply.cups && tier >= 2) || (s == Supply.chili && tier >= 3);

  bool restock(Supply s) {
    if (cash < s.packCost || !supplyUnlocked(s)) return false;
    cash -= s.packCost;
    _todaySupplies += s.packCost;
    stock[s] = (stock[s] ?? 0) + s.packSize;
    notifyListeners();
    return true;
  }

  // ---------------- upgrades ----------------
  bool isVisible(UpgradeDef u) => tier >= u.requiresTier;

  bool isMaxed(UpgradeDef u) {
    if (u.kind == UpgradeKind.tier) return tier >= int.parse(u.id.substring(4));
    return lvl(u.id) >= u.maxLevel;
  }

  /// A tier can only be bought right after the previous one.
  bool isLockedTier(UpgradeDef u) => u.kind == UpgradeKind.tier && tier != u.requiresTier;

  double? nextCost(UpgradeDef u) {
    if (isMaxed(u)) return null;
    return u.kind == UpgradeKind.tier ? u.costs.first : u.costs[lvl(u.id)];
  }

  bool buy(UpgradeDef u) {
    final cost = nextCost(u);
    if (cost == null || cash < cost || !isVisible(u) || isLockedTier(u)) return false;
    cash -= cost;
    invested += cost;
    if (u.kind == UpgradeKind.tier) {
      tier = int.parse(u.id.substring(4));
      if (tier == 2) stock[Supply.cups] = (stock[Supply.cups] ?? 0) + 50;
      if (tier == 3) stock[Supply.chili] = (stock[Supply.chili] ?? 0) + 50;
    } else {
      owned[u.id] = lvl(u.id) + 1;
    }
    notifyListeners();
    return true;
  }

  // ---------------- save / load ----------------
  Map<String, dynamic> toJson() => {
        'level': level.number,
        'cash': cash,
        'rating': rating,
        'day': day,
        'dayTime': dayTime,
        'tier': tier,
        'owned': owned,
        'stock': stock.map((k, v) => MapEntry(k.name, v)),
        'invested': invested,
        'profitHistory': profitHistory,
        'served': served,
        'angry': angry,
        'debtDays': debtDays,
      };

  static Business fromJson(LevelDef level, Profile profile, Map<String, dynamic> j) {
    final b = Business(level, profile)
      ..cash = (j['cash'] as num).toDouble()
      ..rating = (j['rating'] as num).toDouble()
      ..day = j['day'] as int
      ..dayTime = (j['dayTime'] as num).toDouble()
      ..tier = j['tier'] as int
      ..owned = Map<String, int>.from(j['owned'] as Map)
      ..invested = (j['invested'] as num).toDouble()
      ..profitHistory = (j['profitHistory'] as List).map((e) => (e as num).toDouble()).toList()
      ..served = j['served'] as int
      ..angry = j['angry'] as int
      ..debtDays = j['debtDays'] as int? ?? 0;
    final s = j['stock'] as Map;
    b.stock = {for (final sup in Supply.values) sup: (s[sup.name] as int?) ?? 0};
    return b;
  }
}
