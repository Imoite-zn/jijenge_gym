import 'dart:math';

import '../progress/training.dart';
import 'food.dart';

/// A price the user saw in a shop.
class Offer {
  const Offer({
    required this.supplement,
    required this.shop,
    required this.price,
    required this.packGrams,
    required this.strength,
    required this.seen,
  });

  Offer.fromJson(Map<String, dynamic> j)
    : supplement = Supplement.values.byName(j['supplement'] as String),
      shop = j['shop'] as String,
      price = (j['price'] as num).toDouble(),
      packGrams = (j['packGrams'] as num).toDouble(),
      strength = (j['strength'] as num).toDouble(),
      seen = DateTime.parse(j['seen'] as String);

  final Supplement supplement;
  final String shop;
  final double price;
  final double packGrams;

  /// Share of the pack that is the active part, 0 to 1.
  final double strength;
  final DateTime seen;

  /// Price of [grams] of the active part, so packs compare fairly.
  double costOf(double grams) => price / (packGrams * strength) * grams;

  Map<String, dynamic> toJson() => {
    'supplement': supplement.name,
    'shop': shop,
    'price': price,
    'packGrams': packGrams,
    'strength': strength,
    'seen': seen.toIso8601String(),
  };
}

/// The few supplements with good evidence for lifting:
///  * creatine: ISSN position stand (Kreider et al. 2017)
///  * protein: Morton et al. 2018
///  * caffeine: ISSN position stand (Guest et al. 2021); EFSA 2015 for limits
enum Supplement {
  creatine('Creatine monohydrate'),
  protein('Protein powder'),
  caffeine('Caffeine');

  const Supplement(this.label);

  final String label;

  /// Whether prices can be compared. Coffee is the usual source of caffeine.
  bool get priced => this != caffeine;

  /// Active grams a day used to compare prices.
  double dailyGrams(BodyProfile profile) => switch (this) {
    creatine => 5,
    protein => max(20, proteinGap(profile)),
    caffeine => 0,
  };

  static double proteinGap(BodyProfile p) =>
      max(0, DailyTarget.proteinPerKg * p.weightKg - p.proteinG);

  String amount(BodyProfile profile) => switch (this) {
    creatine => '3 to 5 g a day, at any time',
    protein => switch (proteinGap(profile).round()) {
      0 => 'You do not need it',
      final gap => 'About $gap g of protein a day',
    },
    caffeine =>
      'Up to ${min(200, (3 * profile.weightKg / 10).round() * 10)} mg, about '
          'an hour before training',
  };

  String why(BodyProfile profile) => switch (this) {
    creatine =>
      'The best-supported supplement for strength and muscle. Expect 1 or 2 kg '
          'of water weight at first.',
    protein =>
      proteinGap(profile) < 0.5
          ? 'You already eat enough protein for growth.'
          : 'Fills the gap between what you eat and your target. Food does the '
                'job just as well.',
    caffeine =>
      'Can make hard sets feel easier. A mug of coffee has roughly 100 mg. '
          'Keep the whole day under 400 mg, and skip it late in the day if it '
          'hurts your sleep.',
  };
}
