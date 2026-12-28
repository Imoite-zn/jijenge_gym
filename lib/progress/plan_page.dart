import 'package:flutter/material.dart';

import '../workout/exercise.dart';
import 'training.dart';

/// Weekly plan: which exercises, how often, how many sets and reps.
class PlanPage extends StatelessWidget {
  const PlanPage({super.key, required this.store, required this.exercises});

  final TrainingStore store;
  final List<Exercise> exercises;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Weekly plan')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            for (final e in exercises) ...[
              SwitchListTile(
                title: Text(e.name),
                value: store.plan.containsKey(e.id),
                onChanged: (on) => store.setPlanItem(
                  e.id,
                  on ? const PlanItem(days: 2, sets: 3, reps: 10) : null,
                ),
              ),
              if (store.plan[e.id] case final item?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Wrap(
                    spacing: 20,
                    children: [
                      NumberStepper(
                        label: 'Days a week',
                        value: item.days,
                        max: 7,
                        onChanged: (v) => store.setPlanItem(
                          e.id,
                          PlanItem(days: v, sets: item.sets, reps: item.reps),
                        ),
                      ),
                      NumberStepper(
                        label: 'Sets',
                        value: item.sets,
                        max: 10,
                        onChanged: (v) => store.setPlanItem(
                          e.id,
                          PlanItem(days: item.days, sets: v, reps: item.reps),
                        ),
                      ),
                      NumberStepper(
                        label: 'Reps',
                        value: item.reps,
                        max: 50,
                        onChanged: (v) => store.setPlanItem(
                          e.id,
                          PlanItem(days: item.days, sets: item.sets, reps: v),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class NumberStepper extends StatelessWidget {
  const NumberStepper({
    super.key,
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
    this.min = 1,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label),
        IconButton(
          icon: const Icon(Icons.remove),
          tooltip: 'Fewer: $label',
          onPressed: value > min ? () => onChanged(value - 1) : null,
        ),
        Text('$value', style: Theme.of(context).textTheme.titleMedium),
        IconButton(
          icon: const Icon(Icons.add),
          tooltip: 'More: $label',
          onPressed: value < max ? () => onChanged(value + 1) : null,
        ),
      ],
    );
  }
}

/// Bottom sheet for entering the reps of each set just done.
Future<void> showLogSheet(
  BuildContext context,
  TrainingStore store,
  Exercise exercise,
) async {
  final reps = await showModalBottomSheet<List<int>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _LogSheet(exercise, store.plan[exercise.id]),
  );
  if (reps == null) return;
  await store.log(exercise.id, reps);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('Logged ${reps.length} sets of ${exercise.name}.')),
  );
}

class _LogSheet extends StatefulWidget {
  const _LogSheet(this.exercise, this.plan);

  final Exercise exercise;
  final PlanItem? plan;

  @override
  State<_LogSheet> createState() => _LogSheetState();
}

class _LogSheetState extends State<_LogSheet> {
  late final List<int> _reps = List.filled(
    widget.plan?.sets ?? 3,
    widget.plan?.reps ?? 10,
    growable: true,
  );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.exercise.name,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < _reps.length; i++)
              NumberStepper(
                label: 'Set ${i + 1} reps',
                value: _reps[i],
                max: 100,
                onChanged: (v) => setState(() => _reps[i] = v),
              ),
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() => _reps.add(_reps.last)),
                  child: const Text('Add set'),
                ),
                TextButton(
                  onPressed: _reps.length > 1
                      ? () => setState(_reps.removeLast)
                      : null,
                  child: const Text('Remove set'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(_reps),
              child: const Text('Log sets'),
            ),
          ],
        ),
      ),
    );
  }
}
