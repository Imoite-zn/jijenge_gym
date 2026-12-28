import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'progress/plan_page.dart';
import 'progress/progress_page.dart';
import 'progress/training.dart';
import 'workout/exercise.dart';
import 'workout/workout_page.dart';

/// The three main tabs.
class Home extends StatefulWidget {
  const Home({super.key, required this.store});

  final TrainingStore store;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late final Future<Catalogue> _catalogue = loadCatalogue();
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    void openPlan() => setState(() => _tab = 1);
    return Scaffold(
      body: FutureBuilder(
        future: _catalogue,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('The exercises did not load. Restart the app.'),
            );
          }
          final catalogue = snapshot.data;
          if (catalogue == null) return const SizedBox.expand();
          return switch (_tab) {
            0 => WorkoutPage(
              store: store,
              catalogue: catalogue,
              onPlan: openPlan,
            ),
            1 => PlanPage(store: store, exercises: catalogue.exercises),
            _ => ProgressPage(
              store: store,
              catalogue: catalogue,
              onPlan: openPlan,
            ),
          };
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(LucideIcons.dumbbell),
            label: 'Workouts',
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.calendarDays),
            label: 'Plan',
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.trendingUp),
            label: 'Progress',
          ),
        ],
      ),
    );
  }
}
