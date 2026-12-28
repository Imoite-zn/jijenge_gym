import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../progress/profile_page.dart';
import '../progress/training.dart';
import '../prompt.dart';
import '../toast.dart';
import 'diet_plan.dart';
import 'food.dart';
import 'nutrient_bars.dart';
import 'plan_editor.dart';
import 'supplements_page.dart';

/// Food tab: daily targets, the diet plan and the way to supplements.
class FoodPage extends StatelessWidget {
  const FoodPage({super.key, required this.store, required this.foods});

  final TrainingStore store;
  final Future<Foods> foods;

  void _open(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Food')),
      body: FutureBuilder(
        future: foods,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('The food list did not load. Restart the app.'),
            );
          }
          final foods = snapshot.data;
          if (foods == null) return const SizedBox.expand();
          return ListenableBuilder(
            listenable: store,
            builder: (context, _) {
              final profile = store.profile;
              if (profile == null) {
                return Prompt(
                  title: 'Eat for your training',
                  message:
                      'Your body, goal and weekly plan set how much energy and '
                      'protein you need.',
                  action: 'Add your details',
                  onPressed: () => _open(context, ProfilePage(store: store)),
                );
              }
              return _content(context, foods, DailyTarget(profile, store.plan));
            },
          );
        },
      ),
    );
  }

  Widget _content(BuildContext context, Foods foods, DailyTarget target) {
    final text = Theme.of(context).textTheme;
    final diet = store.diet;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        Text(
          diet == null ? 'Your daily target' : 'Your plan and daily target',
          style: text.titleLarge,
        ),
        const SizedBox(height: 6),
        NutrientBars(total: diet?.total(foods), target: target.nutrients),
        const SizedBox(height: 6),
        Text(
          '${target.raised ? 'Your calorie goal was below what your body uses '
                    'at rest, so the target stops there. ' : ''}'
          'Estimated for a mostly seated day plus ${target.weeklySets} planned '
          'sets a week. If your weight does not move as you expect after 2 or '
          '3 weeks, adjust your calories.',
          style: text.bodySmall,
        ),
        TextButton.icon(
          style: TextButton.styleFrom(
            alignment: Alignment.centerLeft,
            padding: EdgeInsets.zero,
          ),
          icon: const Icon(LucideIcons.userRound, size: 20),
          label: const Text('Change body and diet'),
          onPressed: () => _open(context, ProfilePage(store: store)),
        ),
        const SizedBox(height: 20),
        if (diet == null)
          ..._noPlan(context, foods, target)
        else
          ..._plan(context, foods, target, diet),
        const SizedBox(height: 28),
        Text('Supplements', style: text.titleLarge),
        const SizedBox(height: 8),
        Text(
          'What is worth buying, how much you need, and which of the prices you '
          'have seen is the best deal.',
          style: text.bodyLarge,
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => _open(context, SupplementsPage(store: store)),
          child: const Text('See supplements'),
        ),
        const SizedBox(height: 24),
        Text(
          'Targets are general guidance for healthy adults, not medical '
          'advice. See a doctor or dietitian first if you are pregnant, have a '
          'health condition or have had an eating disorder. Food values: USDA '
          'National Nutrient Database, Release 28.',
          style: text.bodySmall,
        ),
      ],
    );
  }

  List<Widget> _noPlan(BuildContext context, Foods foods, DailyTarget target) {
    final text = Theme.of(context).textTheme;
    return [
      Text('Diet plan', style: text.titleLarge),
      const SizedBox(height: 8),
      Text(
        'Ask a nutritionist to write your meals. Copy your details, send them '
        'in any chat, then paste the plan you get back.',
        style: text.bodyLarge,
      ),
      const SizedBox(height: 14),
      FilledButton.icon(
        icon: const Icon(LucideIcons.copy, size: 20),
        label: const Text('Copy details for a nutritionist'),
        onPressed: () => _copyRequest(context, target),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        icon: const Icon(LucideIcons.clipboardPaste, size: 20),
        label: const Text('Paste a plan'),
        onPressed: () => _paste(context, foods),
      ),
      const SizedBox(height: 4),
      TextButton(
        onPressed: () =>
            _open(context, PlanEditorPage(store: store, foods: foods)),
        child: const Text('Write a plan myself or for a client'),
      ),
    ];
  }

  List<Widget> _plan(
    BuildContext context,
    Foods foods,
    DailyTarget target,
    DietPlan diet,
  ) {
    final text = Theme.of(context).textTheme;
    return [
      Row(
        children: [
          Expanded(child: Text('Diet plan', style: text.titleLarge)),
          PopupMenuButton<VoidCallback>(
            icon: const Icon(LucideIcons.ellipsis),
            tooltip: 'Plan options',
            onSelected: (run) => run(),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: () => _open(
                  context,
                  PlanEditorPage(store: store, foods: foods, plan: diet),
                ),
                child: const Text('Edit'),
              ),
              PopupMenuItem(
                value: () => _paste(context, foods),
                child: const Text('Paste a new plan'),
              ),
              PopupMenuItem(
                value: () => _copyRequest(context, target),
                child: const Text('Copy details for a nutritionist'),
              ),
              PopupMenuItem(
                value: () {
                  store.setDiet(null);
                  showToast(
                    context,
                    'Diet plan removed',
                    action: 'Undo',
                    onAction: () => store.setDiet(diet),
                  );
                },
                child: const Text('Remove'),
              ),
            ],
          ),
        ],
      ),
      if (diet.author.isNotEmpty)
        Text(
          'Written by ${diet.author}. We have not checked who they are or '
          'their qualifications.',
          style: text.bodySmall,
        ),
      if (diet.note.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(diet.note, style: text.bodyLarge),
      ],
      for (final meal in diet.meals) ...[
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(child: Text(meal.name, style: text.titleMedium)),
            Text(
              '${meal.total(foods).kcal.round()} kcal, '
              '${meal.total(foods).protein.round()} g protein',
              style: text.bodySmall,
            ),
          ],
        ),
        const Divider(height: 12),
        for (final p in meal.portions)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(child: Text(foods[p.foodId]!.name)),
                const SizedBox(width: 12),
                Text('${p.grams} g'),
              ],
            ),
          ),
      ],
      const SizedBox(height: 18),
      OutlinedButton(
        onPressed: () => _useInForecast(context, foods, target, diet),
        child: const Text('Use this plan in my growth forecast'),
      ),
    ];
  }

  void _useInForecast(
    BuildContext context,
    Foods foods,
    DailyTarget target,
    DietPlan diet,
  ) {
    final before = target.profile;
    final total = diet.total(foods);
    // Steps of 50, within what the diet form allows.
    final balance = ((total.kcal - target.maintenance) / 50).round() * 50;
    store.setProfile(
      before.withDiet(
        calorieBalance: balance.clamp(-750, 750),
        proteinG: total.protein.roundToDouble().clamp(20, 400).toDouble(),
      ),
    );
    showToast(
      context,
      'Forecast updated',
      detail: 'It now uses the protein and calories in this plan',
      action: 'Undo',
      onAction: () => store.setProfile(before),
    );
  }

  Future<void> _copyRequest(BuildContext context, DailyTarget target) async {
    final p = target.profile;
    final n = target.nutrients;
    final code = ShareCode.encode(ShareCode.request, n.toJson());
    await Clipboard.setData(
      ClipboardData(
        text:
            'Please write me a diet plan in Jijenge Gym.\n'
            '${p.sex == Sex.male ? 'Male' : 'Female'}, ${p.age} years, '
            '${p.heightCm.round()} cm, ${p.weightKg.round()} kg\n'
            'Lifting: ${p.experience.label.toLowerCase()}, '
            '${target.weeklySets} sets a week\n'
            'Daily target: ${n.kcal.round()} kcal, ${n.protein.round()} g '
            'protein, ${n.carbs.round()} g carbs, ${n.fat.round()} g fat\n'
            'Allergies and foods I avoid: \n\n'
            'Paste this whole message into Food > Write a plan:\n$code',
      ),
    );
    if (!context.mounted) return;
    showToast(
      context,
      'Details copied',
      detail: 'They include your age, sex, height and weight',
    );
  }

  Future<void> _paste(BuildContext context, Foods foods) async {
    final message = await askForMessage(
      context,
      title: 'Paste a plan',
      hint: 'The whole message from your nutritionist',
    );
    if (message == null || !context.mounted) return;
    final before = store.diet;
    DietPlan? plan;
    try {
      final data = ShareCode.decode(ShareCode.plan, message);
      if (data != null) plan = DietPlan.fromJson(data, foods);
    } catch (_) {
      // Damaged or made by hand: handled as no plan below.
    }
    if (plan == null) {
      showToast(
        context,
        'No plan found in that message',
        detail: 'Copy all of it, including the long code at the end',
      );
      return;
    }
    await store.setDiet(plan);
    if (!context.mounted) return;
    showToast(
      context,
      'Diet plan added',
      action: before == null ? null : 'Undo',
      onAction: () => store.setDiet(before),
    );
  }
}

/// Asks for a pasted message. Null when closed without one.
Future<String?> askForMessage(
  BuildContext context, {
  required String title,
  required String hint,
}) {
  var message = '';
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          TextField(
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            onChanged: (value) => message = value,
            decoration: InputDecoration(hintText: hint),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(message),
            child: const Text('Add'),
          ),
        ],
      ),
    ),
  );
}
