import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';

import '../progress/training.dart';

/// Energy and the three nutrients a diet plan is built from.
class Nutrients {
  const Nutrients({
    this.kcal = 0,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
  });

  final double kcal, protein, carbs, fat;

  Nutrients operator +(Nutrients o) => Nutrients(
    kcal: kcal + o.kcal,
    protein: protein + o.protein,
    carbs: carbs + o.carbs,
    fat: fat + o.fat,
  );

  Nutrients operator *(double by) => Nutrients(
    kcal: kcal * by,
    protein: protein * by,
    carbs: carbs * by,
    fat: fat * by,
  );

  Map<String, dynamic> toJson() => {
    'kcal': kcal.round(),
    'protein': protein.round(),
    'carbs': carbs.round(),
    'fat': fat.round(),
  };

  factory Nutrients.fromJson(Map<String, dynamic> j) {
    double read(String key) =>
        (j[key] as num).toDouble().clamp(0, 20000).toDouble();
    return Nutrients(
      kcal: read('kcal'),
      protein: read('protein'),
      carbs: read('carbs'),
      fat: read('fat'),
    );
  }
}

class Food {
  Food.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      name = j['name'] as String,
      portion = j['portion'] as int,
      per100g = Nutrients(
        kcal: (j['kcal'] as num).toDouble(),
        protein: (j['protein'] as num).toDouble(),
        carbs: (j['carbs'] as num).toDouble(),
        fat: (j['fat'] as num).toDouble(),
      );

  /// Number in the USDA database.
  final String id;
  final String name;

  /// Usual amount in grams.
  final int portion;
  final Nutrients per100g;
}

/// Every food a plan can use, by id. See `tool/food/build_foods.py`.
typedef Foods = Map<String, Food>;

Future<Foods> loadFoods() async {
  final source = await rootBundle.loadString('assets/food/foods.json');
  return {
    for (final f in jsonDecode(source) as List)
      (f as Map<String, dynamic>)['id'] as String: Food.fromJson(f),
  };
}

/// A day of eating that fits the user's body, goal and training.
class DailyTarget {
  DailyTarget(this.profile, Map<String, PlanItem> plan)
    : weeklySets = plan.values.fold(0, (sum, p) => sum + p.days * p.sets);

  final BodyProfile profile;
  final int weeklySets;

  /// Grams of protein per kg a day beyond which studies see no more growth
  /// (Morton et al. 2018). The growth forecast uses the same figure.
  static const proteinPerKg = 1.6;

  /// Energy used at rest (Mifflin-St Jeor 1990).
  double get resting =>
      10 * profile.weightKg +
      6.25 * profile.heightCm -
      5 * profile.age +
      (profile.sex == Sex.male ? 5 : -161);

  /// Daily average cost of lifting: about 3 minutes a set at 5 times resting
  /// effort, less the resting energy already counted.
  double get lifting => weeklySets * 3 / 60 * (5 - 1) * profile.weightKg / 7;

  /// Energy that keeps weight steady. 1.4 stands for a mostly seated day.
  double get maintenance => resting * 1.4 + lifting;

  double get _wanted => maintenance + profile.calorieBalance;

  /// Whether the calorie goal was too low to suggest and has been raised.
  bool get raised => _wanted < resting;

  Nutrients get nutrients {
    final kcal = max(_wanted, resting);
    final protein = proteinPerKg * profile.weightKg;
    // A quarter of the energy, but never less than 0.6 g/kg.
    final fat = max(kcal * 0.25 / 9, 0.6 * profile.weightKg);
    return Nutrients(
      kcal: kcal,
      protein: protein,
      fat: fat,
      carbs: max(0, (kcal - protein * 4 - fat * 9) / 4),
    );
  }
}
