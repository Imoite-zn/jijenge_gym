import 'dart:convert';

import 'package:flutter/services.dart';

/// How a muscle contributes to an exercise. Colours match `viewer.js`.
enum MuscleRole {
  primary('Main movers', Color(0xFFA64F49)),
  secondary('Helpers', Color(0xFF5A64A8)),
  stabilizers('Stabilisers', Color(0xFF5F9468));

  const MuscleRole(this.label, this.color);

  final String label;
  final Color color;
}

class Exercise {
  Exercise.fromJson(this.json, Map<String, dynamic> muscleNames)
    : id = json['id'] as String,
      name = json['name'] as String,
      equipment = json['equipment'] as String,
      cues = List<String>.from(json['cues'] as List),
      muscles = {
        for (final role in MuscleRole.values)
          role: [
            for (final id in json[role.name] as List)
              muscleNames[id]! as String,
          ],
      };

  /// Raw catalogue entry, handed to the 3D viewer as is.
  final Map<String, dynamic> json;

  /// Also the name of the animation clip in `anatomy.glb`.
  final String id;
  final String name;
  final String equipment;
  final List<String> cues;
  final Map<MuscleRole, List<String>> muscles;

  List<String> muscleIds(MuscleRole role) =>
      List<String>.from(json[role.name] as List);

  String get thumbnail => 'assets/workout/thumbs/$id.webp';
}

/// The exercise catalogue and the display name of every muscle in the model.
typedef Catalogue = ({List<Exercise> exercises, Map<String, String> muscles});

Future<Catalogue> loadCatalogue() async {
  final source = await rootBundle.loadString('assets/workout/exercises.json');
  final data = jsonDecode(source) as Map<String, dynamic>;
  final names = data['muscles'] as Map<String, dynamic>;
  return (
    exercises: [
      for (final e in data['exercises'] as List)
        Exercise.fromJson(e as Map<String, dynamic>, names),
    ],
    muscles: names.cast<String, String>(),
  );
}
