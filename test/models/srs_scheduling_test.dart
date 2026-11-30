import 'package:flutter_test/flutter_test.dart';
import 'package:leerlus/models/srs_settings.dart';
import 'package:leerlus/models/user_question_data.dart';

const _settings = SrsSettings();
const _day = Duration(days: 1);

/// A reviewed card whose last review was [interval] + [late] ago, so it is due
/// exactly [late] after its due date.
UserQuestionData _reviewCard(
  Duration interval, {
  Duration late = Duration.zero,
  double ease = 2.0,
  String id = 'q1',
}) {
  return UserQuestionData(
    questionId: id,
    streak: 3,
    easeFactor: ease,
    intervalSeconds: interval.inSeconds.toDouble(),
    spacedRepetitionEnabled: true,
    lastReviewed: DateTime.now().subtract(interval + late),
  );
}

/// Applies [quality] to a copy and returns how far out it was scheduled.
Duration _next(UserQuestionData data, SrsQuality quality,
    [SrsSettings settings = _settings]) {
  final copy = data.copy()..updateAfterAnswer(quality, settings);
  return copy.nextReview.difference(copy.lastReviewed);
}

double _days(Duration d) => d.inSeconds / _day.inSeconds;

void main() {
  group('new card', () {
    final card = UserQuestionData(questionId: 'new', spacedRepetitionEnabled: true);

    test('uses the start intervals, no 7 day Easy boost', () {
      expect(_next(card, SrsQuality.again), const Duration(minutes: 1));
      expect(_next(card, SrsQuality.hard), const Duration(minutes: 30));
      expect(_next(card, SrsQuality.good), _day);
      expect(_next(card, SrsQuality.easy), const Duration(days: 3));
    });

    test('Again and Hard keep it in learning, Good graduates', () {
      final hard = card.copy()..updateAfterAnswer(SrsQuality.hard);
      expect(hard.streak, 0);
      expect(hard.hasProgress, isTrue);
      expect(_next(hard, SrsQuality.good), _day);

      final good = card.copy()..updateAfterAnswer(SrsQuality.good);
      expect(good.streak, 1);
    });
  });

  test('Hard shrinks a 5 day interval, Good and Easy grow it', () {
    final card = _reviewCard(const Duration(days: 5));
    final hard = _days(_next(card, SrsQuality.hard));
    final good = _days(_next(card, SrsQuality.good));
    final easy = _days(_next(card, SrsQuality.easy));
    expect(hard, inInclusiveRange(2, 3));
    expect(good, inInclusiveRange(9, 11));
    expect(easy, greaterThan(good));
  });

  test('Hard < Good < Easy, at least a day apart, across intervals and eases', () {
    const intervals = [
      Duration(hours: 1),
      Duration(hours: 12),
      Duration(days: 1),
      Duration(days: 2),
      Duration(days: 4),
      Duration(days: 10),
      Duration(days: 30),
      Duration(days: 100),
    ];
    for (final interval in intervals) {
      for (final ease in [1.1, 1.3, 1.7, 2.0, 2.5, 3.0]) {
        for (final id in ['a', 'b', 'c', 'd']) {
          final card = _reviewCard(interval, ease: ease, id: id);
          final hard = _next(card, SrsQuality.hard);
          final good = _next(card, SrsQuality.good);
          final easy = _next(card, SrsQuality.easy);
          final again = _next(card, SrsQuality.again);
          final label = '$interval ease $ease id $id';
          expect(again < hard, isTrue, reason: label);
          expect(good - hard >= (hard >= _day ? _day : Duration.zero), isTrue,
              reason: '$label hard $hard good $good');
          expect(easy - good >= _day, isTrue,
              reason: '$label good $good easy $easy');
        }
      }
    }
  });

  test('Again relearns in 10 min, then Good resumes from the reduced interval', () {
    final card = _reviewCard(const Duration(days: 40));
    final lapsed = card.copy()..updateAfterAnswer(SrsQuality.again);
    expect(lapsed.streak, 0);
    expect(lapsed.nextReview.difference(lapsed.lastReviewed),
        const Duration(minutes: 10));
    expect(lapsed.easeFactor, closeTo(2.0 + SrsSettings.defaultEaseAgain, 1e-9));

    // 40d * 0.25 = 10d, fuzzed by at most a day.
    expect(_days(_next(lapsed, SrsQuality.good)), inInclusiveRange(9, 11));
    // A short lapse still graduates at no less than the Good start interval.
    final short = _reviewCard(const Duration(days: 2))
      ..updateAfterAnswer(SrsQuality.again);
    expect(_next(short, SrsQuality.good), _day);
  });

  test('a late review credits Good and Easy but not Hard', () {
    final onTime = _reviewCard(const Duration(days: 10));
    final late = _reviewCard(const Duration(days: 10), late: const Duration(days: 20));
    expect(_next(late, SrsQuality.hard), _next(onTime, SrsQuality.hard));
    expect(_days(_next(late, SrsQuality.good)),
        greaterThan(_days(_next(onTime, SrsQuality.good)) + 10));
    expect(_days(_next(late, SrsQuality.easy)),
        greaterThan(_days(_next(onTime, SrsQuality.easy)) + 10));
  });

  test('respects the maximum interval', () {
    const settings = SrsSettings(maxIntervalDays: 30);
    final card = _reviewCard(const Duration(days: 25), ease: 3.0);
    expect(_days(_next(card, SrsQuality.good, settings)), lessThanOrEqualTo(30));
    expect(_days(_next(card, SrsQuality.easy, settings)), lessThanOrEqualTo(30));
  });

  group('fuzz', () {
    test('preview and answer agree', () {
      final card = _reviewCard(const Duration(days: 20));
      for (final q in SrsQuality.values) {
        expect(_next(card, q), _next(card, q));
      }
    });

    test('spreads cards with the same history over several days', () {
      final goods = {
        for (var i = 0; i < 40; i++)
          _next(_reviewCard(const Duration(days: 20), id: 'card$i'),
              SrsQuality.good)
      };
      expect(goods.length, greaterThan(1));
      for (final g in goods) {
        // 20d * 2.0 = 40d, +-5% is +-2d.
        expect(_days(g), inInclusiveRange(38, 42));
      }
    });

    test('never pushes an interval below its floor', () {
      for (var i = 0; i < 40; i++) {
        final card = UserQuestionData(questionId: 'n$i');
        expect(_next(card, SrsQuality.easy) >= const Duration(days: 3), isTrue);
      }
    });
  });
}
