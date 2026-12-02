import 'dart:math';

/// Typo-tolerant answer matching for typed, set and sorting questions.
///
/// Answers are compared on their normalized form ([normalizeAnswer]), so case,
/// spaces and punctuation never count as typos. The distance is the optimal
/// string alignment distance (restricted Damerau-Levenshtein): one extra,
/// missing or wrong character costs 1, and so does swapping two neighbours.
/// An extra character therefore counts once, however many characters follow
/// it and end up shifted by one.

final _nonAlphanumeric = RegExp(r'[^a-z0-9]');

/// Lowercases [text] and strips everything except a-z and 0-9.
String normalizeAnswer(String text) =>
    text.toLowerCase().replaceAll(_nonAlphanumeric, '');

/// A run of characters in a [TypoMatch], marked when it differs.
class DiffSpan {
  final String text;
  final bool changed;

  const DiffSpan(this.text, {required this.changed});

  @override
  String toString() => changed ? '[$text]' : text;
}

/// An answer that is only correct thanks to the typo tolerance: what was
/// typed, the accepted form it is closest to, and both split into spans that
/// mark the characters that differ (on the original text, so spaces and
/// punctuation show but are never marked).
class TypoMatch {
  final String input;
  final String answer;
  final int distance;
  final List<DiffSpan> inputSpans;
  final List<DiffSpan> answerSpans;

  const TypoMatch({
    required this.input,
    required this.answer,
    required this.distance,
    required this.inputSpans,
    required this.answerSpans,
  });
}

/// The normalized characters of [text], each with the index of the original
/// character it came from.
class _Normalized {
  final List<String> chars = [];
  final List<int> source = [];

  _Normalized(String text) {
    for (var i = 0; i < text.length; i++) {
      for (final c in text[i].toLowerCase().split('')) {
        if (!_nonAlphanumeric.hasMatch(c)) {
          chars.add(c);
          source.add(i);
        }
      }
    }
  }

  int get length => chars.length;
}

/// The optimal string alignment matrix between [a] and [b].
List<List<int>> _osaMatrix(List<String> a, List<String> b) {
  final d = List.generate(a.length + 1, (_) => List.filled(b.length + 1, 0));
  for (var i = 0; i <= a.length; i++) {
    d[i][0] = i;
  }
  for (var j = 0; j <= b.length; j++) {
    d[0][j] = j;
  }
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      var v = min(min(d[i - 1][j] + 1, d[i][j - 1] + 1), d[i - 1][j - 1] + cost);
      if (i > 1 &&
          j > 1 &&
          a[i - 1] == b[j - 2] &&
          a[i - 2] == b[j - 1]) {
        v = min(v, d[i - 2][j - 2] + 1);
      }
      d[i][j] = v;
    }
  }
  return d;
}

/// How many typos separate [input] from [answer], after normalizing both.
int answerDistance(String input, String answer) {
  final a = normalizeAnswer(input).split('');
  final b = normalizeAnswer(answer).split('');
  return _osaMatrix(a, b)[a.length][b.length];
}

/// Whether a distance of [distance] between normalized strings of length
/// [inputLength] and [answerLength] is a typo the [tolerance] forgives: never
/// an exact match, never an empty input, and at least one character must
/// still be right (replacing every character costs the longer length).
bool isForgivableTypo(
    int distance, int inputLength, int answerLength, int tolerance) {
  return inputLength > 0 &&
      distance > 0 &&
      distance <= tolerance &&
      distance < max(inputLength, answerLength);
}

/// The accepted form in [forms] that [input] is a forgivable typo of (the
/// nearest one, first on a tie), or null when [input] matches a form exactly
/// or none is close enough.
TypoMatch? closestTypo(String input, Iterable<String> forms, int tolerance) {
  final a = _Normalized(input);
  if (a.length == 0) return null;
  String? bestForm;
  _Normalized? bestNorm;
  List<List<int>>? bestMatrix;
  var bestDistance = 0;
  for (final form in forms) {
    final b = _Normalized(form);
    if ((a.length - b.length).abs() > tolerance) {
      continue;
    }
    final matrix = _osaMatrix(a.chars, b.chars);
    final d = matrix[a.length][b.length];
    if (d == 0) return null;
    if (!isForgivableTypo(d, a.length, b.length, tolerance)) continue;
    if (bestForm == null || d < bestDistance) {
      bestForm = form;
      bestNorm = b;
      bestMatrix = matrix;
      bestDistance = d;
    }
  }
  if (bestForm == null) return null;
  return _buildMatch(input, a, bestForm, bestNorm!, bestMatrix!);
}

/// Backtracks the alignment to mark which original characters differ.
TypoMatch _buildMatch(String input, _Normalized a, String answer,
    _Normalized b, List<List<int>> d) {
  final inputMarked = List.filled(input.length, false);
  final answerMarked = List.filled(answer.length, false);
  void markA(int i) => inputMarked[a.source[i]] = true;
  void markB(int j) => answerMarked[b.source[j]] = true;

  var i = a.length;
  var j = b.length;
  while (i > 0 || j > 0) {
    if (i > 0 &&
        j > 0 &&
        a.chars[i - 1] == b.chars[j - 1] &&
        d[i][j] == d[i - 1][j - 1]) {
      i--;
      j--;
    } else if (i > 1 &&
        j > 1 &&
        a.chars[i - 1] == b.chars[j - 2] &&
        a.chars[i - 2] == b.chars[j - 1] &&
        d[i][j] == d[i - 2][j - 2] + 1) {
      // Two neighbours swapped.
      markA(i - 1);
      markA(i - 2);
      markB(j - 1);
      markB(j - 2);
      i -= 2;
      j -= 2;
    } else if (i > 0 && j > 0 && d[i][j] == d[i - 1][j - 1] + 1) {
      // Wrong character.
      markA(i - 1);
      markB(j - 1);
      i--;
      j--;
    } else if (i > 0 && d[i][j] == d[i - 1][j] + 1) {
      // Extra character in the input.
      markA(i - 1);
      i--;
    } else {
      // Character missing from the input.
      markB(j - 1);
      j--;
    }
  }

  return TypoMatch(
    input: input,
    answer: answer,
    distance: d[a.length][b.length],
    inputSpans: _spans(input, inputMarked),
    answerSpans: _spans(answer, answerMarked),
  );
}

List<DiffSpan> _spans(String text, List<bool> marked) {
  final spans = <DiffSpan>[];
  var start = 0;
  for (var k = 1; k <= text.length; k++) {
    if (k == text.length || marked[k] != marked[start]) {
      spans.add(DiffSpan(text.substring(start, k), changed: marked[start]));
      start = k;
    }
  }
  return spans;
}
