import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:leerlus/utils/session_highlights.dart';

void main() {
  List<HighlightKind> kinds(SessionSummary s) =>
      [for (final h in sessionHighlights(s)) h.kind];

  test('a perfect session with a new best combo', () {
    final s = SessionSummary(answered: 12, correct: 12, bestCombo: 12,
        newBestCombo: true, bestComboEver: 12);
    expect(sessionHighlights(s), [
      const Highlight(HighlightKind.perfect),
      const Highlight(HighlightKind.newBestCombo, 12),
    ]);
  });

  test('a short combo earns no chip, a known best only the combo chip', () {
    expect(kinds(const SessionSummary(answered: 6, correct: 4, bestCombo: 3)),
        isEmpty);
    expect(
        sessionHighlights(const SessionSummary(
            answered: 10, correct: 8, bestCombo: 7, bestComboEver: 20)),
        [const Highlight(HighlightKind.combo, 7)]);
  });

  test('too few answers is not a perfect session', () {
    expect(kinds(const SessionSummary(answered: 2, correct: 2)), isEmpty);
  });

  test('SRS card counts become chips', () {
    final s = const SessionSummary(
        answered: 20, correct: 15, newLearned: 3, promoted: 2, restingLong: 4);
    expect(sessionHighlights(s), [
      const Highlight(HighlightKind.newLearned, 3),
      const Highlight(HighlightKind.promoted, 2),
      const Highlight(HighlightKind.restingLong, 4),
    ]);
  });

  test('comeback only when the session was not perfect', () {
    expect(kinds(const SessionSummary(
            answered: 10, correct: 7, hadComeback: true)),
        [HighlightKind.comeback]);
  });

  test('speedy on a quick median, marathon on 50 answers', () {
    final quick = SessionSummary(
      answered: 50,
      correct: 30,
      answerTimes: [for (var i = 0; i < 50; i++) Duration(seconds: 2 + i % 3)],
    );
    expect(kinds(quick), [HighlightKind.speedy, HighlightKind.marathon]);
    final slow = SessionSummary(
      answered: 5,
      correct: 3,
      answerTimes: [for (var i = 0; i < 5; i++) const Duration(seconds: 9)],
    );
    expect(kinds(slow), isEmpty);
  });

  group('fun facts', () {
    test('every applicable fact', () {
      final s = SessionSummary(
        answered: 10,
        correct: 9,
        bestCombo: 6,
        bestComboEver: 30,
        answerTimes: const [
          Duration(milliseconds: 1500),
          Duration(milliseconds: 1200),
          Duration(seconds: 3),
        ],
        duration: const Duration(minutes: 7),
        allTimeAnswered: 1240,
        recent: (answered: 100, correct: 80),
      );
      final facts = {for (final f in funFactsFor(s)) f.kind: f};
      expect(facts.keys, unorderedEquals(FunFactKind.values));
      expect(facts[FunFactKind.fastestAnswer]!.value, 1200);
      expect(facts[FunFactKind.aboveAverage]!.value, 90);
      expect(facts[FunFactKind.aboveAverage]!.other, 80);
      expect(facts[FunFactKind.bestComboEver]!.value, 30);
      expect(facts[FunFactKind.bestComboEver]!.other, 6);
    });

    test('below average or too little history is not mentioned', () {
      const below = SessionSummary(
          answered: 10, correct: 5, recent: (answered: 100, correct: 80));
      const little = SessionSummary(
          answered: 10, correct: 10, recent: (answered: 5, correct: 1));
      for (final s in [below, little]) {
        expect(funFactsFor(s).map((f) => f.kind),
            isNot(contains(FunFactKind.aboveAverage)));
      }
    });

    test('nothing to say about a tiny session', () {
      expect(pickFunFact(const SessionSummary(answered: 1, correct: 1)), isNull);
    });

    test('the pick is one of the applicable facts', () {
      const s = SessionSummary(
          answered: 5,
          correct: 5,
          answerTimes: [Duration(seconds: 1), Duration(seconds: 2), Duration(seconds: 3)],
          duration: Duration(minutes: 3));
      final all = funFactsFor(s).map((f) => f.kind).toSet();
      expect(all, hasLength(2));
      expect(all, contains(pickFunFact(s, Random(1))!.kind));
    });
  });
}
