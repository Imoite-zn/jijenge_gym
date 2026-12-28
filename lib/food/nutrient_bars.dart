import 'package:flutter/material.dart';

import '../theme.dart';
import 'food.dart';

/// Energy and nutrients, each against its target when there is one.
class NutrientBars extends StatelessWidget {
  const NutrientBars({super.key, this.total, this.target})
    : assert(total != null || target != null);

  final Nutrients? total;
  final Nutrients? target;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget row(String label, String unit, double Function(Nutrients) of) {
      final has = total == null ? null : of(total!);
      final aim = target == null ? null : of(target!);
      final amount = [
        if (has != null) '${has.round()}',
        if (aim != null) '${aim.round()}',
      ].join(' of ');
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(label, style: text.bodyLarge)),
                Text('$amount $unit', style: text.titleMedium),
              ],
            ),
            if (has != null && aim != null && aim > 0) ...[
              const SizedBox(height: 5),
              LinearProgressIndicator(
                value: (has / aim).clamp(0, 1),
                minHeight: 6,
                color: context.colors.ink,
                backgroundColor: context.colors.line,
                borderRadius: BorderRadius.circular(3),
                semanticsLabel: '$label compared with target',
              ),
            ],
          ],
        ),
      );
    }

    return Column(
      children: [
        row('Energy', 'kcal', (n) => n.kcal),
        row('Protein', 'g', (n) => n.protein),
        row('Carbs', 'g', (n) => n.carbs),
        row('Fat', 'g', (n) => n.fat),
      ],
    );
  }
}
