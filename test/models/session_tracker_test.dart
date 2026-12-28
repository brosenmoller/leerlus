import 'package:flutter_test/flutter_test.dart';
import 'package:leerlus/models/session_tracker.dart';
import 'package:leerlus/models/user_question_data.dart';

void main() {
  group('combo', () {
    test('grows on correct answers, resets on a miss, keeps the best', () {
      final t = SessionTracker(total: 50);
      for (var i = 0; i < 4; i++) {
        t.record(true);
      }
      expect(t.combo, 4);
      final miss = t.record(false);
      expect(miss.combo, 0);
      expect(miss.brokenCombo, 4);
      expect(t.combo, 0);
      t.record(true);
      expect(t.bestCombo, 4);
      expect(t.answered, 6);
      expect(t.correct, 5);
    });

    test('preview predicts record without changing anything', () {
      final t = SessionTracker(total: 30);
      for (var i = 0; i < 9; i++) {
        t.record(true);
      }
      final preview = t.preview(true);
      expect(t.combo, 9);
      expect(t.answered, 9);
      final recorded = t.record(true);
      expect(preview.combo, recorded.combo);
      expect(preview.lightning, recorded.lightning);
      expect(preview.encouragement, recorded.encouragement);
      expect(recorded.combo, 10);
      expect(recorded.lightning, isTrue);
      expect(recorded.encouragement, EncouragementKind.combo);
    });

    test('lightning at 10 and then every 25', () {
      final hits = [
        for (var n = 1; n <= 120; n++)
          if (SessionTracker.isLightningMilestone(n)) n
      ];
      expect(hits, [10, 25, 50, 75, 100]);
    });

    test('combo milestones get a message even inside the cooldown', () {
      final t = SessionTracker(total: 100);
      final kinds = [for (var i = 0; i < 15; i++) t.record(true).encouragement];
      expect(kinds[4], EncouragementKind.combo); // 5
      expect(kinds[9], EncouragementKind.combo); // 10
      expect(kinds[14], EncouragementKind.combo); // 15
      expect(kinds.whereType<EncouragementKind>().length, 3);
    });
  });

  group('messages', () {
    test('a comeback after two misses in a row', () {
      final t = SessionTracker(total: 10);
      t.record(false);
      t.record(false);
      final f = t.record(true);
      expect(f.encouragement, EncouragementKind.comeback);
      expect(t.hadComeback, isTrue);
    });

    test('one miss is no comeback', () {
      final t = SessionTracker(total: 10);
      t.record(true);
      t.record(false);
      expect(t.record(true).encouragement, isNull);
      expect(t.hadComeback, isFalse);
    });

    test('halfway, steady and one more in a long session', () {
      final t = SessionTracker(total: 40);
      final kinds = <int, EncouragementKind>{};
      for (var i = 1; i <= 40; i++) {
        // Alternating, so no combo milestone gets in the way.
        final f = t.record(i.isOdd);
        if (f.encouragement != null) kinds[i] = f.encouragement!;
      }
      expect(kinds[20], EncouragementKind.halfway);
      expect(kinds[39], EncouragementKind.oneMore);
      expect(kinds.containsKey(40), isFalse);
    });

    test('steady at a round number when nothing else applies', () {
      final t = SessionTracker(total: 100);
      EncouragementKind? at20, at40;
      for (var i = 1; i <= 40; i++) {
        final f = t.record(i.isOdd);
        if (i == 20) at20 = f.encouragement;
        if (i == 40) at40 = f.encouragement;
      }
      expect(at20, EncouragementKind.steady);
      expect(at40, EncouragementKind.steady);
    });

    test('short sessions get no halfway or steady message', () {
      final t = SessionTracker(total: 6);
      final kinds = [for (var i = 1; i <= 6; i++) t.record(i.isOdd).encouragement];
      expect(kinds.whereType<EncouragementKind>(), isEmpty);
    });

    test('the cooldown keeps messages apart', () {
      final t = SessionTracker(total: 40);
      // A comeback at answer 3; a second one at answer 6 is too soon.
      t.record(false);
      t.record(false);
      expect(t.record(true).encouragement, EncouragementKind.comeback);
      t.record(false);
      t.record(false);
      expect(t.record(true).encouragement, isNull); // answer 6, within 4
    });
  });

  test('copy and restore undo an answer', () {
    final t = SessionTracker(total: 20);
    t.record(true, time: const Duration(seconds: 2));
    t.record(true);
    final snapshot = t.copy();
    t.record(false,
        time: const Duration(seconds: 9),
        transition: const CardTransition(lapsed: true));
    expect(t.combo, 0);
    t.restore(snapshot);
    expect(t.combo, 2);
    expect(t.answered, 2);
    expect(t.lapsed, 0);
    expect(t.answerTimes, [const Duration(seconds: 2)]);
  });

  group('card transitions', () {
    final now = DateTime(2026, 6, 1, 12);

    UserQuestionData card({int streak = 0, int interval = 0, DateTime? next}) =>
        UserQuestionData(
          questionId: 'q',
          streak: streak,
          intervalSeconds: interval.toDouble(),
          nextReview: next ?? now,
        );

    test('a new card answered Good is learned', () {
      final t = CardTransition.of(
          null, card(interval: 600), SrsQuality.good, now);
      expect(t.newLearned, isTrue);
      expect(t.promoted, isFalse);
    });

    test('a new card answered Again is not learned', () {
      final t = CardTransition.of(null, card(interval: 60), SrsQuality.again, now);
      expect(t.newLearned, isFalse);
    });

    test('a learning card that graduates is promoted', () {
      final t = CardTransition.of(card(interval: 600),
          card(streak: 1, interval: 86400), SrsQuality.good, now);
      expect(t.promoted, isTrue);
      expect(t.newLearned, isFalse);
    });

    test('a review card answered Again lapses', () {
      final t = CardTransition.of(card(streak: 3, interval: 86400 * 10),
          card(interval: 86400 * 5), SrsQuality.again, now);
      expect(t.lapsed, isTrue);
    });

    test('a month or more away is resting long', () {
      final t = CardTransition.of(
          card(streak: 4, interval: 86400 * 20),
          card(
              streak: 5,
              interval: 86400 * 40,
              next: now.add(const Duration(days: 40))),
          SrsQuality.good,
          now);
      expect(t.restingLong, isTrue);
    });
  });
}
