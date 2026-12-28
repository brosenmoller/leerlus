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

  /// When [spacedRepetitionEnabled] was last toggled, for last-write-wins in
  /// sync. Null for entries that predate the field.
  @HiveField(7)
  DateTime? enrollmentChangedAt;

  /// Never-studied card held back by the new-question limit. Not due until
  /// released (see [SrsService.releaseNewCards]).
  @HiveField(8, defaultValue: false)
  bool queued;

  // FSRS memory state, null until the first FSRS review and cleared by an SM-2
  // review. The fields must stay primitive: an older build skips unknown fields
  // but throws on an unknown type id.

  /// Days until recall probability drops to 90%.
  @HiveField(9)
  double? stability;

  /// 1 (easy) to 10 (hard).
  @HiveField(10)
  double? difficulty;

  /// `fsrs.State.value`: 1 learning, 2 review, 3 relearning.
  @HiveField(11)
  int? fsrsState;

  /// The (re)learning step; null in review.
  @HiveField(12)
  int? fsrsStep;

  /// Map questions only: 0 = with borders, 1 = without (see
  /// [SrsService.applyMapStage]).
  @HiveField(13, defaultValue: 0)
  int mapStage;

  /// Map questions only: consecutive Again answers in [mapStage] 1.
  @HiveField(14, defaultValue: 0)
  int mapStageMisses;

  /// Again answers while in review. Set only by [SrsService.updateAfterAnswer],
  /// so previews never count.
  @HiveField(15, defaultValue: 0)
  int lapses;

  /// Never due and never released from the queue; the schedule is kept.
  @HiveField(16, defaultValue: false)
  bool suspended;

  /// When [suspended] was last changed, for last-write-wins in sync.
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

  bool get hasFsrsState =>
      stability != null && difficulty != null && fsrsState != null;

  void clearFsrsState() {
    stability = null;
    difficulty = null;
    fsrsState = null;
    fsrsStep = null;
  }

  /// Restarts the schedule as if the card were new. The one-minute learning
  /// step keeps [hasProgress] true, so the card stays out of the queue and wins
  /// a sync merge as the reviewed side.
  void restartSchedule(double initialEase, {DateTime? now}) {
    clearFsrsState();
    streak = 0;
    intervalSeconds = _learnAgainStep;
    easeFactor = initialEase;
    nextReview = now ?? DateTime.now();
  }

  Duration get intervalDuration => Duration(seconds: intervalSeconds.round());

  static const double _day = 24.0 * 3600;

  /// Again while learning, in seconds.
  static const double _learnAgainStep = 60;

  /// Again in review, in seconds.
  static const double _relearnStep = 10 * 60;

  double _easeAfter(double adjustment) =>
      (easeFactor + adjustment).clamp(1.1, 3.0).toDouble();

  /// Schedules the card with SM-2.
  ///
  /// Learning (streak 0): Again and Hard stay in learning, Good and Easy
  /// graduate from [intervalSeconds] (the reduced interval after a lapse).
  /// Review: Hard shrinks the interval, Good and Easy grow it, Again lapses the
  /// card into relearning.
  void updateAfterAnswer(SrsQuality quality, [SrsSettings settings = const SrsSettings()]) {
    final now = DateTime.now();
    final elapsed = now.difference(lastReviewed).inSeconds.toDouble();
    final random = math.Random(fuzzSeed);
    lastReviewed = now;
    // The FSRS state describes the previous review.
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

  /// Computed together, so the intervals are strictly increasing.
  Map<SrsQuality, double> _passIntervals(
      SrsSettings settings, double elapsed, math.Random random) {
    final hardStart = settings.hardStartMinutes * 60.0;
    final goodStart = settings.goodStartDays * _day;
    final easyStart = settings.easyStartDays * _day;
    final maxSecs = settings.maxIntervalDays * _day;

    double hard, good, easy;
    if (streak == 0) {
      // Graduating: [intervalSeconds] is 0 for a new card, or the reduced
      // interval after a lapse.
      hard = hardStart;
      good = intervalSeconds;
      easy = intervalSeconds * settings.easyBonus;
    } else {
      final base = intervalSeconds;
      // Recall well past the due date shows the interval was too short, so Good
      // and Easy credit part of the delay.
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

  /// Seeded from the card and its previous review, so the preview matches the
  /// real answer. The grade is left out: all three intervals are compared, so
  /// each must be the same whichever button is pressed.
  int get fuzzSeed {
    var hash = 0x811c9dc5;
    for (final unit
        in '$questionId|${lastReviewed.microsecondsSinceEpoch}'.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return hash;
  }

  /// +-5% (at least a day) from 3 days up, so cards studied together spread
  /// out.
  static double _fuzz(double secs, math.Random random) {
    if (secs < 3 * _day) return secs;
    final range = math.max(_day, secs * 0.05);
    return secs + (random.nextDouble() * 2 - 1) * range;
  }

  static double _roundDays(double secs) =>
      secs < _day ? secs : (secs / _day).round() * _day;

  static Duration _seconds(double secs) => Duration(seconds: secs.round());

  /// Whether the card has been answered at least once.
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