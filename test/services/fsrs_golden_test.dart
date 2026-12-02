import 'package:flutter_test/flutter_test.dart';
import 'package:fsrs/fsrs.dart' as fsrs;

import 'fsrs_golden_vectors.dart';

/// The Dart `fsrs` package against py-fsrs at the commit it was ported from
/// (vectors in fsrs_golden_vectors.dart, made by tool/fsrs_golden_vectors.py).
/// Proves the port schedules exactly like the reference, and catches any
/// behaviour change when the pinned version is bumped.
void main() {
  for (final (name, settings, reviews) in fsrsGoldenSequences) {
    test('matches py-fsrs: $name', () {
      List<Duration>? minutes(String key) => (settings[key] as List<int>?)
          ?.map((m) => Duration(minutes: m))
          .toList();
      final scheduler = fsrs.Scheduler(
        enableFuzzing: false,
        desiredRetention: (settings['desiredRetention'] as double?) ?? 0.9,
        learningSteps: minutes('learningStepsMinutes') ??
            const [Duration(minutes: 1), Duration(minutes: 10)],
        relearningSteps: minutes('relearningStepsMinutes') ??
            const [Duration(minutes: 10)],
        maximumInterval: (settings['maximumInterval'] as int?) ?? 36500,
      );
      var card = fsrs.Card(
          cardId: 1, due: DateTime.utc(2026, 1, 5, 9));
      for (final (i, r) in reviews.indexed) {
        final (at, rating, state, step, stability, difficulty, due) = r;
        card = scheduler
            .reviewCard(card, fsrs.Rating.fromValue(rating),
                reviewDateTime: DateTime.parse(at))
            .card;
        final where = 'review ${i + 1}';
        expect(card.state.value, state, reason: where);
        expect(card.step, step, reason: where);
        expect(card.stability, closeTo(stability, 1e-6), reason: where);
        expect(card.difficulty, closeTo(difficulty, 1e-6), reason: where);
        expect(card.due, DateTime.parse(due), reason: where);
      }
    });
  }
}
