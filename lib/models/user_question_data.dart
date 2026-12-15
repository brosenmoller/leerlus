import 'dart:math' as math;

import 'package:hive/hive.dart';
import 'package:leerlus/models/srs_settings.dart';
part 'user_question_data.g.dart';
enum SrsQuality { again, hard, good, easy }

@HiveType(typeId: 0)
class UserQuestionData extends HiveObject {
  @HiveField(0)
  final String questionId;

  @HiveField(1)
  int streak;

  @HiveField(2)
  double easeFactor;

  @HiveField(3)
  double intervalSeconds;

  @HiveField(4)
  DateTime lastReviewed;

  @HiveField(5)
  DateTime nextReview;

  @HiveField(6)
  bool spacedRepetitionEnabled;

  /// When [spacedRepetitionEnabled] was last toggled. Drives enrollment
  /// last-write-wins during sync independently of [lastReviewed] (which only
  /// advances on a review). Null for entries written before this field existed.
  @HiveField(7)
  DateTime? enrollmentChangedAt;

  /// Enrolled but held back by the new-question limit: a never-studied card
  /// waiting in the queue. Queued cards are never due until released (see
  /// [SrsService.releaseNewCards]).
  @HiveField(8, defaultValue: false)
  bool queued;

  // FSRS memory state (see [FsrsScheduler]). All four are null until the card
  // is first reviewed under FSRS, and an SM-2 review clears them again, so a
  // set value always matches [lastReviewed]. They must stay primitive: an
  // older build skips unknown fields but would throw on an unknown type id.

  /// Days until recall probability drops to 90%.
  @HiveField(9)
  double? stability;

  /// 1 (easy) to 10 (hard).
  @HiveField(10)
  double? difficulty;

  /// `fsrs.State.value`: 1 learning, 2 review, 3 relearning.
  @HiveField(11)
  int? fsrsState;

  /// The (re)learning step, null in review.
  @HiveField(12)
  int? fsrsStep;

  /// Map questions only: 0 while the card is learned on the map with borders,
  /// 1 once it graduated and is learned without them (see
  /// [SrsService.applyAnswer]).
  @HiveField(13, defaultValue: 0)
  int mapStage;

  /// Map questions only: Again answers in a row in [mapStage] 1. Two of them
  /// send the card back to the map with borders.
  @HiveField(14, defaultValue: 0)
  int mapStageMisses;

  /// Again answers given while the card was in review (lapses). A card with
  /// at least [SettingsService.leechThreshold] of them is a leech. Set by
  /// [SrsService.updateAfterAnswer] only, so button previews never touch it.
  @HiveField(15, defaultValue: 0)
  int lapses;

  /// Parked by the user: never due, never released from the new-card queue,
  /// schedule frozen. The quiz stays enrolled.
  @HiveField(16, defaultValue: false)
  bool suspended;

  /// When [suspended] was last changed. Drives its sync last-write-wins, as
  /// [enrollmentChangedAt] does for enrollment.
  @HiveField(17)
  DateTime? suspendedChangedAt;

  UserQuestionData({
    required this.questionId,
    this.streak = 0,
    this.easeFactor = 2.0,
    this.intervalSeconds = 0,
    this.spacedRepetitionEnabled = false,
    this.enrollmentChangedAt,
    this.queued = false,
    this.stability,
    this.difficulty,
    this.fsrsState,
    this.fsrsStep,
    this.mapStage = 0,
    this.mapStageMisses = 0,
    this.lapses = 0,
    this.suspended = false,
    this.suspendedChangedAt,
    DateTime? lastReviewed,
    DateTime? nextReview,
  })  : lastReviewed = lastReviewed ?? DateTime.now(),
        nextReview = nextReview ?? DateTime.now();

  UserQuestionData copy() {
    return UserQuestionData(
      questionId: questionId,
      streak: streak,
      easeFactor: easeFactor,
      intervalSeconds: intervalSeconds,
      spacedRepetitionEnabled: spacedRepetitionEnabled,
      enrollmentChangedAt: enrollmentChangedAt,
      queued: queued,
      stability: stability,
      difficulty: difficulty,
      fsrsState: fsrsState,
      fsrsStep: fsrsStep,
      mapStage: mapStage,
      mapStageMisses: mapStageMisses,
      lapses: lapses,
      suspended: suspended,
      suspendedChangedAt: suspendedChangedAt,
      lastReviewed: lastReviewed,
      nextReview: nextReview,
    );
  }

  /// Whether the FSRS memory state is set (see [stability]).
  bool get hasFsrsState =>
      stability != null && difficulty != null && fsrsState != null;

  void clearFsrsState() {
    stability = null;
    difficulty = null;
    fsrsState = null;
    fsrsStep = null;
  }

  /// Starts the card's schedule over as if it were new, due now, while it
  /// still counts as studied ([hasProgress]): the one-minute learning step
  /// keeps it out of the new-card queue and makes a sync merge treat it as the
  /// reviewed side, and [FsrsScheduler.toCard] reads it as a new card.
  void restartSchedule(double initialEase, {DateTime? now}) {
    clearFsrsState();
    streak = 0;
    intervalSeconds = _learnAgainStep;
    easeFactor = initialEase;
    nextReview = now ?? DateTime.now();
  }

  Duration get intervalDuration => Duration(seconds: intervalSeconds.round());

  static const double _day = 24.0 * 3600;

  /// "Again" while learning: see the card again almost right away.
  static const double _learnAgainStep = 60;

  /// "Again" on a reviewed card: relearn it in this session.
  static const double _relearnStep = 10 * 60;

