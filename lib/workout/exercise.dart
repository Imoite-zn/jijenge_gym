import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../progress/training.dart';

/// How a muscle contributes to an exercise. The colours for each theme match `viewer.js`.
enum MuscleRole {
  primary('Main movers', Color(0xFFC8362F), Color(0xFFE0473F)),
  secondary('Helpers', Color(0xFF2B5FC4), Color(0xFF4F83E8)),
  stabilizers('Stabilisers', Color(0xFF1F9D6B), Color(0xFF2FAE7C));

  const MuscleRole(this.label, this._light, this._dark);

  final String label;
  final Color _light;
  final Color _dark;

  Color color(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? _dark : _light;
}

class Muscle {
  Muscle.fromJson(Map<String, dynamic> j)
    : name = j['name'] as String,
      group = j['group'] as String,
      starts = j['starts'] as String,
      attaches = j['attaches'] as String,
      does = j['does'] as String;

  final String name;

  /// Body area used to filter the library.
  final String group;
  final String starts;
  final String attaches;
  final String does;
}

class Exercise {
  Exercise.fromJson(this.json)
    : id = json['id'] as String,
      name = json['name'] as String,
      equipment = json['equipment'] as String,
      cues = List<String>.from(json['cues'] as List);

  /// Raw catalogue entry, handed to the 3D viewer as is.
  final Map<String, dynamic> json;

  /// Also the name of the animation clip in the 3D figures.
  final String id;
  final String name;
  final String equipment;
  final List<String> cues;

  List<String> muscleIds(MuscleRole role) =>
      List<String>.from(json[role.name] as List);

  /// For yellow backgrounds, which are the same in both themes.
  String lightThumbnail(BuildContext context) =>
      'assets/workout/thumbs/${FigureSex.of(context).name}/$id.webp';

  String thumbnail(BuildContext context) => thumbnailOf(id, context);
}

/// Which figure the app shows: the one matching the user's profile.
class FigureSex extends InheritedWidget {
  const FigureSex({super.key, required this.sex, required super.child});

  final Sex sex;

  static Sex of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FigureSex>()?.sex ?? Sex.male;

  @override
  bool updateShouldNotify(FigureSex old) => old.sex != sex;
}

/// Still image of a clip, drawn for the current theme and figure.
String thumbnailOf(String id, BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final sex = FigureSex.of(context).name;
  return 'assets/workout/thumbs/$sex/${dark ? 'dark/' : ''}$id.webp';
}

/// The exercises and every muscle in the model, by id.
typedef Catalogue = ({List<Exercise> exercises, Map<String, Muscle> muscles});

Future<Catalogue> loadCatalogue() async {
  final source = await rootBundle.loadString('assets/workout/exercises.json');
  final data = jsonDecode(source) as Map<String, dynamic>;
  return (
    exercises: [
      for (final e in data['exercises'] as List)
        Exercise.fromJson(e as Map<String, dynamic>),
    ],
    muscles: (data['muscles'] as Map<String, dynamic>).map(
      (id, m) => MapEntry(id, Muscle.fromJson(m as Map<String, dynamic>)),
    ),
  );
}
