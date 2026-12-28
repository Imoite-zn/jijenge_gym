import 'package:flutter/material.dart';

import '../progress/plan_page.dart';
import '../progress/training.dart';
import 'anatomy_viewer.dart';
import 'exercise.dart';

/// One exercise: the 3D model with the muscles it works and how to do it.
class ExercisePage extends StatelessWidget {
  const ExercisePage({super.key, required this.exercise, required this.store});

  final Exercise exercise;
  final TrainingStore store;

  @override
  Widget build(BuildContext context) {
    final viewer = ColoredBox(
      color: AnatomyViewer.background,
      child: AnatomyViewer.exercise(exercise),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(exercise.name),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Log sets'),
            onPressed: () => showLogSheet(context, store, exercise),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, size) {
          final wide = size.maxWidth > size.maxHeight && size.maxWidth >= 700;
          return Flex(
            direction: wide ? Axis.horizontal : Axis.vertical,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 3, child: viewer),
              Expanded(flex: 2, child: _Details(exercise)),
            ],
          );
        },
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details(this.exercise);

  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        for (final MapEntry(key: role, value: names)
            in exercise.muscles.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 4, right: 10),
                  child: CircleAvatar(radius: 6, backgroundColor: role.color),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(role.label, style: text.titleSmall),
                      Text(names.join(', '), style: text.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Text('How to do it', style: text.titleMedium),
        const SizedBox(height: 8),
        for (final (i, cue) in exercise.cues.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('${i + 1}. $cue', style: text.bodyMedium),
          ),
        const SizedBox(height: 8),
        Text('Equipment: ${exercise.equipment}', style: text.bodySmall),
      ],
    );
  }
}
