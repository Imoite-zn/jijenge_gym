import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'training.dart';

/// Body and diet details behind the growth estimate.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.store});

  final TrainingStore store;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _form = GlobalKey<FormState>();
  late final BodyProfile? _old = widget.store.profile;
  late Sex? _sex = _old?.sex;
  late Experience _experience = _old?.experience ?? Experience.beginner;
  late double _balance = (_old?.calorieBalance ?? 0).toDouble();
  late final _age = _field(_old?.age);
  late final _height = _field(_old?.heightCm);
  late final _weight = _field(_old?.weightKg);
  late final _bodyFat = _field(_old?.bodyFat);
  late final _protein = _field(_old?.proteinG);

  static TextEditingController _field(num? value) => TextEditingController(
    text: value == null ? '' : '$value'.replaceFirst(RegExp(r'\.0$'), ''),
  );

  static double? _read(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceFirst(',', '.'));

  @override
  void dispose() {
    for (final c in [_age, _height, _weight, _bodyFat, _protein]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _number(
    TextEditingController controller,
    String label,
    String unit,
    double low,
    double high, {
    bool optional = false,
    String? help,
    String? tooLow,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9.,]'))],
        decoration: InputDecoration(
          labelText: label,
          suffixText: unit,
          helperText: help,
          helperMaxLines: 3,
          errorMaxLines: 3,
          border: const OutlineInputBorder(),
        ),
        validator: (text) {
          if (optional && (text ?? '').trim().isEmpty) return null;
          final value = _read(controller);
          if (value != null && value < low && tooLow != null) return tooLow;
          if (value == null || value < low || value > high) {
            return 'Enter a number from ${low.round()} to ${high.round()}.';
          }
          return null;
        },
      ),
    );
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await widget.store.setProfile(
      BodyProfile(
        sex: _sex!,
        age: _read(_age)!.floor(),
        heightCm: _read(_height)!,
        weightKg: _read(_weight)!,
        bodyFat: _read(_bodyFat),
        experience: _experience,
        calorieBalance: _balance.round(),
        proteinG: _read(_protein)!,
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final kcal = _balance.round();
    return Scaffold(
      appBar: AppBar(title: const Text('Body and diet')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            DropdownButtonFormField<Sex>(
              initialValue: _sex,
              decoration: const InputDecoration(
                labelText: 'Sex',
                helperText: 'Sets the typical lean mass we compare you with.',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: Sex.female, child: Text('Female')),
                DropdownMenuItem(value: Sex.male, child: Text('Male')),
              ],
              validator: (value) => value == null ? 'Choose one.' : null,
              onChanged: (value) => _sex = value,
            ),
            const SizedBox(height: 16),
            _number(
              _age,
              'Age',
              'years',
              18,
              100,
              tooLow: 'Growth estimates are for adults aged 18 and over.',
            ),
            _number(_height, 'Height', 'cm', 120, 230),
            _number(_weight, 'Weight', 'kg', 35, 250),
            _number(
              _bodyFat,
              'Body fat (optional)',
              '%',
              3,
              60,
              optional: true,
              help: 'Leave empty and we estimate it from your measurements.',
            ),
            DropdownButtonFormField<Experience>(
              initialValue: _experience,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Lifting experience',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final e in Experience.values)
                  DropdownMenuItem(value: e, child: Text(e.label)),
              ],
              onChanged: (value) => _experience = value!,
            ),
            const SizedBox(height: 24),
            Text('Diet', style: text.titleMedium),
            const SizedBox(height: 12),
            _number(_protein, 'Protein per day', 'g', 20, 400),
            Text(switch (kcal) {
              0 => 'Calories: about what you burn',
              > 0 => 'Calories: about $kcal a day more than you burn',
              _ => 'Calories: about ${-kcal} a day less than you burn',
            }),
            Slider(
              value: _balance,
              min: -750,
              max: 750,
              divisions: 15,
              label: '${kcal > 0 ? '+' : ''}$kcal kcal',
              semanticFormatterCallback: (v) => '${v.round()} calories',
              onChanged: (v) => setState(() => _balance = v),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _save, child: const Text('Save')),
            const SizedBox(height: 12),
            Text(
              'Stored in the app on this device. We never receive it.',
              style: text.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
