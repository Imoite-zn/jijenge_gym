import 'dart:math';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme.dart';
import '../workout/anatomy_viewer.dart';
import '../workout/exercise.dart';
import 'growth.dart';
import 'growth_chart.dart';
import 'profile_page.dart';
import 'training.dart';

/// The user's own figure, growing along a one-year timeline.
class ProgressPage extends StatefulWidget {
  const ProgressPage({
    super.key,
    required this.store,
    required this.catalogue,
    required this.onPlan,
  });

  final TrainingStore store;
  final Catalogue catalogue;
  final VoidCallback onPlan;

  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> {
  static const _exaggeration = 3.0;

  int _week = GrowthModel.horizonWeeks;
  double? _consistency;
  String? _muscle;
  bool _exaggerate = false;

  void _editProfile() => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => ProfilePage(store: widget.store)),
  );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final store = widget.store;
        final profile = store.profile;
        return Scaffold(
          appBar: AppBar(
            backgroundColor: context.colors.field,
            title: const Text('Progress'),
            actions: [
              if (profile != null)
                TextButton.icon(
                  icon: const Icon(LucideIcons.userRound, size: 20),
                  label: const Text('Body and diet'),
                  onPressed: _editProfile,
                ),
              const SizedBox(width: 8),
            ],
          ),
          body: profile == null
              ? _Prompt(
                  title: 'See yourself grow',
                  message:
                      'Your height, weight and diet shape how much muscle '
                      'your training builds.',
                  action: 'Add your details',
                  onPressed: _editProfile,
                )
              : store.plan.isEmpty
              ? _Prompt(
                  title: 'Now pick your lifts',
                  message: 'Your weekly plan drives the forecast.',
                  action: 'Make a plan',
                  onPressed: widget.onPlan,
                )
              : _timeline(
                  GrowthModel(
                    profile: profile,
                    exercises: widget.catalogue.exercises,
                    plan: store.plan,
                    logs: store.logs,
                    start: store.start,
                    now: store.now(),
                  ),
                ),
        );
      },
    );
  }

  Widget _timeline(GrowthModel model) {
    final consistency = _consistency ?? model.consistency ?? 1;
    final timeline = model.timeline(consistency);
    final gains = timeline[_week];
    final start = model.startingSize;
    final scale = _exaggerate ? _exaggeration : 1;
    final viewer = ColoredBox(
      color: context.colors.field,
      child: AnatomyViewer.figure(
        label: 'Your 3D figure at week $_week',
        sizes: {
          for (final id in widget.catalogue.muscles.keys)
            id: (
              (1 + start) * (1 + (gains[id] ?? 0) * scale) - 1,
              ((gains[id] ?? 0) / 0.15).clamp(0, 1).toDouble(),
            ),
        },
      ),
    );
    final details = _details(model, timeline, consistency);
    return LayoutBuilder(
      builder: (context, size) {
        final wide = size.maxWidth > size.maxHeight && size.maxWidth >= 700;
        return Flex(
          direction: wide ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 4, child: viewer),
            Expanded(flex: 5, child: details),
          ],
        );
      },
    );
  }

  Widget _details(
    GrowthModel model,
    List<Map<String, double>> timeline,
    double consistency,
  ) {
    final text = Theme.of(context).textTheme;
    final measured = model.consistency;
    final muscles = widget.catalogue.muscles;
    // Order by the end of the year, so rows stay put while scrubbing.
    double end(String id) => timeline.last[id] ?? 0;
    final ids = {for (final week in timeline) ...week.keys}.toList()
      ..sort((a, b) => end(b).compareTo(end(a)));
    if (ids.isEmpty) ids.add('quads');
    final selected = ids.contains(_muscle) ? _muscle! : ids.first;
    final line = [for (final week in timeline) week[selected] ?? 0.0];
    // One axis for every muscle and consistency, so curves compare fairly.
    final best = model
        .timeline(1)
        .expand((week) => week.values)
        .followedBy(timeline.expand((week) => week.values))
        .fold(0.0, max);
    final top = max(1, (best * GrowthModel.highResponse * 10).ceil()) / 10;
    final when = switch (_week - model.currentWeek) {
      0 => 'now',
      < 0 when _week == 0 => 'your start',
      < 0 => 'from your log',
      _ => 'if you keep going',
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Text(muscles[selected]!.name, style: text.titleMedium),
        Text(_range(line[_week]), style: text.headlineMedium),
        Text('Week $_week, $when', style: text.bodyMedium),
        const SizedBox(height: 8),
        GrowthChart(
          gains: line,
          top: top,
          currentWeek: min(model.currentWeek, GrowthModel.horizonWeeks),
          week: _week,
          valueLabel: _range(line[_week]),
          onWeek: (week) => setState(() => _week = week),
        ),
        const SizedBox(height: 4),
        Text(
          'Drag to move through the year. The shaded band is where most '
          'people land; the dashed line is the forecast.',
          style: text.bodySmall,
        ),
        for (final tip in _tips(model))
          Container(
            margin: const EdgeInsets.only(top: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Jijenge.yellow,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              tip,
              style: text.bodyMedium?.copyWith(color: Jijenge.onYellow),
            ),
          ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Text('Sticking to the plan', style: text.titleMedium),
            ),
            Text('${(consistency * 100).round()}%', style: text.titleMedium),
          ],
        ),
        Slider(
          value: consistency,
          divisions: 20,
          semanticFormatterCallback: (v) => '${(v * 100).round()} percent',
          onChanged: (v) => setState(() => _consistency = v),
        ),
        Text(
          measured == null
              ? 'Log your sets and this will follow your real consistency.'
              : 'You did ${(measured * 100).round()}% of your planned sets in '
                    'recent weeks.',
          style: text.bodySmall,
        ),
        const SizedBox(height: 24),
        Text('Every muscle at week $_week', style: text.titleLarge),
        const SizedBox(height: 8),
        for (final id in ids)
          _MuscleRow(
            name: muscles[id]!.name,
            value: _range(timeline[_week][id] ?? 0),
            share: (timeline[_week][id] ?? 0) / max(best, 0.001),
            selected: id == selected,
            onTap: () => setState(() => _muscle = id),
          ),
        const SizedBox(height: 16),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Exaggerate the figure 3 times', style: text.titleMedium),
          subtitle: Text(
            _exaggerate
                ? 'The figure is not to scale.'
                : 'The figure is to scale. Real growth is subtle.',
          ),
          value: _exaggerate,
          onChanged: (v) => setState(() => _exaggerate = v),
        ),
        const SizedBox(height: 16),
        Text(
          'These are estimates for healthy adults, based on averages from '
          'training studies. They assume your sets are hard, with about 3 '
          'reps or fewer left at the end. People respond very differently, '
          'and some fall outside the ranges shown. This is not medical '
          'advice. The figure shows muscle only, not body fat.',
          style: text.bodySmall,
        ),
      ],
    );
  }

  static String _range(double gain) {
    if (gain < 0.01) return 'No change yet';
    String percent(double x) => (x * 100).toStringAsFixed(0);
    return '${percent(gain * GrowthModel.lowResponse)} to '
        '${percent(gain * GrowthModel.highResponse)}% bigger';
  }

  static List<String> _tips(GrowthModel model) {
    final goal = (model.profile.weightKg * 1.6).round();
    return [
      if (model.energyFactor == 0)
        'At this calorie deficit the estimate is no new muscle. A smaller '
            'deficit leaves room for growth.'
      else if (model.profile.calorieBalance < 0)
        'Eating less than you burn is slowing the estimate.',
      if (model.proteinFactor < 1)
        'Protein is holding the estimate back. Studies see benefits up to '
            'about $goal g a day at your weight.',
    ];
  }
}

class _MuscleRow extends StatelessWidget {
  const _MuscleRow({
    required this.name,
    required this.value,
    required this.share,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final String value;
  final double share;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style: selected ? text.titleMedium : text.bodyLarge,
                    ),
                  ),
                  Text(value, style: text.bodyMedium),
                ],
              ),
              const SizedBox(height: 5),
              FractionallySizedBox(
                widthFactor: share.clamp(0.004, 1),
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: MuscleRole.primary
                        .color(context)
                        .withValues(alpha: selected ? 1 : 0.45),
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(4),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Prompt extends StatelessWidget {
  const _Prompt({
    required this.title,
    required this.message,
    required this.action,
    required this.onPressed,
  });

  final String title;
  final String message;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.colors.field,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Image.asset(
              thumbnailOf('stand', context),
              excludeFromSemantics: true,
              filterQuality: FilterQuality.medium,
            ),
          ),
          Container(
            color: context.colors.page,
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 8),
                Text(message, style: Theme.of(context).textTheme.bodyLarge),
                const SizedBox(height: 18),
                FilledButton(onPressed: onPressed, child: Text(action)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
