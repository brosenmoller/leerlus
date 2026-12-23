import 'dart:math';

import 'package:leerlus/models/session_tracker.dart';

/// Everything the end screen celebrates about a finished session.
class SessionSummary {
  final int answered;
  final int correct;
  final int bestCombo;

  /// Whether [bestCombo] beat the best ever recorded before this session.
  final bool newBestCombo;

  /// The best combo ever, this session included.
  final int bestComboEver;

  final int newLearned;
  final int promoted;
  final int restingLong;
  final int lapsed;
  final bool hadComeback;
  final List<Duration> answerTimes;
  final Duration duration;

  /// Answers ever, this session included.
  final int allTimeAnswered;

  /// Answers and correct answers over the last 30 days before this session,
  /// for comparing accuracy. Null when there is too little to compare with.
  final ({int answered, int correct})? recent;

  const SessionSummary({
    required this.answered,
    required this.correct,
    this.bestCombo = 0,
    this.newBestCombo = false,
    this.bestComboEver = 0,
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
    required bool newBestCombo,
    required int bestComboEver,
    required int allTimeAnswered,
    ({int answered, int correct})? recent,
    DateTime? now,
  }) =>
      SessionSummary(
        answered: t.answered,
        correct: t.correct,
        bestCombo: t.bestCombo,
        newBestCombo: newBestCombo,
        bestComboEver: bestComboEver,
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
  newBestCombo,
  combo,
  newLearned,
  promoted,
  restingLong,
  comeback,
  speedy,
  marathon,
}

/// One achievement chip. [value] is the count it shows, where it has one.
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

/// The chips for [s], most notable first.
List<Highlight> sessionHighlights(SessionSummary s) {
  final median = s.medianAnswer;
  return [
    if (s.perfect) const Highlight(HighlightKind.perfect),
    if (s.newBestCombo && s.bestCombo >= comboHighlightMin)
      Highlight(HighlightKind.newBestCombo, s.bestCombo)
    else if (s.bestCombo >= comboHighlightMin)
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
  bestComboEver,
}

/// One line of trivia about the session. [value] is a count, a percentage
/// or milliseconds, by kind; [other] is the comparison where there is one.
class FunFact {
  final FunFactKind kind;
  final int value;
  final int other;
  const FunFact(this.kind, this.value, [this.other = 0]);

  @override
  String toString() => 'FunFact($kind, $value, $other)';
}

/// Every fun fact that applies to [s].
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
    if (s.bestComboEver > s.bestCombo && s.bestComboEver >= comboHighlightMin)
      FunFact(FunFactKind.bestComboEver, s.bestComboEver, s.bestCombo),
  ];
  if (recent != null && recent.answered >= 20 && s.answered >= 5) {
    final mine = (s.accuracy * 100).round();
    final theirs = (recent.correct / recent.answered * 100).round();
    if (mine > theirs) facts.add(FunFact(FunFactKind.aboveAverage, mine, theirs));
  }
  return facts;
}

/// One fun fact for [s], picked at random (with [random], for tests), or
/// null when none applies.
FunFact? pickFunFact(SessionSummary s, [Random? random]) {
  final facts = funFactsFor(s);
  if (facts.isEmpty) return null;
  return facts[(random ?? Random()).nextInt(facts.length)];
}
