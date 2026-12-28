import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jijenge_gym/main.dart';
import 'package:jijenge_gym/progress/number_stepper.dart';
import 'package:jijenge_gym/progress/training.dart';
import 'package:jijenge_gym/search/match.dart';
import 'package:jijenge_gym/toast.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<TrainingStore> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final store = TrainingStore();
    await tester.runAsync(() async {
      await tester.pumpWidget(MyApp(store: store));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    return store;
  }

  test('search forgives slips but not nonsense', () {
    expect(matchScore('Bench press', 'bench'), greaterThan(0.8));
    expect(matchScore('Bench press', 'press bench'), greaterThan(0.8));
    expect(matchScore('Bench press', 'bp'), greaterThan(0));
    expect(matchScore('Deadlift', 'daedlift'), greaterThan(0));
    expect(matchScore('Back squat', 'sqaut'), greaterThan(0));
    expect(matchScore('Hamstrings', 'hamstrngs'), greaterThan(0));
    expect(matchScore('Bench press', 'curl'), 0);
    expect(matchScore('Bench press', 'bench curl'), 0);
    expect(matchScore('Back squat', 'back'), greaterThan(0.8));
  });

  testWidgets('Ctrl+K finds a muscle and opens it on the model', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    await pumpApp(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.textContaining('Nothing matches'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'glutes');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(find.text('Drives the hips forward'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('removing a lift can be undone', (tester) async {
    final store = await pumpApp(tester);
    const item = PlanItem(days: 3, sets: 5, reps: 5);
    await store.setPlanItem('back_squat', item);
    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(store.plan, isEmpty);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.plan['back_squat'], item);
    expect(find.text('Back squat removed'), findsNothing);
  });

  testWidgets('messages leave by themselves or with a swipe', (tester) async {
    await pumpApp(tester);
    final context = tester.element(find.text('Plan'));
    showToast(context, 'One');
    await tester.pumpAndSettle();
    expect(find.text('One'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('One'), findsNothing);

    showToast(context, 'Two');
    await tester.pumpAndSettle();
    await tester.drag(find.text('Two'), const Offset(0, 60));
    await tester.pumpAndSettle();
    expect(find.text('Two'), findsNothing);
  });

  testWidgets('holding a stepper button keeps counting', (tester) async {
    var value = 3;
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: StatefulBuilder(
            builder: (_, setState) => NumberStepper(
              label: 'Reps',
              value: value,
              max: 12,
              onChanged: (v) => setState(() => value = v),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('More: Reps'));
    await tester.pump();
    expect(value, 4);
    final press = await tester.startGesture(
      tester.getCenter(find.byTooltip('More: Reps')),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(value, inInclusiveRange(7, 11));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(value, 12);
    await press.up();
    await tester.pump();
    await tester.tap(find.byTooltip('Fewer: Reps'));
    await tester.pump(const Duration(seconds: 2));
    expect(value, 11);
  });

  testWidgets('the dark theme can be chosen and is remembered', (tester) async {
    final store = await pumpApp(tester);
    await tester.tap(find.byTooltip('Light or dark'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    final context = tester.element(find.text('All exercises'));
    expect(Theme.of(context).brightness, Brightness.dark);
    final again = TrainingStore();
    await again.load();
    expect(again.theme, store.theme);
    expect(again.theme, ThemeMode.dark);
  });
}
