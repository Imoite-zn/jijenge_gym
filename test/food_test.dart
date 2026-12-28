import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jijenge_gym/food/diet_plan.dart';
import 'package:jijenge_gym/food/food.dart';
import 'package:jijenge_gym/food/supplements.dart';
import 'package:jijenge_gym/main.dart';
import 'package:jijenge_gym/progress/training.dart';
import 'package:shared_preferences/shared_preferences.dart';

BodyProfile body({int balance = 0, double protein = 90}) => BodyProfile(
  sex: Sex.male,
  age: 30,
  heightCm: 180,
  weightKg: 80,
  experience: Experience.beginner,
  calorieBalance: balance,
  proteinG: protein,
);

const lunch = DietPlan(
  author: 'Test Writer',
  note: 'Drink water – and enjoy it',
  meals: [
    Meal('Lunch', [Portion('05064', 200), Portion('20045', 100)]),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('food energy agrees with its nutrients', () async {
    final foods = await loadFoods();
    expect(foods.length, greaterThan(70));
    for (final f in foods.values) {
      final n = f.per100g;
      // Fibre and rounding explain small gaps; big ones mean a wrong column.
      final sum = n.protein * 4 + n.carbs * 4 + n.fat * 9;
      expect(n.kcal, closeTo(sum, 25 + sum * 0.2), reason: f.name);
    }
  });

  test('daily target follows the body, the goal and the training', () {
    final rest = DailyTarget(body(), {});
    expect(rest.resting, 10 * 80 + 6.25 * 180 - 5 * 30 + 5); // 1780
    expect(rest.nutrients.kcal, closeTo(1780 * 1.4, 0.1));
    expect(rest.nutrients.protein, 128);
    final n = rest.nutrients;
    expect(n.protein * 4 + n.carbs * 4 + n.fat * 9, closeTo(n.kcal, 0.1));

    const plan = {'back_squat': PlanItem(days: 3, sets: 7, reps: 8)};
    expect(DailyTarget(body(), plan).maintenance - rest.maintenance, 48);
    expect(
      DailyTarget(body(balance: 250), {}).nutrients.kcal - n.kcal,
      closeTo(250, 0.1),
    );
    final low = DailyTarget(body(balance: -750), {});
    expect(low.raised, isTrue);
    expect(low.nutrients.kcal, low.resting);
  });

  test('a plan survives a chat message, and bad ones are refused', () async {
    final foods = await loadFoods();
    final code = ShareCode.encode(ShareCode.plan, lunch.toJson());
    final wrapped = code.replaceAllMapped(RegExp('.{40}'), (m) => '${m[0]}\n');
    final data = ShareCode.decode(ShareCode.plan, 'Hi!\n\n$wrapped\nBye');
    final plan = DietPlan.fromJson(data!, foods);
    expect(plan.note, lunch.note);
    expect(plan.total(foods).kcal, closeTo(165 * 2 + 130, 0.1));

    expect(ShareCode.decode(ShareCode.plan, 'no code here'), isNull);
    expect(ShareCode.decode(ShareCode.request, code), isNull);
    final cut = code.substring(0, code.length ~/ 2);
    expect(ShareCode.decode(ShareCode.plan, '$cut.'), isNull);

    Matcher refused = throwsA(anything);
    Map<String, dynamic> withPortion(Object? p) => {
      ...lunch.toJson(),
      'meals': [
        {
          'name': 'Lunch',
          'portions': [p],
        },
      ],
    };
    for (final bad in [
      ['99999', 100],
      ['05064', -5],
      ['05064', 99999],
      ['05064', 'lots'],
    ]) {
      expect(() => DietPlan.fromJson(withPortion(bad), foods), refused);
    }
    expect(
      () => DietPlan.fromJson({...lunch.toJson(), 'meals': []}, foods),
      refused,
    );
  });

  test('prices compare by what is in the pack', () {
    Offer offer(double price, double pack, double strength) => Offer(
      supplement: Supplement.protein,
      shop: 'x',
      price: price,
      packGrams: pack,
      strength: strength,
      seen: DateTime(2026),
    );
    // The cheaper bag holds much less protein, so it costs more to use.
    expect(
      offer(20, 1000, 0.8).costOf(30),
      lessThan(offer(16, 1000, 0.5).costOf(30)),
    );
    expect(offer(20, 1000, 0.8).costOf(40), closeTo(1, 1e-9));
  });

  test('food data is saved, and older saves still load', () async {
    SharedPreferences.setMockInitialValues({
      'training.v1': '{"profile":null,"plan":{},"logs":[],"start":null}',
    });
    final store = TrainingStore();
    await store.load();
    expect(store.diet, isNull);
    await store.setDiet(lunch);
    await store.addOffer(
      Offer(
        supplement: Supplement.creatine,
        shop: 'Corner shop',
        price: 10,
        packGrams: 300,
        strength: 1,
        seen: DateTime(2026),
      ),
      'KES',
    );
    final again = TrainingStore();
    await again.load();
    expect(again.diet!.author, 'Test Writer');
    expect(again.offers.single.shop, 'Corner shop');
    expect(again.currency, 'KES');
  });

  testWidgets('a pasted plan can be used in the forecast', (tester) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final store = TrainingStore();
    await store.setProfile(body());
    await tester.runAsync(() async {
      await tester.pumpWidget(MyApp(store: store));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Food'));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();

    Future<void> paste(String message) async {
      await tester.tap(find.text('Paste a plan'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), message);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
    }

    await paste('hello');
    expect(find.text('No plan found in that message'), findsOneWidget);
    expect(store.diet, isNull);
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    await paste(ShareCode.encode(ShareCode.plan, lunch.toJson()));
    expect(find.textContaining('Written by Test Writer'), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use this plan in my growth forecast'));
    await tester.pumpAndSettle();
    expect(store.profile!.proteinG, 65); // 200 g chicken, 100 g rice
    expect(store.profile!.calorieBalance, -750);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.profile!.proteinG, 90);
  });

  testWidgets('a nutritionist writes a plan for a client', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    SharedPreferences.setMockInitialValues({});
    final store = TrainingStore();
    await store.setProfile(body());
    await tester.runAsync(() async {
      await tester.pumpWidget(MyApp(store: store));
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await tester.tap(find.text('Food'));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    await tester.tap(find.text('Write a plan myself or for a client'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Paste their details'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).last,
      'Hi ${ShareCode.encode(ShareCode.request, const Nutrients(kcal: 3000, protein: 150, carbs: 400, fat: 80).toJson())}',
    );
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('0 of 3000 kcal'), findsOneWidget);

    await tester.tap(find.text('Add food').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'oats');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oats, dry'));
    await tester.pumpAndSettle();
    expect(find.text('227 of 3000 kcal'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Written by'), 'Ada');
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy for client'));
    await tester.pumpAndSettle();
    final foods = await tester.runAsync(loadFoods);
    final plan = DietPlan.fromJson(
      ShareCode.decode(ShareCode.plan, copied!)!,
      foods!,
    );
    expect(plan.author, 'Ada');
    expect(plan.meals.single.name, 'Breakfast');
    expect(plan.meals.single.portions.single.grams, 60);
  });
}
