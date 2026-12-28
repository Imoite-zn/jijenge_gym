import 'package:flutter/material.dart';

import 'progress/training.dart';
import 'workout/workout_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFA64F49),
          surface: const Color(0xFFFAF9F7),
        ),
      ),
      home: WorkoutPage(store: store),
    );
  }
}
