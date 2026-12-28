import 'package:flutter/material.dart';

import '../workout/anatomy_viewer.dart';
import '../workout/exercise.dart';
import 'growth.dart';
import 'plan_page.dart';
import 'profile_page.dart';
import 'training.dart';

/// The user's own figure, growing along a one-year timeline.
class ProgressPage extends StatefulWidget {
  const ProgressPage({super.key, required this.store, required this.catalogue});

  final TrainingStore store;
  final Catalogue catalogue;

  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> {
  static const _exaggeration = 3.0;

  int? _week;
  double? _consistency;
  bool _exaggerate = false;

  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  void _editProfile() => _open(ProfilePage(store: widget.store));

  void _editPlan() => _open(
    PlanPage(store: widget.store, exercises: widget.catalogue.exercises),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My progress')),
      body: ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) {
          final store = widget.store;
          final profile = store.profile;
          if (profile == null) {
            return _Prompt(
              'Add your body and diet details to see how your muscles could '
                  'grow.',
              'Add details',
              _editProfile,
            );
          }
          if (store.plan.isEmpty) {
            return _Prompt(
              'Set up a weekly plan and we will show what it could build.',
              'Make a plan',
              _editPlan,
            );
          }
          return _timeline(
            GrowthModel(
              profile: profile,
              exercises: widget.catalogue.exercises,
              plan: store.plan,
              logs: store.logs,
              start: store.start,
              now: store.now(),
            ),
          );
        },
      ),
    );
  }

  Widget _timeline(GrowthModel model) {
    final consistency = _consistency ?? model.consistency ?? 1;
    final week = _week ?? GrowthModel.horizonWeeks;
    final gains = model.timeline(consistency)[week];
    final start = model.startingSize;
    final scale = _exaggerate ? _exaggeration : 1;
    final viewer = ColoredBox(
      color: AnatomyViewer.background,
      child: AnatomyViewer.figure(
        label: 'Your 3D figure at week $week',
        sizes: {
          for (final id in widget.catalogue.muscles.keys)
            id: (
              (1 + start) * (1 + (gains[id] ?? 0) * scale) - 1,
              ((gains[id] ?? 0) / 0.15).clamp(0, 1).toDouble(),
            ),
        },
      ),
    );
    final details = _details(model, gains, week, consistency);
    return LayoutBuilder(
      builder: (context, size) {
        final wide = size.maxWidth > size.maxHeight && size.maxWidth >= 700;
        return Flex(
          direction: wide ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: viewer),
            Expanded(child: details),
          ],
        );
      },
    );
  }

  Widget _details(
    GrowthModel model,
    Map<String, double> gains,
    int week,
    double consistency,
  ) {
    final text = Theme.of(context).textTheme;
    final measured = model.consistency;
    final ranked = gains.entries.where((e) => e.value >= 0.01).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        Text(switch (week - model.currentWeek) {
          0 => 'Week $week (now)',
          < 0 when week == 0 => 'Week 0 (start)',
          < 0 => 'Week $week, from your log',
          _ => 'Week $week, if you keep going',
        }, style: text.titleMedium),
        Slider(
          value: week.toDouble(),
          max: GrowthModel.horizonWeeks.toDouble(),
          divisions: GrowthModel.horizonWeeks,
          label: 'Week $week',
          semanticFormatterCallback: (v) => 'Week ${v.round()}',
          onChanged: (v) => setState(() => _week = v.round()),
        ),
        Text('Sticking to ${(consistency * 100).round()}% of the plan'),
        Slider(
          value: consistency,
          divisions: 20,
          label: '${(consistency * 100).round()}%',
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
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Exaggerate the change 3 times'),
          subtitle: Text(
            _exaggerate
                ? 'The figure is not to scale.'
                : 'The figure is to scale. Real growth is subtle.',
          ),
          value: _exaggerate,
          onChanged: (v) => setState(() => _exaggerate = v),
        ),
        const SizedBox(height: 8),
        Text('Estimated muscle size gain', style: text.titleMedium),
        const SizedBox(height: 4),
        if (ranked.isEmpty)
          const Text('No growth expected here. Try a later week.'),
        for (final MapEntry(key: id, value: gain) in ranked)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(child: Text(widget.catalogue.muscles[id]!)),
                Text(
                  '${_percent(gain * GrowthModel.lowResponse)} to '
                  '${_percent(gain * GrowthModel.highResponse)}%',
                ),
              ],
            ),
          ),
        for (final tip in _tips(model)) ...[
          const SizedBox(height: 12),
          Text(tip),
        ],
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              onPressed: _editPlan,
              child: const Text('Edit plan'),
            ),
            OutlinedButton(
              onPressed: _editProfile,
              child: const Text('Edit body and diet'),
            ),
          ],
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

  static String _percent(double x) => (x * 100).toStringAsFixed(0);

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

class _Prompt extends StatelessWidget {
  const _Prompt(this.message, this.action, this.onPressed);

  final String message;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onPressed, child: Text(action)),
          ],
        ),
      ),
    );
  }
}
