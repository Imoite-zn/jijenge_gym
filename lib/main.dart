import 'package:flutter/material.dart';

import 'workout/workout_page.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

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
      home: const WorkoutPage(),
    );
  }
}
