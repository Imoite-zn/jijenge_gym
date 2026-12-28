import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jijenge_gym/main.dart';
import 'package:jijenge_gym/progress/growth.dart';
import 'package:jijenge_gym/progress/growth_chart.dart';
import 'package:jijenge_gym/progress/training.dart';
import 'package:jijenge_gym/workout/exercise.dart';
import 'package:shared_preferences/shared_preferences.dart';

BodyProfile body({
  double weightKg = 75,
  double? bodyFat = 18,
  Experience experience = Experience.beginner,
  int calorieBalance = 250,
  double proteinG = 130,
}) => BodyProfile(
  sex: Sex.male,
  age: 28,
  heightCm: 178,
  weightKg: weightKg,
  bodyFat: bodyFat,
  experience: experience,
  calorieBalance: calorieBalance,
  proteinG: proteinG,
);

const squats = {'back_squat': PlanItem(days: 2, sets: 5, reps: 10)};
final monday = DateTime(2026, 1, 5, 18);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<Exercise> exercises;
  setUpAll(() async => exercises = (await loadCatalogue()).exercises);

  double quads(
    BodyProfile profile, {
    Map<String, PlanItem> plan = squats,
    double consistency = 1,
    int week = 52,
  }) =>
      GrowthModel(
        profile: profile,
        exercises: exercises,
        plan: plan,
        start: monday,
        now: monday,
      ).timeline(consistency)[week]['quads'] ??
      0;

  test('a beginner gains a plausible amount', () {
    expect(quads(body(), week: 0), 0);
    expect(quads(body(), week: 12), inInclusiveRange(0.04, 0.09));
    expect(quads(body()), inInclusiveRange(0.10, 0.20));
  });

  test('training, consistency and reps matter', () {
    const more = {'back_squat': PlanItem(days: 3, sets: 5, reps: 10)};
    const few = {'back_squat': PlanItem(days: 2, sets: 5, reps: 2)};
    const light = {'back_squat': PlanItem(days: 2, sets: 5, reps: 20)};
    expect(quads(body(), plan: more), greaterThan(quads(body())));
    expect(quads(body(), consistency: .5), lessThan(quads(body())));
    expect(quads(body(), consistency: 0), 0);
    expect(quads(body(), plan: few), lessThan(quads(body())));
    expect(quads(body(), plan: light), quads(body()));
  });

  test('body and diet matter', () {
    final base = quads(body());
    expect(quads(body(proteinG: 60)), lessThan(base));
    expect(quads(body(calorieBalance: -250)), lessThan(base));
    expect(quads(body(calorieBalance: -500)), 0);
    expect(quads(body(experience: Experience.advanced)), lessThan(base));
    expect(quads(body(weightKg: 92, bodyFat: 12)), lessThan(base));
  });

  test('past weeks come from the log, and time off loses size', () {
    GrowthModel at(int week, List<SessionLog> logs) => GrowthModel(
      profile: body(),
      exercises: exercises,
      plan: squats,
      logs: logs,
      start: monday,
      now: monday.add(Duration(days: 7 * week)),
    );
    final logs = [
      for (var w = 0; w < 10; w++)
        SessionLog(monday.add(Duration(days: 7 * w)), 'back_squat', [
          10,
          10,
          10,
          10,
          10,
        ]),
    ];
    final model = at(20, logs);
    final line = model.timeline(1);
    expect(at(10, logs).consistency, 0.5);
    expect(model.consistency, 0);
    expect(line[10]['quads'], greaterThan(0));
    expect(line[20]['quads'], lessThan(line[10]['quads']!));
    expect(line[52]['quads'], greaterThan(line[20]['quads']!));
    expect(at(0, const []).consistency, isNull);
  });

  test('entries survive a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TrainingStore(clock: () => monday);
    await store.setProfile(body(bodyFat: null));
    await store.setPlanItem('back_squat', squats['back_squat']);
    await store.log('back_squat', [10, 8]);
    final again = TrainingStore();
    await again.load();
    expect(again.profile!.toJson(), store.profile!.toJson());
    expect(again.plan['back_squat']!.sets, 5);
    expect(again.logs.single.reps, [10, 8]);
    expect(again.start, monday);
  });

  test('the week fills up as planned lifts are logged', () async {
    SharedPreferences.setMockInitialValues({});
    var now = monday;
    final store = TrainingStore(clock: () => now);
    await store.setPlanItem('back_squat', squats['back_squat']);
    await store.setPlanItem(
      'deadlift',
      const PlanItem(days: 1, sets: 3, reps: 5),
    );
    await store.log('back_squat', [10]);
    expect(store.nextUp, 'deadlift');
    await store.log('deadlift', [5]);
    expect(store.finishedThisWeek, 2);
    await store.undoLog(store.logs.last);
    expect(store.finishedThisWeek, 1);
    now = monday.add(const Duration(days: 7));
    expect(store.finishedThisWeek, 0);
  });

  testWidgets('shows the timeline once body and plan are set', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    SharedPreferences.setMockInitialValues({});
    final store = TrainingStore();
    await tester.runAsync(() async {
      await tester.pumpWidget(MyApp(store: store));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    expect(find.text('Add your details'), findsOneWidget);
    await store.setProfile(body());
    await tester.pumpAndSettle();
    expect(find.text('Make a plan'), findsOneWidget);
    await store.setPlanItem('back_squat', squats['back_squat']);
    await tester.pumpAndSettle();
    expect(find.text('Week 52, if you keep going'), findsOneWidget);
    final chart = find.byType(GrowthChart);
    await tester.tapAt(tester.getCenter(chart));
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp(r'^Week 2\d, ')), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });
}
