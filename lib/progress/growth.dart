import 'dart:math';

import '../workout/exercise.dart';
import 'training.dart';

/// Estimates how muscles respond to training. An average, not a promise.
///
/// Taken from research:
///  * A set counts fully for main movers and half for helpers (Pelland et al.,
///    preprint). More weekly sets help, by less each time.
///  * Load barely matters for size when sets are hard (Schoenfeld et al. 2017).
///  * Protein stops helping at about 1.6 g/kg a day (Morton et al. 2018).
///  * A deficit of about 500 kcal a day cancels lean gains (Murphy & Koehler
///    2022).
///  * Drug-free men in one study topped out near a fat-free mass index of 25
///    (Kouri et al. 1995).
///
/// Chosen by us, and worth tuning against real user data: [_yearOne] and the
/// other gain ceilings, the time constants, the exact curve shapes, the
/// maintenance dose and the fat-free mass index figures for women.
class GrowthModel {
  GrowthModel({
    required this.profile,
    required this.exercises,
    required this.plan,
    this.logs = const [],
    DateTime? start,
    DateTime? now,
  }) : start = start ?? now ?? DateTime.now(),
       now = now ?? DateTime.now();

  final BodyProfile profile;
  final List<Exercise> exercises;
  final Map<String, PlanItem> plan;
  final List<SessionLog> logs;
  final DateTime start;
  final DateTime now;

  static const horizonWeeks = 52;

  /// Around this average, most people land between these multiples of it.
  static const lowResponse = 0.5, highResponse = 1.6;

  static const _yearOne = 0.22;
  static const _growWeeks = 26.0, _fadeWeeks = 20.0;
  static const _maintenanceSets = 3.0;

  int weekOf(DateTime date) => date.difference(start).inDays ~/ 7;
  int get currentWeek => max(0, weekOf(now));

  // --- body

  /// Percent; from BMI, age and sex (Deurenberg et al. 1991) if not measured.
  double get bodyFat {
    final bmi = profile.weightKg / pow(profile.heightCm / 100, 2);
    final estimate =
        1.2 * bmi +
        0.23 * profile.age -
        (profile.sex == Sex.male ? 10.8 : 0) -
        5.4;
    return profile.bodyFat ?? estimate.clamp(5, 60).toDouble();
  }

  /// Fat-free mass index, adjusted to a height of 1.8 m.
  double get leanIndex {
    final h = profile.heightCm / 100;
    final lean = profile.weightKg * (1 - bodyFat / 100);
    return lean / (h * h) + 6.1 * (1.8 - h);
  }

  double get _typicalIndex => profile.sex == Sex.male ? 20 : 16.5;
  double get _topIndex => profile.sex == Sex.male ? 25 : 21.5;

  /// How much bigger or smaller than typical the figure starts out.
  double get startingSize =>
      (leanIndex / _typicalIndex - 1).clamp(-0.25, 0.35).toDouble();

  /// Less room to grow the closer someone is to a natural ceiling.
  double get _room => ((_topIndex - leanIndex) / (_topIndex - _typicalIndex))
      .clamp(0.1, 1)
      .toDouble();

  // --- diet

  double get proteinFactor =>
      min(1, 0.5 + 0.5 * profile.proteinG / profile.weightKg / 1.6);

  double get energyFactor {
    final b = profile.calorieBalance;
    if (b < 0) return max(0, 0.85 * (1 + b / 500));
    return 0.85 + 0.15 * min(1, b / 250);
  }

  double get _ceiling =>
      _yearOne *
      switch (profile.experience) {
        Experience.beginner => 1.0,
        Experience.intermediate => 0.4,
        Experience.advanced => 0.18,
      } *
      _room *
      proteinFactor *
      energyFactor;

  // --- training

  /// Sets outside 5 to 30 reps count for less.
  static double setValue(int reps) => switch (reps) {
    <= 0 => 0,
    < 5 || > 30 => 0.7,
    _ => 1,
  };

  void _credit(Map<String, double> into, String exerciseId, double sets) {
    for (final e in exercises) {
      if (e.id != exerciseId) continue;
      for (final id in e.muscleIds(MuscleRole.primary)) {
        into[id] = (into[id] ?? 0) + sets;
      }
      for (final id in e.muscleIds(MuscleRole.secondary)) {
        into[id] = (into[id] ?? 0) + sets / 2;
      }
    }
  }

  Map<String, double> plannedSets(double consistency) {
    final out = <String, double>{};
    plan.forEach((id, p) {
      _credit(out, id, p.days * p.sets * setValue(p.reps) * consistency);
    });
    return out;
  }

  Map<String, double> loggedSets(int week) {
    final out = <String, double>{};
    for (final log in logs) {
      if (weekOf(log.date) != week) continue;
      _credit(
        out,
        log.exerciseId,
        log.reps.fold(0, (sum, reps) => sum + setValue(reps)),
      );
    }
    return out;
  }

  /// Share of planned sets done over the last four finished weeks, or null
  /// before the first week is over.
  double? get consistency {
    final weeks = min(4, currentWeek);
    if (weeks == 0 || plan.isEmpty) return null;
    var planned = 0, done = 0;
    for (final MapEntry(key: id, value: p) in plan.entries) {
      for (var w = currentWeek - weeks; w < currentWeek; w++) {
        final sets = logs
            .where((l) => l.exerciseId == id && weekOf(l.date) == w)
            .fold(0, (sum, l) => sum + l.reps.length);
        planned += p.days * p.sets;
        done += min(sets, p.days * p.sets);
      }
    }
    return planned == 0 ? null : done / planned;
  }

  /// Relative size gain per muscle for weeks 0..[horizonWeeks]: what was
  /// logged so far, then the plan kept up to [futureConsistency].
  List<Map<String, double>> timeline(double futureConsistency) {
    final future = plannedSets(futureConsistency);
    var gain = <String, double>{};
    final out = [gain];
    for (var week = 0; week < horizonWeeks; week++) {
      final sets = week < currentWeek ? loggedSets(week) : future;
      gain = {
        for (final id in {...gain.keys, ...sets.keys})
          id: _nextWeek(gain[id] ?? 0, sets[id] ?? 0),
      };
      out.add(gain);
    }
    return out;
  }

  double _nextWeek(double gain, double sets) {
    final target = _ceiling * (1 - exp(-sets / 6));
    if (target > gain) return gain + (target - gain) / _growWeeks;
    if (sets >= _maintenanceSets) return gain;
    return gain + (target - gain) / _fadeWeeks;
  }
}
