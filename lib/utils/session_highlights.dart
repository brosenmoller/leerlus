import 'dart:math';

import 'package:leerlus/models/session_tracker.dart';

/// Input for the end screen's highlights.
class SessionSummary {
  final int answered;
  final int correct;
  final int bestCombo;
  final int newLearned;
  final int promoted;
  final int restingLong;
  final int lapsed;
  final bool hadComeback;
  final List<Duration> answerTimes;
  final Duration duration;

  /// Including this session.
  final int allTimeAnswered;

  /// The 30 days before this session. Null when there is too little to compare.
  final ({int answered, int correct})? recent;

  const SessionSummary({
    required this.answered,
    required this.correct,
    this.bestCombo = 0,
    this.newLearned = 0,
    this.promoted = 0,
    this.restingLong = 0,
    this.lapsed = 0,
    this.hadComeback = false,
    this.answerTimes = const [],
    this.duration = Duration.zero,
    this.allTimeAnswered = 0,
    this.recent,
  });

  factory SessionSummary.fromTracker(
    SessionTracker t, {
    required int allTimeAnswered,
    ({int answered, int correct})? recent,
    DateTime? now,
  }) =>
      SessionSummary(
        answered: t.answered,
        correct: t.correct,
        bestCombo: t.bestCombo,
        newLearned: t.newLearned,
        promoted: t.promoted,
        restingLong: t.restingLong,
        lapsed: t.lapsed,
        hadComeback: t.hadComeback,
        answerTimes: List.unmodifiable(t.answerTimes),
        duration: (now ?? DateTime.now()).difference(t.startedAt),
        allTimeAnswered: allTimeAnswered,
        recent: recent,
      );

  bool get perfect => answered >= 3 && correct == answered;

  double get accuracy => answered == 0 ? 0 : correct / answered;

  Duration? get fastestAnswer =>
      answerTimes.isEmpty ? null : answerTimes.reduce((a, b) => a < b ? a : b);

  Duration? get medianAnswer {
    if (answerTimes.isEmpty) return null;
    final sorted = [...answerTimes]..sort();
    return sorted[sorted.length ~/ 2];
  }
}

enum HighlightKind {
  perfect,
  combo,
  newLearned,
  promoted,
  restingLong,
  comeback,
  speedy,
  marathon,
}

/// An achievement chip. [value] is the count it shows, if any.
class Highlight {
  final HighlightKind kind;
  final int value;
  const Highlight(this.kind, [this.value = 0]);

  @override
  bool operator ==(Object other) =>
      other is Highlight && other.kind == kind && other.value == value;

  @override
  int get hashCode => Object.hash(kind, value);

  @override
  String toString() => 'Highlight($kind, $value)';
}

/// Median answer time under which a session counts as speedy.
const speedyMedian = Duration(seconds: 5);
const marathonAnswers = 50;
const comboHighlightMin = 5;

/// Most notable first.
List<Highlight> sessionHighlights(SessionSummary s) {
  final median = s.medianAnswer;
  return [
    if (s.perfect) const Highlight(HighlightKind.perfect),
    if (s.bestCombo >= comboHighlightMin)
      Highlight(HighlightKind.combo, s.bestCombo),
    if (s.newLearned > 0) Highlight(HighlightKind.newLearned, s.newLearned),
    if (s.promoted > 0) Highlight(HighlightKind.promoted, s.promoted),
    if (s.restingLong > 0) Highlight(HighlightKind.restingLong, s.restingLong),
    if (s.hadComeback && !s.perfect) const Highlight(HighlightKind.comeback),
    if (s.answered >= 5 && median != null && median < speedyMedian)
      const Highlight(HighlightKind.speedy),
    if (s.answered >= marathonAnswers)
      Highlight(HighlightKind.marathon, s.answered),
  ];
}

enum FunFactKind {
  fastestAnswer,
  allTimeAnswers,
  aboveAverage,
  studyTime,
}

/// [value] is a count, a percentage or milliseconds, by kind; [other] is what
/// it is compared with.
class FunFact {
  final FunFactKind kind;
  final int value;
  final int other;
  const FunFact(this.kind, this.value, [this.other = 0]);

  @override
  String toString() => 'FunFact($kind, $value, $other)';
}

List<FunFact> funFactsFor(SessionSummary s) {
  final fastest = s.fastestAnswer;
  final recent = s.recent;
  final facts = <FunFact>[
    if (s.answered >= 3 && fastest != null)
      FunFact(FunFactKind.fastestAnswer, fastest.inMilliseconds),
    if (s.allTimeAnswered >= 100)
      FunFact(FunFactKind.allTimeAnswers, s.allTimeAnswered),
    if (s.duration.inMinutes >= 1)
      FunFact(FunFactKind.studyTime, s.duration.inMinutes),
  ];
  if (recent != null && recent.answered >= 20 && s.answered >= 5) {
    final mine = (s.accuracy * 100).round();
    final theirs = (recent.correct / recent.answered * 100).round();
    if (mine > theirs) facts.add(FunFact(FunFactKind.aboveAverage, mine, theirs));
  }
  return facts;
}

/// Null when no fact applies. [random] is for tests.
FunFact? pickFunFact(SessionSummary s, [Random? random]) {
  final facts = funFactsFor(s);
  if (facts.isEmpty) return null;
  return facts[(random ?? Random()).nextInt(facts.length)];
}
