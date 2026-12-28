import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jijenge_gym/main.dart';
import 'package:jijenge_gym/progress/training.dart';
import 'package:jijenge_gym/workout/exercise.dart';

/// The JSON chunk of a shipped figure.
Map<String, dynamic> readModel(Sex sex) {
  final bytes = File(
    'assets/workout/anatomy_${sex.name}.glb',
  ).readAsBytesSync();
  final length = ByteData.sublistView(bytes).getUint32(12, Endian.little);
  return jsonDecode(utf8.decode(bytes.sublist(20, 20 + length)))
      as Map<String, dynamic>;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final sex in Sex.values) {
    test(
      'the ${sex.name} figure has a clip and materials for every exercise',
      () async {
        final model = readModel(sex);
        Set<String> names(String key) => {
          for (final item in model[key] as List)
            (item as Map)['name'] as String,
        };
        final (:exercises, :muscles) = await loadCatalogue();
        expect({...exercises.map((e) => e.id), 'stand'}, names('animations'));
        final growing = {
          for (final mesh in model['meshes'] as List)
            if ((mesh as Map).containsKey('weights')) mesh['name'] as String,
        };
        expect(growing, muscles.keys.toSet());
        for (final e in exercises) {
          for (final role in MuscleRole.values) {
            expect(names('materials'), containsAll(e.json[role.name] as List));
          }
          await rootBundle.load(
            'assets/workout/thumbs/${sex.name}/${e.id}.webp',
          );
          await rootBundle.load(
            'assets/workout/thumbs/${sex.name}/dark/${e.id}.webp',
          );
        }
      },
    );
  }

  test('the figures are credited in the licences file', () async {
    final licences = await rootBundle.loadString('LICENCES.md');
    for (final credit in ['Z-Anatomy', 'BodyParts3D', 'by-sa/4.0']) {
      expect(licences, contains(credit));
    }
  });

  testWidgets('shows the figure matching the profile', (tester) async {
    for (final sex in Sex.values) {
      late String path;
      await tester.pumpWidget(
        FigureSex(
          sex: sex,
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                path = thumbnailOf('stand', context);
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      expect(path, 'assets/workout/thumbs/${sex.name}/stand.webp');
    }
  });

  testWidgets('opens an exercise from the library', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    await tester.runAsync(() async {
      await tester.pumpWidget(MyApp(store: TrainingStore()));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back squat'));
    await tester.pumpAndSettle();
    expect(find.text('Main movers'), findsOneWidget);
    await tester.tap(find.text('Quads'));
    await tester.pumpAndSettle();
    expect(find.text('Straightens the knee'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });
}
