import 'package:flutter/material.dart';

/// Everything that can be sold at the hotdog stand.
enum Item {
  hotdog('Hot Dog', 4.0),
  soda('Soda', 2.0),
  chiliDog('Chili Dog', 7.0);

  final String label;
  final double basePrice;
  const Item(this.label, this.basePrice);
}

/// Ingredients the player must keep in stock.
enum Supply {
  dogs('Dogs & Buns', 10, 12),
  cups('Soda Cups', 10, 6),
  chili('Chili', 10, 15);

  final String label;
  final int packSize;
  final double packCost;
  const Supply(this.label, this.packSize, this.packCost);
}

enum UpgradeKind { tier, equipment, staff }

class UpgradeDef {
  final String id;
  final String name;
  final String description;
  final UpgradeKind kind;
  final IconData icon;

  /// One cost per level of the upgrade.
  final List<double> costs;

  /// Business tier needed before this upgrade can be bought.
  final int requiresTier;

  /// Daily wage (staff only).
  final double wage;

  const UpgradeDef({
    required this.id,
    required this.name,
    required this.description,
    required this.kind,
    required this.icon,
    required this.costs,
    this.requiresTier = 1,
    this.wage = 0,
  });

  int get maxLevel => costs.length;
}

/// Business tiers: you grow the same stand into something better before selling.
const tierNames = <int, String>{
  1: 'Classic Cart',
  2: 'Fizz & Franks',
  3: 'Gourmet Dogs',
  4: 'Deluxe Dog Stand',
};

const hotdogUpgrades = <UpgradeDef>[
  // ---- Business tiers ----
  UpgradeDef(
    id: 'tier2',
    name: 'Fizz & Franks',
    description: 'Add a soda fountain. Customers start ordering drinks and combos.',
    kind: UpgradeKind.tier,
    icon: Icons.local_drink,
    costs: [300],
  ),
  UpgradeDef(
    id: 'tier3',
    name: 'Gourmet Dogs',
    description: 'Add a chili pot. Top a hot dog to make a \$7 Chili Dog.',
    kind: UpgradeKind.tier,
    icon: Icons.soup_kitchen,
    costs: [1200],
    requiresTier: 2,
  ),
  UpgradeDef(
    id: 'tier4',
    name: 'Deluxe Dog Stand',
    description: 'A bigger stand: 5 queue spots, +40% customers, +20% prices. Higher rent.',
    kind: UpgradeKind.tier,
    icon: Icons.storefront,
    costs: [3000],
    requiresTier: 3,
  ),
  // ---- Equipment ----
  UpgradeDef(
    id: 'grill',
    name: 'Extra Grill Spot',
    description: 'Cook one more dog at a time.',
    kind: UpgradeKind.equipment,
    icon: Icons.outdoor_grill,
    costs: [150, 450],
  ),
  UpgradeDef(
    id: 'turbo',
    name: 'Turbo Burners',
    description: 'Dogs cook 20% faster per level.',
    kind: UpgradeKind.equipment,
    icon: Icons.local_fire_department,
    costs: [250, 700],
  ),
  UpgradeDef(
    id: 'warmer',
    name: 'Warming Rack',
    description: 'Cooked dogs take twice as long to burn.',
    kind: UpgradeKind.equipment,
    icon: Icons.thermostat,
    costs: [120],
  ),
  UpgradeDef(
    id: 'counter',
    name: 'Bigger Counter',
    description: 'One more serving spot on the counter per level.',
    kind: UpgradeKind.equipment,
    icon: Icons.table_restaurant,
    costs: [100, 350],
  ),
  UpgradeDef(
    id: 'music',
    name: 'Street Speaker',
    description: 'Good tunes: customers wait 20% longer.',
    kind: UpgradeKind.equipment,
    icon: Icons.speaker,
    costs: [200],
  ),
  UpgradeDef(
    id: 'sign',
    name: 'Neon Sign',
    description: '+25% customers per level.',
    kind: UpgradeKind.equipment,
    icon: Icons.lightbulb,
    costs: [300, 900],
  ),
  UpgradeDef(
    id: 'premium',
    name: 'Premium Sausages',
    description: 'Hot dogs sell for \$1.50 more and reviews improve faster.',
    kind: UpgradeKind.equipment,
    icon: Icons.workspace_premium,
    costs: [400],
  ),
  UpgradeDef(
    id: 'supplier',
    name: 'Supplier Contract',
    description: 'Supplies restock automatically when they run low.',
    kind: UpgradeKind.equipment,
    icon: Icons.inventory,
    costs: [250],
  ),
  // ---- Staff ----
  UpgradeDef(
    id: 'cook',
    name: 'Hire a Grill Cook',
    description: 'Puts dogs on the grill and moves them to the counter.',
    kind: UpgradeKind.staff,
    icon: Icons.person,
    costs: [200],
    wage: 20,
  ),
  UpgradeDef(
    id: 'server',
    name: 'Hire a Server',
    description: 'Hands finished orders to waiting customers.',
    kind: UpgradeKind.staff,
    icon: Icons.room_service,
    costs: [350],
    wage: 30,
  ),
  UpgradeDef(
    id: 'fizz',
    name: 'Hire a Drinks & Toppings Helper',
    description: 'Pours sodas and adds chili when orders need them.',
    kind: UpgradeKind.staff,
    icon: Icons.emoji_people,
    costs: [300],
    requiresTier: 2,
    wage: 25,
  ),
];

UpgradeDef upgradeById(String id) => hotdogUpgrades.firstWhere((u) => u.id == id);
