import 'package:flutter/material.dart';

import '../progress/progress_page.dart';
import '../progress/training.dart';
import 'anatomy_viewer.dart';
import 'exercise.dart';
import 'exercise_page.dart';

/// Exercise library: every card opens the animated 3D model.
class WorkoutPage extends StatefulWidget {
  const WorkoutPage({super.key, required this.store});

  final TrainingStore store;

  @override
  State<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends State<WorkoutPage> {
  late final Future<Catalogue> _catalogue = loadCatalogue();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Workouts'),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.trending_up),
            label: const Text('My progress'),
            onPressed: () async {
              final catalogue = await _catalogue;
              if (!context.mounted) return;
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      ProgressPage(store: widget.store, catalogue: catalogue),
                ),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: FutureBuilder(
        future: _catalogue,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Could not load the exercises.'));
          }
          final exercises = snapshot.data?.exercises ?? const [];
          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 260,
              // Leave room for the labels at large text sizes.
              mainAxisExtent: 170 + MediaQuery.textScalerOf(context).scale(62),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: exercises.length,
            itemBuilder: (context, i) =>
                _ExerciseCard(exercises[i], widget.store),
          );
        },
      ),
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard(this.exercise, this.store);

  final Exercise exercise;
  final TrainingStore store;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card.outlined(
      clipBehavior: Clip.antiAlias,
      color: AnatomyViewer.background,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ExercisePage(exercise: exercise, store: store),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Image.asset(
                exercise.thumbnail,
                excludeFromSemantics: true,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exercise.name,
                    style: text.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    exercise.muscles[MuscleRole.primary]!.join(', '),
                    style: text.bodySmall?.copyWith(
                      color: MuscleRole.primary.color,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
