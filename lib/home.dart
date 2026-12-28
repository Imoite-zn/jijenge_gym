import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'food/food.dart';
import 'food/food_page.dart';
import 'food/supplements_page.dart';
import 'progress/plan_page.dart';
import 'progress/profile_page.dart';
import 'progress/progress_page.dart';
import 'progress/training.dart';
import 'search/search_page.dart';
import 'workout/exercise.dart';
import 'workout/exercise_page.dart';
import 'workout/workout_page.dart';

/// The three main tabs.
class Home extends StatefulWidget {
  const Home({super.key, required this.store});

  final TrainingStore store;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late final Future<Catalogue> _catalogue = loadCatalogue();
  late final Future<Foods> _foods = loadFoods();
  Catalogue? _loaded;
  int _tab = 0;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _catalogue.then<void>((c) => _loaded = c, onError: (_) {});
    HardwareKeyboard.instance.addHandler(_shortcut);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_shortcut);
    super.dispose();
  }

  /// Ctrl+K or Cmd+K opens search from any tab.
  bool _shortcut(KeyEvent event) {
    final keys = HardwareKeyboard.instance;
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.keyK ||
        !(keys.isControlPressed || keys.isMetaPressed) ||
        ModalRoute.of(context)?.isCurrent != true) {
      return false;
    }
    _search();
    return true;
  }

  Future<void> _search() async {
    final catalogue = _loaded;
    if (catalogue == null || _searching) return;
    _searching = true;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => SearchPage(items: _items(context, catalogue)),
      ),
    );
    _searching = false;
  }

  List<SearchItem> _items(BuildContext searchContext, Catalogue catalogue) {
    final (:exercises, :muscles) = catalogue;
    final store = widget.store;
    void openPage(Widget page) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
    void openExercise(Exercise e, [String? focus]) => openPage(
      ExercisePage(exercise: e, muscles: muscles, store: store, focus: focus),
    );

    /// The exercise that works a muscle hardest.
    Exercise? bestFor(String id) {
      for (final role in MuscleRole.values) {
        for (final e in exercises) {
          if (e.muscleIds(role).contains(id)) return e;
        }
      }
      return null;
    }

    SearchItem tab(int index, String title, IconData icon, String keywords) =>
        SearchItem(
          group: 'Pages',
          title: title,
          icon: icon,
          keywords: keywords,
          onSelect: () => setState(() => _tab = index),
        );

    return [
      for (final e in exercises)
        SearchItem(
          group: 'Exercises',
          title: e.name,
          detail: e
              .muscleIds(MuscleRole.primary)
              .map((id) => muscles[id]!.name)
              .join(', '),
          keywords: [
            e.equipment,
            for (final id in e.muscleIds(MuscleRole.primary))
              '${muscles[id]!.name} ${muscles[id]!.group}',
          ].join(' '),
          image: e.thumbnail(searchContext),
          onSelect: () => openExercise(e),
        ),
      for (final MapEntry(key: id, value: muscle) in muscles.entries)
        if (bestFor(id) case final e?)
          SearchItem(
            group: 'Muscles',
            title: muscle.name,
            detail: 'See it work in the ${e.name.toLowerCase()}',
            keywords: '${muscle.group} ${id.replaceAll('_', ' ')}',
            icon: LucideIcons.bicepsFlexed,
            onSelect: () => openExercise(e, id),
          ),
      tab(0, 'Workouts', LucideIcons.dumbbell, 'home exercises library'),
      tab(
        1,
        'Weekly plan',
        LucideIcons.calendarDays,
        'schedule sets reps days',
      ),
      tab(2, 'Food', LucideIcons.utensils, 'diet meals calories protein eat'),
      tab(3, 'Progress', LucideIcons.trendingUp, 'growth gains forecast'),
      SearchItem(
        group: 'Pages',
        title: 'Body and diet',
        icon: LucideIcons.userRound,
        keywords: 'profile weight height age protein calories food',
        onSelect: () => openPage(ProfilePage(store: store)),
      ),
      SearchItem(
        group: 'Pages',
        title: 'Supplements',
        icon: LucideIcons.pill,
        keywords: 'creatine whey protein powder caffeine price shop cheap',
        onSelect: () => openPage(SupplementsPage(store: store)),
      ),
      SearchItem(
        group: 'Pages',
        title: 'Licences and credits',
        icon: LucideIcons.scale,
        keywords: 'license copyright about 3d anatomy model attribution',
        onSelect: () =>
            showLicensePage(context: context, applicationName: 'Jijenge Gym'),
      ),
      for (final (mode, title, icon) in const [
        (ThemeMode.light, 'Use the light theme', LucideIcons.sun),
        (ThemeMode.dark, 'Use the dark theme', LucideIcons.moon),
        (ThemeMode.system, 'Match my phone', LucideIcons.sunMoon),
      ])
        SearchItem(
          group: 'Appearance',
          title: title,
          icon: icon,
          keywords: 'mode colour color appearance theme',
          onSelect: () => store.setTheme(mode),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    void openPlan() => setState(() => _tab = 1);
    return Scaffold(
      body: FutureBuilder(
        future: _catalogue,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('The exercises did not load. Restart the app.'),
            );
          }
          final catalogue = snapshot.data;
          if (catalogue == null) return const SizedBox.expand();
          return switch (_tab) {
            0 => WorkoutPage(
              store: store,
              catalogue: catalogue,
              onPlan: openPlan,
              onSearch: _search,
            ),
            1 => PlanPage(store: store, exercises: catalogue.exercises),
            2 => FoodPage(store: store, foods: _foods),
            _ => ProgressPage(
              store: store,
              catalogue: catalogue,
              onPlan: openPlan,
            ),
          };
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(LucideIcons.dumbbell),
            label: 'Workouts',
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.calendarDays),
            label: 'Plan',
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.utensils),
            label: 'Food',
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.trendingUp),
            label: 'Progress',
          ),
        ],
      ),
    );
  }
}
