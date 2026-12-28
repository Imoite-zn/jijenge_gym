import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'home.dart';
import 'progress/training.dart';
import 'theme.dart';
import 'workout/exercise.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Archivo',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
    yield LicenseEntryWithLineBreaks([
      '3D figures (Z-Anatomy, BodyParts3D)',
    ], await rootBundle.loadString('LICENCES.md'));
  });
  final store = TrainingStore();
  await store.load();
  runApp(MyApp(store: store));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.store});

  final TrainingStore store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      child: Home(store: store),
      builder: (_, home) => FigureSex(
        sex: store.profile?.sex ?? Sex.male,
        child: MaterialApp(
          title: 'Jijenge Gym',
          theme: Jijenge.light,
          darkTheme: Jijenge.dark,
          themeMode: store.theme,
          // No fade: the 3D viewer loads once, with the colours it is given.
          themeAnimationDuration: Duration.zero,
          home: home,
        ),
      ),
    );
  }
}
