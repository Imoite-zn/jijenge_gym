import 'dart:convert';

import 'food.dart';

class Portion {
  const Portion(this.foodId, this.grams);

  final String foodId;
  final int grams;

  Nutrients of(Foods foods) => foods[foodId]!.per100g * (grams / 100);
}

class Meal {
  const Meal(this.name, this.portions);

  final String name;
  final List<Portion> portions;

  Nutrients total(Foods foods) =>
      portions.fold(const Nutrients(), (sum, p) => sum + p.of(foods));
}

/// One day of meals, written by a nutritionist or by the user.
class DietPlan {
  const DietPlan({
    required this.author,
    required this.note,
    required this.meals,
  });

  /// Name the writer gave, or empty for the user's own plan. Not verified.
  final String author;
  final String note;
  final List<Meal> meals;

  Nutrients total(Foods foods) =>
      meals.fold(const Nutrients(), (sum, m) => sum + m.total(foods));

  Map<String, dynamic> toJson() => {
    'author': author,
    'note': note,
    'meals': [
      for (final m in meals)
        {
          'name': m.name,
          'portions': [
            for (final p in m.portions) [p.foodId, p.grams],
          ],
        },
    ],
  };

  /// Throws if anything is missing or out of range: plans arrive from others.
  factory DietPlan.fromJson(Map<String, dynamic> j, Foods foods) {
    String text(Object? value, int longest) {
      final s = (value as String).trim();
      if (s.length > longest) throw const FormatException('too long');
      return s;
    }

    final meals = j['meals'] as List;
    if (meals.isEmpty || meals.length > 12) {
      throw const FormatException('meals');
    }
    return DietPlan(
      author: text(j['author'], 60),
      note: text(j['note'], 1000),
      meals: [
        for (final m in meals.cast<Map<String, dynamic>>())
          Meal(text(m['name'], 40), [
            for (final p in (m['portions'] as List).take(30).cast<List>())
              if (foods.containsKey(p[0]) && (p[1] as int) >= 1 && p[1] <= 2000)
                Portion(p[0] as String, p[1] as int)
              else
                throw const FormatException('portion'),
          ]),
      ],
    );
  }
}

/// Packs data into text that survives being sent in a chat message.
abstract final class ShareCode {
  static const plan = 'JJPLAN', request = 'JJASK';

  static String encode(String kind, Map<String, dynamic> data) =>
      '$kind.${base64Url.encode(utf8.encode(jsonEncode(data))).replaceAll('=', '')}.';

  /// Finds a code of this [kind] anywhere in [message]; null if there is none
  /// or it is damaged.
  static Map<String, dynamic>? decode(String kind, String message) {
    final code = RegExp(
      '$kind\\.([A-Za-z0-9_-]+)\\.',
    ).firstMatch(message.replaceAll(RegExp(r'\s'), ''))?.group(1);
    if (code == null) return null;
    try {
      final data = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(code))),
      );
      return data is Map<String, dynamic> ? data : null;
    } on FormatException {
      return null;
    }
  }
}
