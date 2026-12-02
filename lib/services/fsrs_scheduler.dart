import 'dart:math' as math;

import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:leerlus/models/fsrs_settings.dart';
import 'package:leerlus/models/user_question_data.dart';

/// Thin adapter between [UserQuestionData] and the `fsrs` package (the
/// official Dart port of py-fsrs, FSRS-6). This is the only file that imports
/// `package:fsrs`; the algorithm itself lives entirely in the package.
///
/// Our own code here is limited to:
///  - converting a card that has only SM-2 state into an FSRS memory state
///    ([memoryStateFromSm2], ported from Anki's fsrs-rs), so existing progress
///    carries over without review history;
///  - dual-writing the SM-2 fields after an FSRS review, so switching back to
///    SM-2, syncing with an older build, or installing an older build all keep
///    a valid interval and due date.
///
/// See CLAUDE.md "SRS scheduling".
class FsrsScheduler {
  final FsrsSettings settings;
  final int maxIntervalDays;

  const FsrsScheduler(this.settings, {required this.maxIntervalDays});

  static const double _day = 24.0 * 3600;

  /// The retention SM-2 intervals are assumed to have been set at when an SM-2
  /// card is converted. Anki uses the same default when it has no review
  /// history to estimate it from.
  static const double sm2Retention = 0.9;

  /// Builds a scheduler whose fuzz is seeded by [seed], so a preview on a copy
  /// and the real answer produce the same interval.
  fsrs.Scheduler _scheduler(int seed) {
    // customRandom is the package's only way to seed the fuzz; it is marked
    // for testing because py-fsrs has no such hook, not because it is unsafe.
    // ignore: invalid_use_of_visible_for_testing_member
    return fsrs.Scheduler.customRandom(
      math.Random(seed),
      parameters: settings.effectiveParameters,
      desiredRetention: settings.desiredRetention,
      learningSteps: [
        for (final m in settings.learningStepsMinutes) Duration(minutes: m)
      ],
      relearningSteps: [
        for (final m in settings.relearningStepsMinutes) Duration(minutes: m)
      ],
      maximumInterval: math.max(1, maxIntervalDays),
    );
  }

  /// FSRS stability and difficulty for a card SM-2 last scheduled [ease] /
  /// [intervalDays]. Port of `memory_state_from_sm2_scalar` in fsrs-rs
  /// (`src/model_v6.rs`): the interval is taken as the point where recall had
  /// dropped to [retention], which gives the stability, and the ease factor as
  /// the stability increase of a successful review, inverted into difficulty.
  static ({double stability, double difficulty}) memoryStateFromSm2({
    required double ease,
    required double intervalDays,
    required List<double> w,
    double retention = sm2Retention,
  }) {
    final decay = -w[20];
    final factor = math.pow(0.9, 1 / decay) - 1;
    final stability = math.max(intervalDays, 0.0001) *
        factor /
        (math.pow(retention, 1 / decay) - 1);
    final difficulty = 11.0 -
        (ease - 1.0) /
            (math.exp(w[8]) *
                math.pow(stability, -w[9]) *
                (math.exp((1 - retention) * w[10]) - 1));
    return (
      stability: stability,
      difficulty: difficulty.clamp(fsrs.minDifficulty, fsrs.maxDifficulty),
    );
  }

  /// Inverse of the difficulty half of [memoryStateFromSm2]: the ease factor
  /// SM-2 would need to grow [stability] the way FSRS predicts. Used to keep
  /// [UserQuestionData.easeFactor] meaningful for a switch back to SM-2.
  static double easeFromMemoryState({
    required double stability,
    required double difficulty,
    required List<double> w,
    double retention = sm2Retention,
  }) {
    final ease = 1.0 +
        (11.0 - difficulty) *
            math.exp(w[8]) *
            math.pow(stability, -w[9]) *
            (math.exp((1 - retention) * w[10]) - 1);
    return ease.clamp(1.1, 3.0).toDouble();
  }

  /// The FSRS card for [d]: its stored memory state when it has one,
  /// otherwise one converted from its SM-2 state. The due date is never
  /// changed by the conversion.
  fsrs.Card toCard(UserQuestionData d) {
    final due = d.nextReview.toUtc();
    final lastReview = d.lastReviewed.toUtc();
    if (d.hasFsrsState) {
      final state = fsrs.State.fromValue(d.fsrsState!);
      return fsrs.Card(
        cardId: 0,
        state: state,
        step: state == fsrs.State.review ? null : (d.fsrsStep ?? 0),
        stability: d.stability,
        difficulty: d.difficulty,
        due: due,
        lastReview: lastReview,
      );
    }
    final intervalDays = d.intervalSeconds / _day;
    if (!d.hasProgress || (d.streak == 0 && intervalDays < 1)) {
      // New, or still in an SM-2 learning step: learn it from scratch.
      return fsrs.Card(cardId: 0, due: due);
    }
    final memory = memoryStateFromSm2(
      ease: d.easeFactor,
      intervalDays: intervalDays,
      w: settings.effectiveParameters,
    );
    return fsrs.Card(
      cardId: 0,
      // Streak 0 with a day-scale interval is a lapsed card relearning from
      // the reduced interval.
      state: d.streak == 0 ? fsrs.State.relearning : fsrs.State.review,
      step: d.streak == 0 ? 0 : null,
      stability: memory.stability,
      difficulty: memory.difficulty,
      due: due,
      lastReview: lastReview,
    );
  }

  /// Schedules [d] after an answer of [quality] at [now] and writes the result
  /// back, FSRS state and SM-2 fields alike.
  void answer(UserQuestionData d, SrsQuality quality, {DateTime? now}) {
    final reviewedAt = (now ?? DateTime.now()).toUtc();
    final card = toCard(d);
    final result = _scheduler(d.fuzzSeed).reviewCard(
      card,
      fsrs.Rating.fromValue(quality.index + 1),
      reviewDateTime: reviewedAt,
    );
    _apply(d, result.card);
  }

  void _apply(UserQuestionData d, fsrs.Card c) {
    final review = c.state == fsrs.State.review;
    d.stability = c.stability;
    d.difficulty = c.difficulty;
    d.fsrsState = c.state.value;
    d.fsrsStep = review ? null : c.step;
    d.lastReviewed = c.lastReview!.toLocal();
    d.nextReview = c.due.toLocal();

    // SM-2 mirror. A review-state card counts as a streak like an SM-2 pass;
    // (re)learning is streak 0, where SM-2 reads intervalSeconds as the
    // interval to graduate from: the step for a new card, the stability for a
    // lapsed one.
    final step = c.due.difference(c.lastReview!).inSeconds.toDouble();
    if (review) {
      d.streak += 1;
      d.intervalSeconds = step;
    } else {
      d.streak = 0;
      d.intervalSeconds = c.state == fsrs.State.relearning
          ? math.max(step, c.stability! * _day)
          : step;
    }
    d.easeFactor = easeFromMemoryState(
      stability: c.stability!,
      difficulty: c.difficulty!,
      w: settings.effectiveParameters,
    );
  }

  /// Probability that [d] is recalled at [now] (defaults to now), converting
  /// SM-2-only cards on the fly. Null for a card that was never studied.
  double? retrievability(UserQuestionData d, {DateTime? now}) {
    if (!d.hasProgress) return null;
    final card = toCard(d);
    if (card.stability == null) return null;
    return _scheduler(0).getCardRetrievability(card,
        currentDateTime: (now ?? DateTime.now()).toUtc());
  }
}
