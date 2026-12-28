import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../progress/training.dart';
import '../theme.dart';
import 'exercise.dart';
import 'exercise_page.dart';
import 'loaded_bar.dart';

/// Home tab: what to do next, then the exercise library.
class WorkoutPage extends StatefulWidget {
  const WorkoutPage({
    super.key,
    required this.store,
    required this.catalogue,
    required this.onPlan,
    required this.onSearch,
  });

  final TrainingStore store;
  final Catalogue catalogue;
  final VoidCallback onPlan;
  final VoidCallback onSearch;

  @override
  State<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends State<WorkoutPage> {
  String? _group;

  void _open(Exercise exercise) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ExercisePage(
        exercise: exercise,
        muscles: widget.catalogue.muscles,
        store: widget.store,
      ),
    ),
  );

  Set<String> _groups(Exercise e) => {
    for (final id in e.muscleIds(MuscleRole.primary))
      widget.catalogue.muscles[id]!.group,
  };

  @override
  Widget build(BuildContext context) {
    final all = widget.catalogue.exercises;
    final groups = {for (final e in all) ..._groups(e)};
    final shown = [
      for (final e in all)
        if (_group == null || _groups(e).contains(_group)) e,
    ];
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.dark,
      child: ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) => CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _hero(all)),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                child: Text(
                  'All exercises',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  spacing: 8,
                  children: [
                    for (final group in [null, ...groups])
                      ChoiceChip(
                        label: Text(group ?? 'All'),
                        selected: _group == group,
                        onSelected: (_) => setState(() => _group = group),
                      ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 230,
                  // Leave room for the labels at large text sizes.
                  mainAxisExtent:
                      172 + MediaQuery.textScalerOf(context).scale(56),
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                ),
                itemCount: shown.length,
                itemBuilder: (context, i) => _tile(shown[i]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The one loud element of the app: a plate-yellow field with the next lift.
  /// Yellow in both themes, so what sits on it always uses the light one.
  Widget _hero(List<Exercise> all) {
    final text = Jijenge.light.textTheme;
    final store = widget.store;
    final next = store.nextUp;
    final hasPlan = store.plan.isNotEmpty;
    final exercise = all.firstWhere(
      (e) => e.id == next,
      orElse: () => all.first,
    );
    final item = store.plan[next];
    final (title, line, action, onTap) = switch ((hasPlan, item)) {
      (false, _) => (
        'Build your week',
        'Pick your lifts and see what they could build.',
        'Make a plan',
        widget.onPlan,
      ),
      (true, final item?) => (
        exercise.name,
        'Next up: ${item.sets} sets of ${item.reps}',
        'Start',
        () => _open(exercise),
      ),
      _ => (
        'Week done',
        'Every planned lift is logged. Rest up.',
        'See your plan',
        widget.onPlan,
      ),
    };
    return Theme(
      data: Jijenge.light,
      child: ColoredBox(
        color: Jijenge.yellow,
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 8, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 9),
                        child: Text(
                          title,
                          style: Jijenge.cast(30, Jijenge.onYellow),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(LucideIcons.search),
                      color: Jijenge.onYellow,
                      tooltip: 'Search',
                      onPressed: widget.onSearch,
                    ),
                    _themeMenu(),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 10),
                          Text(line, style: text.bodyLarge),
                          const SizedBox(height: 18),
                          FilledButton(onPressed: onTap, child: Text(action)),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 6,
                      // A set height, so nothing jumps when the image loads.
                      child: SizedBox(
                        height: 200,
                        child: Image.asset(
                          exercise.lightThumbnail(context),
                          excludeFromSemantics: true,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (hasPlan) ...[
                const SizedBox(height: 12),
                LoadedBar(
                  done: store.finishedThisWeek,
                  planned: store.plannedThisWeek,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                  child: Text(
                    '${store.finishedThisWeek} of ${store.plannedThisWeek} '
                    'planned lifts done this week',
                    style: text.titleMedium,
                  ),
                ),
              ] else
                const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _themeMenu() => PopupMenuButton<ThemeMode>(
    icon: const Icon(LucideIcons.sunMoon),
    iconColor: Jijenge.onYellow,
    tooltip: 'Light or dark',
    initialValue: widget.store.theme,
    onSelected: widget.store.setTheme,
    itemBuilder: (_) => const [
      PopupMenuItem(value: ThemeMode.system, child: Text('Match my phone')),
      PopupMenuItem(value: ThemeMode.light, child: Text('Light')),
      PopupMenuItem(value: ThemeMode.dark, child: Text('Dark')),
    ],
  );

  Widget _tile(Exercise exercise) {
    final text = Theme.of(context).textTheme;
    final item = widget.store.plan[exercise.id];
    final names = [
      for (final id in exercise.muscleIds(MuscleRole.primary))
        widget.catalogue.muscles[id]!.name,
    ];
    return Semantics(
      button: true,
      child: InkWell(
        onTap: () => _open(exercise),
        borderRadius: BorderRadius.circular(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: context.colors.field,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Image.asset(
                  exercise.thumbnail(context),
                  excludeFromSemantics: true,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              exercise.name,
              style: text.titleMedium,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              item == null
                  ? names.join(', ')
                  : '${widget.store.doneThisWeek(exercise.id)} of '
                        '${item.days} done this week',
              style: text.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
