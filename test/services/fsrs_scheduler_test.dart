import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:hive/hive.dart';
// A second, independent Hive instance plays the older build below.
// ignore: implementation_imports
import 'package:hive/src/hive_impl.dart';
import 'package:leerlus/models/fsrs_settings.dart';
import 'package:leerlus/models/srs_settings.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/services/fsrs_scheduler.dart';
import 'package:leerlus/services/memory_stats.dart';
import 'package:leerlus/services/review_log_service.dart';

import 'fsrs_golden_vectors.dart';

/// Tests for [FsrsScheduler], the adapter between Leerlus cards and the
/// `fsrs` package: the SM-2 conversion, dual-writing the SM-2 fields, and the
/// guarantees that make switching back safe. See CLAUDE.md "SRS scheduling".
void main() {
  const day = Duration(days: 1);
  const scheduler = FsrsScheduler(FsrsSettings());
  final w = fsrs.defaultParameters;
  final t0 = DateTime(2026, 6, 1, 12);

  UserQuestionData sm2Card({
    int streak = 3,
    double ease = 2.5,
    Duration interval = const Duration(days: 30),
    DateTime? lastReviewed,
  }) {
    final last = lastReviewed ?? t0;
    return UserQuestionData(
      questionId: 'q1',
      streak: streak,
      easeFactor: ease,
      intervalSeconds: interval.inSeconds.toDouble(),
      spacedRepetitionEnabled: true,
      lastReviewed: last,
      nextReview: last.add(interval),
    );
  }

  group('memoryStateFromSm2 matches fsrs-rs', () {
    for (final (ease, interval, retention, stability, difficulty)
        in fsrsSm2Conversions) {
      test('ease $ease, $interval days, retention $retention', () {
        final m = FsrsScheduler.memoryStateFromSm2(
            ease: ease, intervalDays: interval, w: w, retention: retention);
        // fsrs-rs computes in f32.
        expect(m.stability, closeTo(stability, stability * 1e-5));
        expect(m.difficulty, closeTo(difficulty, 1e-4));
      });
    }
  });

  test('easeFromMemoryState inverts the conversion', () {
    for (final ease in [1.5, 2.0, 2.5]) {
      final m = FsrsScheduler.memoryStateFromSm2(
          ease: ease, intervalDays: 30, w: w);
      expect(
          FsrsScheduler.easeFromMemoryState(
              stability: m.stability, difficulty: m.difficulty, w: w),
          closeTo(ease, 1e-9));
    }
  });

  group('toCard', () {
    test('a never-studied card is a fresh learning card', () {
      final c = scheduler.toCard(UserQuestionData(
          questionId: 'q', spacedRepetitionEnabled: true, nextReview: t0));
      expect(c.state, fsrs.State.learning);
      expect(c.step, 0);
      expect(c.stability, isNull);
      expect(c.due, t0.toUtc());
    });

    test('an SM-2 learning step starts over in learning', () {
      final c = scheduler.toCard(
          sm2Card(streak: 0, interval: const Duration(minutes: 30)));
      expect(c.state, fsrs.State.learning);
      expect(c.stability, isNull);
    });

    test('a lapsed card relearns from its reduced interval', () {
      final c = scheduler.toCard(sm2Card(streak: 0, interval: day * 4));
      expect(c.state, fsrs.State.relearning);
      expect(c.step, 0);
      expect(c.stability, closeTo(4, 1e-9));
    });

    test('a graduated card is a review card, due date unchanged', () {
      final d = sm2Card(interval: day * 30);
      final c = scheduler.toCard(d);
      expect(c.state, fsrs.State.review);
      expect(c.step, isNull);
      expect(c.stability, closeTo(30, 1e-9));
      expect(c.due, d.nextReview.toUtc());
      expect(c.lastReview, d.lastReviewed.toUtc());
      // The interval was set for 90% recall, so that is what it predicts.
      expect(
          scheduler.retrievability(d, now: d.nextReview), closeTo(0.9, 1e-3));
    });

    test('a stored FSRS state wins over the SM-2 fields', () {
      final d = sm2Card()
        ..stability = 12
        ..difficulty = 3
        ..fsrsState = fsrs.State.review.value;
      final c = scheduler.toCard(d);
      expect(c.stability, 12);
      expect(c.difficulty, 3);
    });
  });

  group('answer', () {
    test('the preview on a copy matches the real answer, fuzz included', () {
      for (final q in SrsQuality.values) {
        final d = sm2Card(interval: day * 60);
        final preview = d.copy();
        scheduler.answer(preview, q, now: t0.add(day * 60));
        scheduler.answer(d, q, now: t0.add(day * 60));
        expect(d.nextReview, preview.nextReview, reason: q.name);
        expect(d.stability, preview.stability, reason: q.name);
      }
    });

    test('a pass writes the FSRS state and a matching SM-2 schedule', () {
      final d = sm2Card(interval: day * 30);
      final now = t0.add(day * 30);
      scheduler.answer(d, SrsQuality.good, now: now);
      expect(d.fsrsState, fsrs.State.review.value);
      expect(d.fsrsStep, isNull);
      expect(d.stability, greaterThan(30));
      expect(d.streak, 4);
      expect(d.lastReviewed, now);
      expect(d.nextReview.isAfter(now.add(day * 30)), isTrue);
      expect(d.intervalSeconds,
          d.nextReview.difference(d.lastReviewed).inSeconds.toDouble());
      expect(d.easeFactor, inInclusiveRange(1.1, 3.0));
    });

    test('Again lapses: relearning, streak 0, interval keeps the stability',
        () {
      final d = sm2Card(interval: day * 30);
      scheduler.answer(d, SrsQuality.again, now: t0.add(day * 30));
      expect(d.fsrsState, fsrs.State.relearning.value);
      expect(d.streak, 0);
      expect(d.nextReview.difference(d.lastReviewed),
          const Duration(minutes: 10));
      expect(d.intervalSeconds,
          greaterThanOrEqualTo(d.stability! * day.inSeconds));
    });

    test('a new card goes through the learning steps', () {
      final d = UserQuestionData(
          questionId: 'q', spacedRepetitionEnabled: true, lastReviewed: t0);
      scheduler.answer(d, SrsQuality.good, now: t0);
      expect(d.fsrsState, fsrs.State.learning.value);
      expect(d.fsrsStep, 1);
      expect(d.nextReview.difference(d.lastReviewed),
          const Duration(minutes: 10));
      expect(d.streak, 0);
      expect(d.hasProgress, isTrue);
      scheduler.answer(d, SrsQuality.good, now: d.nextReview);
      expect(d.fsrsState, fsrs.State.review.value);
      expect(d.streak, 1);
    });

    test('round trip SM-2 -> FSRS -> SM-2 keeps a valid schedule', () {
      final d = sm2Card(interval: day * 20);
      scheduler.answer(d, SrsQuality.good, now: t0.add(day * 20));
      final fsrsInterval = d.intervalSeconds;

      // Back on SM-2: it continues from the FSRS interval and drops the now
      // stale FSRS state.
      d.updateAfterAnswer(SrsQuality.good, const SrsSettings());
      expect(d.hasFsrsState, isFalse);
      expect(d.streak, 5);
      expect(d.intervalSeconds, greaterThan(fsrsInterval));
      expect(d.isDue, isFalse);

      // And on to FSRS again: converted afresh from the SM-2 fields.
      final c = scheduler.toCard(d);
      expect(c.state, fsrs.State.review);
      expect(c.stability, closeTo(d.intervalSeconds / day.inSeconds, 1e-9));
    });
  });

  test('custom weights, steps and retention reach the package', () {
    final weights = List<double>.of(w)..[2] = 5.0;
    final custom = FsrsScheduler(
      FsrsSettings(
        desiredRetention: 0.8,
        learningStepsMinutes: const [],
        parameters: weights,
        maxIntervalDays: 365,
      ),
    );
    final d = UserQuestionData(questionId: 'q', lastReviewed: t0);
    custom.answer(d, SrsQuality.good, now: t0);
    // No learning steps: Good graduates straight away, with w[2] as the
    // initial stability, and the lower retention stretches the interval.
    expect(d.fsrsState, fsrs.State.review.value);
    expect(d.stability, 5.0);
    expect(d.nextReview.difference(d.lastReviewed).inDays, greaterThan(5));
  });

  test('no maximum interval by default, and a set one caps the interval', () {
    expect(const FsrsSettings().maxIntervalDays, isNull);
    expect(const FsrsSettings().effectiveMaxIntervalDays,
        FsrsSettings.noLimitDays);

    UserQuestionData mature() => UserQuestionData(
          questionId: 'q',
          lastReviewed: t0.subtract(const Duration(days: 400)),
          stability: 400,
          difficulty: 5,
          fsrsState: fsrs.State.review.value,
        );
    final free = mature();
    scheduler.answer(free, SrsQuality.good, now: t0);
    expect(free.nextReview.difference(t0).inDays, greaterThan(60));

    final capped = mature();
    const FsrsScheduler(FsrsSettings(maxIntervalDays: 60))
        .answer(capped, SrsQuality.good, now: t0);
    expect(capped.nextReview.difference(t0).inDays, lessThanOrEqualTo(60));
  });

  group('FsrsSettings parsing', () {
    test('steps', () {
      expect(FsrsSettings.parseSteps('1, 10'), [1, 10]);
      expect(FsrsSettings.parseSteps(' 5 '), [5]);
      expect(FsrsSettings.parseSteps(''), isEmpty);
      expect(FsrsSettings.parseSteps('1, x'), isNull);
      expect(FsrsSettings.parseSteps('0'), isNull);
    });

    test('parameters', () {
      final text = FsrsSettings.formatParameters(w);
      expect(FsrsSettings.parseParameters(text), hasLength(21));
      expect(FsrsSettings.parseParameters('[$text]'), hasLength(21));
      expect(FsrsSettings.parseParameters('1, 2, 3'), isNull);
      final outOfBounds = List<double>.of(w)..[20] = 5.0;
      expect(
          FsrsSettings.parseParameters(
              FsrsSettings.formatParameters(outOfBounds)),
          isNull);
    });

    test('accepts what tool/fsrs_optimize.py prints', () {
      expect(
          FsrsSettings.parseParameters(
              '0.5630, 3.4343, 6.1257, 22.0317, 6.4114, 0.7540, 3.0832, '
              '0.0043, 1.8241, 0.0828, 0.7620, 1.4900, 0.0795, 0.2671, '
              '1.6640, 0.6014, 1.8729, 0.5702, 0.0632, 0.0573, 0.1103'),
          isNotNull);
    });
  });

  test('MemoryStats', () {
    final now = t0.add(day * 10);
    ReviewLogEntry log(int daysAgo, SrsQuality q, int prior) => ReviewLogEntry(
          origin: 'o',
          seq: daysAgo,
          questionId: 'q',
          reviewedAt: now.subtract(Duration(days: daysAgo)).toUtc(),
          quality: q,
          priorState: prior,
          algorithm: 'fsrs',
        );
    final stats = MemoryStats.compute(
      cards: [
        sm2Card(interval: day * 10), // due now, retrievability 0.9
        sm2Card(interval: day * 100), // not due this week
        UserQuestionData(
            questionId: 'new', spacedRepetitionEnabled: true, nextReview: t0),
        UserQuestionData(
            questionId: 'queued', spacedRepetitionEnabled: true, queued: true),
      ],
      logs: [
        log(1, SrsQuality.good, ReviewLogEntry.stateReview),
        log(2, SrsQuality.again, ReviewLogEntry.stateReview),
        log(3, SrsQuality.hard, ReviewLogEntry.stateReview),
        log(4, SrsQuality.again, ReviewLogEntry.stateLearning), // not a review
        log(40, SrsQuality.again, ReviewLogEntry.stateReview), // too old
      ],
      scheduler: scheduler,
      now: now,
    );
    expect(stats.reviewCount, 3);
    expect(stats.trueRetention, closeTo(2 / 3, 1e-9));
    expect(stats.dueNextWeek, 2, reason: 'the due card and the new one');
    expect(stats.averageRetrievability, inExclusiveRange(0.9, 1.0));
  });

  test('an older build reads cards with FSRS fields', () async {
    final dir = await Directory.systemTemp.createTemp('fsrs_hive_compat');
    try {
      final current = HiveImpl()..init(dir.path);
      current.registerAdapter(UserQuestionDataAdapter());
      final box = await current.openBox<UserQuestionData>('userQuestions');
      final d = sm2Card(interval: day * 30);
      scheduler.answer(d, SrsQuality.good, now: t0.add(day * 30));
      await box.put('q1', d);
      await current.close();

      final older = HiveImpl()..init(dir.path);
      older.registerAdapter(_PreFsrsAdapter());
      final oldBox = await older.openBox<_PreFsrsCard>('userQuestions');
      final read = oldBox.get('q1')!;
      expect(read.streak, d.streak);
      expect(read.intervalSeconds, d.intervalSeconds);
      expect(read.nextReview, d.nextReview);
      expect(read.easeFactor, d.easeFactor);
      await older.close();
    } finally {
      await dir.delete(recursive: true);
    }
  });
}

/// The fields of [UserQuestionData] before FSRS, read the way the adapter
/// generated for it did (`user_question_data.g.dart` before field 9).
class _PreFsrsCard {
  final int streak;
  final double easeFactor;
  final double intervalSeconds;
  final DateTime nextReview;
  _PreFsrsCard(
      this.streak, this.easeFactor, this.intervalSeconds, this.nextReview);
}

class _PreFsrsAdapter extends TypeAdapter<_PreFsrsCard> {
  @override
  final int typeId = 0;

  @override
  _PreFsrsCard read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return _PreFsrsCard(fields[1] as int, fields[2] as double,
        fields[3] as double, fields[5] as DateTime);
  }

  @override
  void write(BinaryWriter writer, _PreFsrsCard obj) =>
      throw UnimplementedError();
}
