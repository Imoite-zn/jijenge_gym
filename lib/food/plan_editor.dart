import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../progress/training.dart';
import '../search/search_page.dart';
import '../toast.dart';
import 'diet_plan.dart';
import 'food.dart';
import 'food_page.dart';
import 'nutrient_bars.dart';

/// Writes a day of meals, for the user or for a nutritionist's client.
class PlanEditorPage extends StatefulWidget {
  const PlanEditorPage({
    super.key,
    required this.store,
    required this.foods,
    this.plan,
  });

  final TrainingStore store;
  final Foods foods;
  final DietPlan? plan;

  @override
  State<PlanEditorPage> createState() => _PlanEditorPageState();
}

class _Row {
  _Row(this.foodId, int grams) : grams = TextEditingController(text: '$grams');

  final String foodId;
  final TextEditingController grams;

  int? get value {
    final g = int.tryParse(grams.text);
    return g == null || g < 1 || g > 2000 ? null : g;
  }
}

class _MealDraft {
  _MealDraft(String name) : name = TextEditingController(text: name);

  final TextEditingController name;
  final rows = <_Row>[];

  void dispose() {
    name.dispose();
    for (final r in rows) {
      r.grams.dispose();
    }
  }
}

class _PlanEditorPageState extends State<PlanEditorPage> {
  late final _author = TextEditingController(text: widget.plan?.author);
  late final _note = TextEditingController(text: widget.plan?.note);
  late final List<_MealDraft> _meals = [
    if (widget.plan case final plan?)
      for (final m in plan.meals)
        _MealDraft(m.name)
          ..rows.addAll([for (final p in m.portions) _Row(p.foodId, p.grams)])
    else
      for (final name in ['Breakfast', 'Lunch', 'Dinner']) _MealDraft(name),
  ];

  /// The client's target once their message is pasted; until then the user's.
  Nutrients? _client;

  Nutrients? get _target {
    final profile = widget.store.profile;
    return _client ??
        (profile == null
            ? null
            : DailyTarget(profile, widget.store.plan).nutrients);
  }

  @override
  void dispose() {
    _author.dispose();
    _note.dispose();
    for (final m in _meals) {
      m.dispose();
    }
    super.dispose();
  }

  DietPlan _draft() => DietPlan(
    author: _author.text.trim(),
    note: _note.text.trim(),
    meals: [
      for (final (i, m) in _meals.indexed)
        if (m.rows.any((r) => r.value != null))
          Meal(
            m.name.text.trim().isEmpty ? 'Meal ${i + 1}' : m.name.text.trim(),
            [
              for (final r in m.rows)
                if (r.value case final grams?) Portion(r.foodId, grams),
            ],
          ),
    ],
  );

  /// The plan if it can be used, otherwise null after saying why.
  DietPlan? _ready() {
    if (_meals.any((m) => m.rows.any((r) => r.value == null))) {
      showToast(context, 'Every amount must be from 1 to 2000 g');
      return null;
    }
    final plan = _draft();
    if (plan.meals.isEmpty) {
      showToast(context, 'Add at least one food first');
      return null;
    }
    return plan;
  }

  Future<void> _use() async {
    final plan = _ready();
    if (plan == null) return;
    final before = widget.store.diet;
    await widget.store.setDiet(plan);
    if (!mounted) return;
    showToast(
      context,
      'Diet plan saved',
      action: before == null ? null : 'Undo',
      onAction: () => widget.store.setDiet(before),
    );
    Navigator.of(context).pop();
  }

  Future<void> _copy() async {
    final plan = _ready();
    if (plan == null) return;
    if (plan.author.isEmpty) {
      showToast(context, 'Add your name so your client knows who wrote it');
      return;
    }
    await Clipboard.setData(
      ClipboardData(
        text:
            'Your diet plan from ${plan.author} is ready. Copy this whole '
            'message, then open Jijenge Gym and choose Food > Paste a plan.\n\n'
            '${ShareCode.encode(ShareCode.plan, plan.toJson())}',
      ),
    );
    if (mounted) {
      showToast(
        context,
        'Plan copied',
        detail: 'Send it to your client in any chat',
      );
    }
  }

