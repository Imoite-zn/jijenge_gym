import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../progress/log_sheet.dart';
import '../progress/training.dart';
import '../theme.dart';
import 'anatomy_viewer.dart';
import 'exercise.dart';

/// One exercise: the 3D model, the muscles it works and how to do it.
class ExercisePage extends StatefulWidget {
  const ExercisePage({
    super.key,
    required this.exercise,
    required this.muscles,
    required this.store,
    this.focus,
  });

  final Exercise exercise;
  final Map<String, Muscle> muscles;
  final TrainingStore store;

  /// Muscle to show on its own at first.
  final String? focus;

  @override
  State<ExercisePage> createState() => _ExercisePageState();
}

class _ExercisePageState extends State<ExercisePage> {
  /// The muscle shown on its own, or null for all of them.
  late String? _focus = widget.focus;

  @override
  Widget build(BuildContext context) {
    final exercise = widget.exercise;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.colors.field,
        titleSpacing: 0,
        title: Text(exercise.name),
      ),
      body: LayoutBuilder(
        builder: (context, size) {
          final wide = size.maxWidth > size.maxHeight && size.maxWidth >= 700;
          return Flex(
            direction: wide ? Axis.horizontal : Axis.vertical,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 6,
                child: ColoredBox(
                  color: context.colors.field,
                  child: AnatomyViewer.exercise(exercise, focus: _focus),
                ),
              ),
              Expanded(flex: 5, child: _details(context)),
            ],
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 10, 20, 14),
        child: FilledButton.icon(
          icon: const Icon(LucideIcons.plus),
          label: const Text('Log sets'),
          onPressed: () => showLogSheet(context, widget.store, exercise),
        ),
      ),
    );
  }

  Widget _details(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final exercise = widget.exercise;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      children: [
        for (final role in MuscleRole.values) ...[
          Row(
            children: [
              // A plate, seen from the front.
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: role.color(context), width: 5),
                ),
              ),
              const SizedBox(width: 8),
              Text(role.label, style: text.titleMedium),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            children: [
              for (final id in exercise.muscleIds(role))
                ChoiceChip(
                  label: Text(widget.muscles[id]!.name),
                  selected: _focus == id,
                  onSelected: (on) => setState(() => _focus = on ? id : null),
                ),
            ],
          ),
          if (exercise.muscleIds(role).contains(_focus))
            _MuscleFacts(widget.muscles[_focus]!),
          const SizedBox(height: 14),
        ],
        const SizedBox(height: 6),
        Text('How to do it', style: text.titleLarge),
        const SizedBox(height: 10),
        for (final (i, cue) in exercise.cues.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  child: Text('${i + 1}', style: text.titleMedium),
                ),
                Expanded(child: Text(cue, style: text.bodyLarge)),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Text('You need: ${exercise.equipment}', style: text.bodySmall),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => showLicensePage(
              context: context,
              applicationName: 'Jijenge Gym',
            ),
            child: const Text('3D figure: Z-Anatomy, BodyParts3D (CC BY-SA)'),
          ),
        ),
      ],
    );
  }
}

class _MuscleFacts extends StatelessWidget {
  const _MuscleFacts(this.muscle);

  final Muscle muscle;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.colors.field,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        spacing: 6,
        children: [
          for (final (label, value) in [
            ('Starts', muscle.starts),
            ('Attaches', muscle.attaches),
            ('Does', muscle.does),
          ])
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: MediaQuery.textScalerOf(context).scale(78),
                  child: Text(
                    label,
                    style: text.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Expanded(child: Text(value, style: text.bodyMedium)),
              ],
            ),
        ],
      ),
    );
  }
}
