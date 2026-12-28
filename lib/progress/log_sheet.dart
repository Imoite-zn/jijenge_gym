import 'package:flutter/material.dart';

import '../toast.dart';
import '../workout/exercise.dart';
import 'number_stepper.dart';
import 'training.dart';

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
  final entry = store.logs.last;
  final sets = reps.length == 1 ? '1 set' : '${reps.length} sets';
  final planned = store.plan.containsKey(exercise.id);
  showToast(
    context,
    'Logged $sets of ${exercise.name}',
    detail: planned
        ? '${store.finishedThisWeek} of ${store.plannedThisWeek} planned lifts '
              'done this week'
        : null,
    action: 'Undo',
    onAction: () => store.undoLog(entry),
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
