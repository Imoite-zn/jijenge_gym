import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'home.dart';
import 'progress/training.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Archivo',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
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
    return MaterialApp(
      title: 'Jijenge Gym',
      theme: Jijenge.theme,
      home: Home(store: store),
    );
  }
}