  Future<void> _pasteRequest() async {
    final message = await askForMessage(
      context,
      title: 'Paste client details',
      hint: 'The whole message from your client',
    );
    if (message == null || !mounted) return;
    Nutrients? target;
    try {
      final data = ShareCode.decode(ShareCode.request, message);
      if (data != null) target = Nutrients.fromJson(data);
    } catch (_) {
      // Damaged: handled as nothing found below.
    }
    if (target == null) {
      return showToast(
        context,
        'No details found in that message',
        detail: 'Copy all of it, including the long code at the end',
      );
    }
    setState(() => _client = target);
    showToast(context, 'Now writing to your client\'s target');
  }

  void _addFood(_MealDraft meal) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => SearchPage(
          hint: 'Food',
          emptyTip: 'Try a simpler name, such as rice or chicken.',
          items: [
            for (final f in widget.foods.values)
              SearchItem(
                group: 'Per 100 g',
                title: f.name,
                detail:
                    '${f.per100g.kcal.round()} kcal, '
                    '${f.per100g.protein.round()} g protein, '
                    '${f.per100g.carbs.round()} g carbs, '
                    '${f.per100g.fat.round()} g fat',
                onSelect: () =>
                    setState(() => meal.rows.add(_Row(f.id, f.portion))),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(titleSpacing: 0, title: const Text('Write a plan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Text(
            _client != null
                ? 'Compared with your client\'s target'
                : _target != null
                ? 'Compared with your own target'
                : 'Daily total',
            style: text.titleMedium,
          ),
          NutrientBars(total: _draft().total(widget.foods), target: _target),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              icon: const Icon(LucideIcons.clipboardPaste, size: 20),
              label: const Text('Writing for a client? Paste their details'),
              onPressed: _pasteRequest,
            ),
          ),
          for (final meal in _meals) _mealCard(context, meal),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            icon: const Icon(LucideIcons.plus, size: 20),
            label: const Text('Add a meal'),
            onPressed: _meals.length < 12
                ? () => setState(() => _meals.add(_MealDraft('Snack')))
                : null,
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _note,
            minLines: 2,
            maxLines: 6,
            maxLength: 1000,
            decoration: const InputDecoration(
              labelText: 'Advice (optional)',
              alignLabelWithHint: true,
            ),
          ),
          TextField(
            controller: _author,
            maxLength: 60,
            decoration: const InputDecoration(
              labelText: 'Written by',
              helperText: 'Needed only when you send the plan to a client.',
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 10, 20, 14),
        child: Row(
          spacing: 10,
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 52),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: _copy,
                child: const Text('Copy for client'),
              ),
            ),
            Expanded(
              child: FilledButton(
                onPressed: _use,
                child: const Text('Use myself'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mealCard(BuildContext context, _MealDraft meal) {
    final text = Theme.of(context).textTheme;
    return Padding(
      key: ObjectKey(meal),
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: meal.name,
                  style: text.titleMedium,
                  inputFormatters: [LengthLimitingTextInputFormatter(40)],
                  decoration: const InputDecoration(labelText: 'Meal'),
                ),
              ),
              IconButton(
                icon: const Icon(LucideIcons.trash2, size: 20),
                tooltip: 'Remove this meal',
                onPressed: () {
                  final at = _meals.indexOf(meal);
                  setState(() => _meals.removeAt(at));
                  if (meal.rows.isEmpty) return;
                  showToast(
                    context,
                    'Meal removed',
                    action: 'Undo',
                    onAction: () {
                      if (mounted) {
                        setState(
                          () => _meals.insert(at.clamp(0, _meals.length), meal),
                        );
                      }
                    },
                  );
                },
              ),
            ],
          ),
          for (final row in meal.rows)
            Padding(
              key: ObjectKey(row),
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Expanded(child: Text(widget.foods[row.foodId]!.name)),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 96,
                    child: TextField(
                      controller: row.grams,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        suffixText: 'g',
                        isDense: true,
                        errorText: row.value == null ? '1 to 2000' : null,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 20),
                    tooltip: 'Remove ${widget.foods[row.foodId]!.name}',
                    onPressed: () => setState(() => meal.rows.remove(row)),
                  ),
                ],
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(LucideIcons.plus, size: 20),
              label: const Text('Add food'),
              onPressed: meal.rows.length < 30 ? () => _addFood(meal) : null,
            ),
          ),
        ],
      ),
    );
  }
}
