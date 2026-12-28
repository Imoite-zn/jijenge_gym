import 'package:flutter/material.dart';

import '../theme.dart';
import '../toast.dart';
import '../workout/exercise.dart';
import 'number_stepper.dart';
import 'training.dart';

/// Weekly plan: which exercises, how often, how many sets and reps.
class PlanPage extends StatelessWidget {
  const PlanPage({super.key, required this.store, required this.exercises});

  final TrainingStore store;
  final List<Exercise> exercises;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Weekly plan')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final sets = store.plan.values.fold(0, (n, p) => n + p.days * p.sets);
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(
                  store.plan.isEmpty
                      ? 'Turn on the lifts you want to do each week.'
                      : '${store.plannedThisWeek} lifts and $sets sets a week',
                  style: text.bodyLarge,
                ),
              ),
              for (final e in exercises) ...[
                const Divider(),
                _exercise(context, e),
              ],
            ],
          );
        },
      ),
    );
  }

  void _remove(BuildContext context, Exercise e, PlanItem item) {
    store.setPlanItem(e.id, null);
    showToast(
      context,
      '${e.name} removed',
      action: 'Undo',
      onAction: () => store.setPlanItem(e.id, item),
    );
  }

  Widget _exercise(BuildContext context, Exercise e) {
    final item = store.plan[e.id];
    void set({int? days, int? sets, int? reps}) => store.setPlanItem(
      e.id,
      PlanItem(
        days: days ?? item!.days,
        sets: sets ?? item!.sets,
        reps: reps ?? item!.reps,
      ),
    );
    return Column(
      children: [
        SwitchListTile(
          contentPadding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
          secondary: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: item == null ? context.colors.field : Jijenge.yellow,
              borderRadius: BorderRadius.circular(6),
            ),
            clipBehavior: Clip.antiAlias,
            child: Transform.scale(
              scale: 1.35,
              child: Image.asset(
                item == null ? e.thumbnail(context) : e.lightThumbnail(context),
                excludeFromSemantics: true,
              ),
            ),
          ),
          title: Text(e.name, style: Theme.of(context).textTheme.titleMedium),
          value: item != null,
          onChanged: (on) =>
              on ? set(days: 2, sets: 3, reps: 10) : _remove(context, e, item!),
        ),
        if (item != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(96, 0, 12, 10),
            child: Column(
              children: [
                NumberStepper(
                  label: 'Days a week',
                  value: item.days,
                  max: 7,
                  onChanged: (v) => set(days: v),
                ),
                NumberStepper(
                  label: 'Sets',
                  value: item.sets,
                  max: 10,
                  onChanged: (v) => set(sets: v),
                ),
                NumberStepper(
                  label: 'Reps',
                  value: item.reps,
                  max: 50,
                  onChanged: (v) => set(reps: v),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
