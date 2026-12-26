import 'dart:math' as math;

import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:leerlus/models/fsrs_settings.dart';
import 'package:leerlus/models/user_question_data.dart';

class FsrsScheduler {
  final FsrsSettings settings;

  const FsrsScheduler(this.settings);

  static const double _day = 24.0 * 3600;

  /// Retention assumed behind SM-2 intervals (Anki's default).
  static const double sm2Retention = 0.9;

  /// Seeded so a preview and the real answer get the same interval.
  fsrs.Scheduler _scheduler(int seed) {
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
      maximumInterval: math.max(1, settings.effectiveMaxIntervalDays),
    );
  }

  /// Port of `memory_state_from_sm2_scalar` in fsrs-rs (`src/model_v6.rs`).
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

  /// Inverse of [memoryStateFromSm2], so switching back to SM-2 keeps working.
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
      // New, or still in an SM-2 learning step.
      return fsrs.Card(cardId: 0, due: due);
    }
    final memory = memoryStateFromSm2(
      ease: d.easeFactor,
      intervalDays: intervalDays,
      w: settings.effectiveParameters,
    );
    return fsrs.Card(
      cardId: 0,
      // Streak 0 with a day-scale interval is a lapsed card.
      state: d.streak == 0 ? fsrs.State.relearning : fsrs.State.review,
      step: d.streak == 0 ? 0 : null,
      stability: memory.stability,
      difficulty: memory.difficulty,
      due: due,
      lastReview: lastReview,
    );
  }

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

    // Mirror to SM-2, which at streak 0 graduates from intervalSeconds.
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

  /// Null when the card has no memory state yet.
  double? retrievability(UserQuestionData d, {DateTime? now}) {
    if (!d.hasProgress) return null;
    final card = toCard(d);
    if (card.stability == null) return null;
    return _scheduler(0).getCardRetrievability(card,
        currentDateTime: (now ?? DateTime.now()).toUtc());
  }
}