  double _easeAfter(double adjustment) =>
      (easeFactor + adjustment).clamp(1.1, 3.0).toDouble();

  /// Schedules the card after an answer with SM-2.
  ///
  /// Learning (streak 0): Again and Hard are short steps that keep the card in
  /// learning; Good and Easy graduate it. [intervalSeconds] is what it
  /// graduates from, which after a lapse is the reduced old interval.
  ///
  /// Review: Hard shrinks the interval, Good grows it by the ease factor, Easy
  /// grows it further by [SrsSettings.easyBonus]. Again lapses the card back
  /// into relearning.
  void updateAfterAnswer(SrsQuality quality, [SrsSettings settings = const SrsSettings()]) {
    final now = DateTime.now();
    final elapsed = now.difference(lastReviewed).inSeconds.toDouble();
    final random = math.Random(fuzzSeed);
    lastReviewed = now;
    // The FSRS state described the card as of the previous review.
    clearFsrsState();
    final maxSecs = settings.maxIntervalDays * _day;

    if (quality == SrsQuality.again) {
      if (streak > 0) {
        streak = 0;
        easeFactor = _easeAfter(settings.easeAgain);
        intervalSeconds = math.min(intervalSeconds * settings.lapseMultiplier, maxSecs);
        nextReview = now.add(_seconds(_relearnStep));
      } else {
        intervalSeconds = math.max(intervalSeconds, _learnAgainStep);
        nextReview = now.add(_seconds(_learnAgainStep));
      }
      return;
    }

    if (streak == 0 && quality == SrsQuality.hard) {
      final step = settings.hardStartMinutes * 60.0;
      intervalSeconds = math.max(intervalSeconds, step);
      nextReview = now.add(_seconds(step));
      return;
    }

    final intervals = _passIntervals(settings, elapsed, random);
    if (streak > 0) {
      easeFactor = _easeAfter(switch (quality) {
        SrsQuality.hard => settings.easeHard,
        SrsQuality.good => settings.easeGood,
        _ => settings.easeEasy,
      });
    }
    streak++;
    intervalSeconds = intervals[quality]!;
    nextReview = now.add(intervalDuration);
  }

  /// The Hard, Good and Easy intervals for a passing answer, computed
  /// together so they are always strictly increasing.
  Map<SrsQuality, double> _passIntervals(
      SrsSettings settings, double elapsed, math.Random random) {
    final hardStart = settings.hardStartMinutes * 60.0;
    final goodStart = settings.goodStartDays * _day;
    final easyStart = settings.easyStartDays * _day;
    final maxSecs = settings.maxIntervalDays * _day;

    double hard, good, easy;
    if (streak == 0) {
      // Graduating: [intervalSeconds] is 0 for a new card, or the reduced
      // interval a lapse left behind.
      hard = hardStart;
      good = intervalSeconds;
      easy = intervalSeconds * settings.easyBonus;
    } else {
      final base = intervalSeconds;
      // Remembering a card well past its due date is evidence the interval
      // was too short, so Good and Easy credit (part of) the delay.
      final late = math.max(0.0, elapsed - base);
      hard = base * settings.hardMultiplier;
      good = (base + late / 2) * _easeAfter(settings.easeGood);
      easy = (base + late) * _easeAfter(settings.easeEasy) * settings.easyBonus;
    }

    double finish(double secs, double floor) =>
        math.max(_roundDays(_fuzz(secs, random)), floor);
    hard = finish(hard, hardStart);
    good = finish(good, goodStart);
    easy = finish(easy, easyStart);

    good = math.max(good, hard >= _day ? hard + _day : _day);
    easy = math.max(easy, good + _day);

    return {
      SrsQuality.hard: math.min(hard, maxSecs),
      SrsQuality.good: math.min(good, maxSecs),
      SrsQuality.easy: math.min(easy, maxSecs),
    };
  }

  /// Fuzz seed for the next answer, used by SM-2 and FSRS alike. Seeded from
  /// the card and its previous review, so the button preview (run on a
  /// [copy]) and the real answer pick the same values. Not seeded by the
  /// grade: the ordering rule compares all three intervals, so each must come
  /// out the same whichever button is pressed.
  int get fuzzSeed {
    var hash = 0x811c9dc5;
    for (final unit
        in '$questionId|${lastReviewed.microsecondsSinceEpoch}'.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return hash;
  }

  /// Spreads intervals of 3 days or more by +-5% (at least +-1 day), so cards
  /// studied together do not keep coming due on the same day.
  static double _fuzz(double secs, math.Random random) {
    if (secs < 3 * _day) return secs;
    final range = math.max(_day, secs * 0.05);
    return secs + (random.nextDouble() * 2 - 1) * range;
  }

  static double _roundDays(double secs) =>
      secs < _day ? secs : (secs / _day).round() * _day;

  static Duration _seconds(double secs) => Duration(seconds: secs.round());

  /// True once the card has been answered at least once.
  bool get hasProgress => streak > 0 || intervalSeconds > 0 || hasFsrsState;

  bool get isDue =>
      spacedRepetitionEnabled &&
      !queued &&
      !suspended &&
      nextReview.isBefore(DateTime.now());

  @override
  String toString() {
    return 'UserQuestionData(questionId: $questionId, spacedRepetitionEnabled: $spacedRepetitionEnabled, '
        'enrollmentChangedAt: $enrollmentChangedAt, queued: $queued, '
        'streak: $streak, intervalSeconds: $intervalSeconds, '
        'stability: $stability, difficulty: $difficulty, nextReview: $nextReview)';
  }
}