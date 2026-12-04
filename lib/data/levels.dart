import 'package:flutter/material.dart';

/// Colors that make each level's location look different.
class LevelTheme {
  final Color skyTop;
  final Color skyBottom;
  final Color ground;
  final Color groundAlt;
  final Color accent;
  final Color skyline;

  const LevelTheme({
    required this.skyTop,
    required this.skyBottom,
    required this.ground,
    required this.groundAlt,
    required this.accent,
    required this.skyline,
  });
}

class LevelDef {
  final int number;
  final String business;
  final String location;
  final String tagline;
  final IconData icon;

  /// Business valuation needed before the player can sell.
  final double targetValuation;
  final double startCash;

  /// Sell within this many days (with a top rating) to earn the Gold star.
  final int parDays;
  final bool playable;
  final LevelTheme theme;

  /// Painted picture for the level card (in assets/art/), if there is one.
  final String? art;

  const LevelDef({
    required this.number,
    required this.business,
    required this.location,
    required this.tagline,
    required this.icon,
    required this.targetValuation,
    required this.startCash,
    required this.parDays,
    required this.theme,
    this.playable = false,
    this.art,
  });
}

/// The rags-to-riches journey: each business is bigger, harder and fancier.
const levels = <LevelDef>[
  LevelDef(
    number: 1,
    business: 'Hotdog Stand',
    location: 'Sunny Street Corner',
    tagline: 'One cart, one grill, one dream.',
    icon: Icons.fastfood,
    art: 'l1_cart',
    targetValuation: 6000,
    startCash: 40,
    parDays: 30,
    playable: true,
    theme: LevelTheme(
      skyTop: Color(0xFF4FC3F7),
      skyBottom: Color(0xFFB3E5FC),
      ground: Color(0xFFF3E3C3),
      groundAlt: Color(0xFFE9D3A8),
      accent: Color(0xFFFF5252),
      skyline: Color(0xFF7E9CC9),
    ),
  ),
  LevelDef(
    number: 2,
    business: 'Food Truck',
    location: 'Beach Boardwalk',
    tagline: 'Tacos on wheels and sand in your shoes.',
    icon: Icons.local_shipping,
    targetValuation: 25000,
    startCash: 0,
    parDays: 35,
    theme: LevelTheme(
      skyTop: Color(0xFFFF8A65),
      skyBottom: Color(0xFFFFE0B2),
      ground: Color(0xFFFFE9A8),
      groundAlt: Color(0xFFC8A165),
      accent: Color(0xFF00BFA5),
      skyline: Color(0xFF4DB6AC),
    ),
  ),
  LevelDef(
    number: 3,
    business: 'Coffee Shop',
    location: 'Rainy Autumn Avenue',
    tagline: 'Latte art, cozy lights and a long queue.',
    icon: Icons.coffee,
    targetValuation: 80000,
    startCash: 0,
    parDays: 40,
    theme: LevelTheme(
      skyTop: Color(0xFF78909C),
      skyBottom: Color(0xFFCFD8DC),
      ground: Color(0xFFD7B899),
      groundAlt: Color(0xFFBF8F65),
      accent: Color(0xFFFF7043),
      skyline: Color(0xFF8D6E63),
    ),
  ),
  LevelDef(
    number: 4,
    business: 'Pizza Drive-Thru',
    location: 'Desert Highway Sunset',
    tagline: 'Hot slices, fast cars, no time to waste.',
    icon: Icons.local_pizza,
    targetValuation: 250000,
    startCash: 0,
    parDays: 45,
    theme: LevelTheme(
      skyTop: Color(0xFF7E57C2),
      skyBottom: Color(0xFFFFAB91),
      ground: Color(0xFFFFCC80),
      groundAlt: Color(0xFFE6A15C),
      accent: Color(0xFFE53935),
      skyline: Color(0xFFAD5E7A),
    ),
  ),
  LevelDef(
    number: 5,
    business: 'Bistro',
    location: 'Cobblestone Town Square',
    tagline: 'Croissants, candles and picky critics.',
    icon: Icons.bakery_dining,
    targetValuation: 700000,
    startCash: 0,
    parDays: 50,
    theme: LevelTheme(
      skyTop: Color(0xFF64B5F6),
      skyBottom: Color(0xFFE1F5FE),
      ground: Color(0xFFBCAAA4),
      groundAlt: Color(0xFF9E8A82),
      accent: Color(0xFF3949AB),
      skyline: Color(0xFFB0BEC5),
    ),
  ),
  LevelDef(
    number: 6,
    business: 'Italian Trattoria',
    location: 'Hillside Vineyard',
    tagline: 'Fresh pasta under the olive trees.',
    icon: Icons.dinner_dining,
    targetValuation: 2000000,
    startCash: 0,
    parDays: 55,
    theme: LevelTheme(
      skyTop: Color(0xFF29B6F6),
      skyBottom: Color(0xFFFFF59D),
      ground: Color(0xFFAED581),
      groundAlt: Color(0xFF8BC34A),
      accent: Color(0xFF2E7D32),
      skyline: Color(0xFF81A35A),
    ),
  ),
  LevelDef(
    number: 7,
    business: 'Sushi Bar',
    location: 'Neon Night Market',
    tagline: 'Knife skills, cherry blossoms and neon.',
    icon: Icons.set_meal,
    targetValuation: 5000000,
    startCash: 0,
    parDays: 60,
    theme: LevelTheme(
      skyTop: Color(0xFF1A237E),
      skyBottom: Color(0xFF6A1B9A),
      ground: Color(0xFF424270),
      groundAlt: Color(0xFF35355A),
      accent: Color(0xFFFF4081),
      skyline: Color(0xFF283593),
    ),
  ),
  LevelDef(
    number: 8,
    business: 'Steakhouse',
    location: 'Snowy Mountain Lodge',
    tagline: 'Sizzling steaks by a roaring fire.',
    icon: Icons.outdoor_grill,
    targetValuation: 12000000,
    startCash: 0,
    parDays: 65,
    theme: LevelTheme(
      skyTop: Color(0xFF90CAF9),
      skyBottom: Color(0xFFF5F5F5),
      ground: Color(0xFFF1F4F8),
      groundAlt: Color(0xFFD6E0EA),
      accent: Color(0xFF8D4925),
      skyline: Color(0xFF7986CB),
    ),
  ),
  LevelDef(
    number: 9,
    business: 'Rooftop Fine Dining',
    location: 'Skyline at Golden Hour',
    tagline: 'Tasting menus 60 floors up.',
    icon: Icons.wine_bar,
    targetValuation: 30000000,
    startCash: 0,
    parDays: 70,
    theme: LevelTheme(
      skyTop: Color(0xFFFF7043),
      skyBottom: Color(0xFFFFD54F),
      ground: Color(0xFF8D99AE),
      groundAlt: Color(0xFF6D7A92),
      accent: Color(0xFFFFC107),
      skyline: Color(0xFF5C4B72),
    ),
  ),
  LevelDef(
    number: 10,
    business: 'Golden Star Restaurant',
    location: 'Grand Harbor Palace',
    tagline: 'One last climb: earn the legendary Golden Star.',
    icon: Icons.star,
    targetValuation: 75000000,
    startCash: 0,
    parDays: 80,
    theme: LevelTheme(
      skyTop: Color(0xFF0D47A1),
      skyBottom: Color(0xFF4FC3F7),
      ground: Color(0xFFFFF8E1),
      groundAlt: Color(0xFFFFE082),
      accent: Color(0xFFFFD700),
      skyline: Color(0xFF1565C0),
    ),
  ),
];
