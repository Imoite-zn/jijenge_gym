import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart' show ChangeNotifier, ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../food/diet_plan.dart';
import '../food/food.dart';
import '../food/supplements.dart';

enum Sex { male, female }

enum Experience {
  beginner('Under 1 year of steady lifting'),
  intermediate('1 to 4 years'),
  advanced('Over 4 years');

  const Experience(this.label);
  final String label;
}

/// Body and diet, which decide how much of the training turns into muscle.
class BodyProfile {
  const BodyProfile({
    required this.sex,
    required this.age,
    required this.heightCm,
    required this.weightKg,
    this.bodyFat,
    required this.experience,
    required this.calorieBalance,
    required this.proteinG,
  });

  BodyProfile.fromJson(Map<String, dynamic> j)
    : sex = Sex.values.byName(j['sex'] as String),
      age = j['age'] as int,
      heightCm = (j['heightCm'] as num).toDouble(),
      weightKg = (j['weightKg'] as num).toDouble(),
      bodyFat = (j['bodyFat'] as num?)?.toDouble(),
      experience = Experience.values.byName(j['experience'] as String),
      calorieBalance = j['calorieBalance'] as int,
      proteinG = (j['proteinG'] as num).toDouble();

  final Sex sex;
  final int age;
  final double heightCm;
  final double weightKg;

  /// Percent, or null to estimate it from the other measurements.
  final double? bodyFat;
  final Experience experience;

  /// Daily calories eaten above (+) or below (-) maintenance.
  final int calorieBalance;
  final double proteinG;

  /// The same body with a different diet.
  BodyProfile withDiet({
    required int calorieBalance,
    required double proteinG,
  }) => BodyProfile(
    sex: sex,
    age: age,
    heightCm: heightCm,
    weightKg: weightKg,
    bodyFat: bodyFat,
    experience: experience,
    calorieBalance: calorieBalance,
    proteinG: proteinG,
  );

  Map<String, dynamic> toJson() => {
    'sex': sex.name,
    'age': age,
    'heightCm': heightCm,
    'weightKg': weightKg,
    'bodyFat': bodyFat,
    'experience': experience.name,
    'calorieBalance': calorieBalance,
    'proteinG': proteinG,
  };
}

class PlanItem {
  const PlanItem({required this.days, required this.sets, required this.reps});

  PlanItem.fromJson(Map<String, dynamic> j)
    : days = j['days'] as int,
      sets = j['sets'] as int,
      reps = j['reps'] as int;

  /// Sessions per week that include the exercise.
  final int days;
  final int sets;
  final int reps;

  Map<String, dynamic> toJson() => {'days': days, 'sets': sets, 'reps': reps};
}

/// One exercise done in one session: the reps of each set.
class SessionLog {
  const SessionLog(this.date, this.exerciseId, this.reps);

  SessionLog.fromJson(Map<String, dynamic> j)
    : date = DateTime.parse(j['date'] as String),
      exerciseId = j['exercise'] as String,
      reps = List<int>.from(j['reps'] as List);

  final DateTime date;
  final String exerciseId;
  final List<int> reps;

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'exercise': exerciseId,
    'reps': reps,
  };
}

/// Everything the user enters. Kept in local app storage, never uploaded.
class TrainingStore extends ChangeNotifier {
  TrainingStore({DateTime Function()? clock}) : now = clock ?? DateTime.now;

  static const _key = 'training.v1';

  final DateTime Function() now;
  ThemeMode theme = ThemeMode.system;
  BodyProfile? profile;
  Map<String, PlanItem> plan = {};
  DietPlan? diet;
  List<Offer> offers = [];

  /// Currency the user types prices in, such as KES.
  String currency = '';
  List<SessionLog> logs = [];

  /// When the current plan began; week 0 of the timeline.
  DateTime? start;

  Future<void> load() async {
    final source = (await SharedPreferences.getInstance()).getString(_key);
    if (source == null) return;
    final j = jsonDecode(source) as Map<String, dynamic>;
    theme = ThemeMode.values.asNameMap()[j['theme']] ?? ThemeMode.system;
    profile = j['profile'] == null
        ? null
        : BodyProfile.fromJson(j['profile'] as Map<String, dynamic>);
    plan = (j['plan'] as Map<String, dynamic>).map(
      (id, item) =>
          MapEntry(id, PlanItem.fromJson(item as Map<String, dynamic>)),
    );
    logs = [
      for (final log in j['logs'] as List)
        SessionLog.fromJson(log as Map<String, dynamic>),
    ];
    offers = [
      for (final o in j['offers'] as List? ?? [])
        Offer.fromJson(o as Map<String, dynamic>),
    ];
    currency = j['currency'] as String? ?? '';
    if (j['diet'] case final Map<String, dynamic> saved) {
      try {
        diet = DietPlan.fromJson(saved, await loadFoods());
      } on FormatException {
        diet = null; // uses a food that is no longer in the app
      }
    }
    start = DateTime.tryParse(j['start'] as String? ?? '');
    notifyListeners();
  }

  Future<void> _save() async {
    notifyListeners();
    await (await SharedPreferences.getInstance()).setString(
      _key,
      jsonEncode({
        'theme': theme.name,
        'profile': profile?.toJson(),
        'plan': plan.map((id, item) => MapEntry(id, item.toJson())),
        'logs': [for (final log in logs) log.toJson()],
        'start': start?.toIso8601String(),
        'diet': diet?.toJson(),
        'offers': [for (final offer in offers) offer.toJson()],
        'currency': currency,
      }),
    );
  }

  Future<void> setTheme(ThemeMode value) {
    theme = value;
    return _save();
  }

  Future<void> setDiet(DietPlan? value) {
    diet = value;
    return _save();
  }

  Future<void> addOffer(Offer offer, String inCurrency) {
    offers = [...offers, offer];
    currency = inCurrency;
    return _save();
  }

  Future<void> removeOffer(Offer offer) {
    offers = [...offers]..remove(offer);
    return _save();
  }

  Future<void> setProfile(BodyProfile value) {
    profile = value;
    return _save();
  }

  Future<void> setPlanItem(String exerciseId, PlanItem? item) {
    plan = {...plan}..remove(exerciseId);
    if (item != null) {
      plan[exerciseId] = item;
      start ??= now();
    }
    return _save();
  }

  /// First moment of the current plan week.
  DateTime get _weekStart {
    final from = start ?? now();
    final weeks = max(0, now().difference(from).inDays ~/ 7);
    return from.add(Duration(days: 7 * weeks));
  }

  /// Planned sessions of an exercise finished this week.
  int doneThisWeek(String exerciseId) {
    final from = _weekStart;
    final count = logs
        .where((l) => l.exerciseId == exerciseId && !l.date.isBefore(from))
        .length;
    return min(count, plan[exerciseId]?.days ?? 0);
  }

  int get plannedThisWeek => plan.values.fold(0, (sum, p) => sum + p.days);
  int get finishedThisWeek =>
      plan.keys.fold(0, (sum, id) => sum + doneThisWeek(id));

  /// The planned exercise furthest behind this week, or null when all done.
  String? get nextUp {
    String? best;
    var least = 1.0;
    plan.forEach((id, p) {
      final share = doneThisWeek(id) / p.days;
      if (share < least) {
        least = share;
        best = id;
      }
    });
    return best;
  }

  Future<void> undoLog(SessionLog entry) {
    logs = [...logs]..remove(entry);
    return _save();
  }

  Future<void> log(String exerciseId, List<int> reps) {
    logs = [...logs, SessionLog(now(), exerciseId, reps)];
    start ??= now();
    return _save();
  }
}
