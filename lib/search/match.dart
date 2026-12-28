import 'dart:math';

final _wordBreak = RegExp(r'[\s\-]+');

/// How well [query] matches [text]: 0 for no match, 1 for an exact one.
/// Every query word must match. Starts of words beat matches inside a word,
/// which beat initials ("bp" for "Bench press").
double matchScore(String text, String query) {
  final words = text.toLowerCase().split(_wordBreak);
  final asked = query.toLowerCase().trim().split(_wordBreak);
  if (asked.join().isEmpty) return 1;
  if (asked.length == 1 && asked.first.length > 1) {
    final initials = words.map((w) => w.isEmpty ? '' : w[0]).join();
    if (initials == asked.first) return 0.5;
  }
  var total = 0.0;
  for (final part in asked) {
    var best = 0.0;
    for (final (i, word) in words.indexed) {
      final score = _word(word, part) * (1 - 0.02 * min(i, 5));
      if (score > best) best = score;
    }
    if (best == 0) return 0;
    total += best;
  }
  return total / asked.length;
}

double _word(String word, String part) {
  if (word == part) return 1;
  if (word.startsWith(part)) return 0.9;
  if (part.length >= 3 && word.contains(part)) return 0.6;
  // One slip in a longer word: a wrong, missing, extra or swapped letter.
  if (part.length >= 4) {
    for (final length in [part.length - 1, part.length, part.length + 1]) {
      if (length <= word.length && _oneSlip(word.substring(0, length), part)) {
        return 0.4;
      }
    }
  }
  return 0;
}

bool _oneSlip(String a, String b) {
  if (a.length > b.length) return _oneSlip(b, a);
  var i = 0;
  while (i < a.length && a[i] == b[i]) {
    i++;
  }
  if (a.length < b.length) return a.substring(i) == b.substring(i + 1);
  if (i == a.length || a.substring(i + 1) == b.substring(i + 1)) return true;
  return i + 1 < a.length &&
      a[i] == b[i + 1] &&
      a[i + 1] == b[i] &&
      a.substring(i + 2) == b.substring(i + 2);
}
