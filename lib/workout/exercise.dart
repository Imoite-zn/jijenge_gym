import 'dart:convert';

import 'package:flutter/services.dart';

import '../theme.dart';

/// How a muscle contributes to an exercise. Colours match `viewer.js`.
enum MuscleRole {
  primary('Main movers', Jijenge.red),
  secondary('Helpers', Jijenge.blue),
  stabilizers('Stabilisers', Jijenge.green);

  const MuscleRole(this.label, this.color);

  final String label;
  final Color color;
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

  /// Also the name of the animation clip in `anatomy.glb`.
  final String id;
  final String name;
  final String equipment;
  final List<String> cues;

  List<String> muscleIds(MuscleRole role) =>
      List<String>.from(json[role.name] as List);

  String get thumbnail => 'assets/workout/thumbs/$id.webp';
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
