import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:leerlus/models/map_border_mode.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/services/srs_service.dart';

/// The border stage of map cards ([SrsService.applyMapStage]): learned with
/// borders until the card graduates, then the schedule starts over without
/// borders, and two Again answers in a row bring the borders back.
void main() {
  const ease = 2.5;
  final t0 = DateTime(2026, 6, 1, 12);

  UserQuestionData card({
    int streak = 0,
    int? fsrsState,
    int stage = 0,
    int misses = 0,
  }) =>
      UserQuestionData(
        questionId: 'q',
        streak: streak,
        easeFactor: 2.8,
        intervalSeconds: 3 * 86400,
        stability: fsrsState == null ? null : 4.2,
        difficulty: fsrsState == null ? null : 5.0,
        fsrsState: fsrsState,
        fsrsStep: fsrsState == 1 ? 0 : null,
        mapStage: stage,
        mapStageMisses: misses,
        lastReviewed: t0,
        nextReview: t0.add(const Duration(days: 3)),
      );

  group('with borders', () {
    test('an SM-2 card that graduated moves on and starts over', () {
      final c = card(streak: 1);
      SrsService.applyMapStage(c, SrsQuality.good, ease);
      expect(c.mapStage, 1);
      expect(c.mapStageMisses, 0);
      expect(c.streak, 0);
      expect(c.easeFactor, ease);
      expect(c.nextReview, t0, reason: 'due again right away, without borders');
      expect(c.hasProgress, isTrue,
          reason: 'still counts as studied, so it is never queued again');
    });

    test('an FSRS card in review moves on and loses its memory state', () {
      final c = card(fsrsState: 2);
      SrsService.applyMapStage(c, SrsQuality.good, ease);
      expect(c.mapStage, 1);
      expect(c.hasFsrsState, isFalse);
      expect(c.nextReview, t0);
    });

    test('a card still learning keeps its borders and schedule', () {
      final sm2 = card(streak: 0);
      SrsService.applyMapStage(sm2, SrsQuality.good, ease);
      expect(sm2.mapStage, 0);
      expect(sm2.nextReview, t0.add(const Duration(days: 3)));

      final fsrs = card(fsrsState: 1);
      SrsService.applyMapStage(fsrs, SrsQuality.good, ease);
      expect(fsrs.mapStage, 0);
      expect(fsrs.stability, 4.2);
    });
  });

  group('without borders', () {
    test('one Again is counted, a second sends the borders back', () {
      final c = card(stage: 1, streak: 0);
      SrsService.applyMapStage(c, SrsQuality.again, ease);
      expect(c.mapStage, 1);
      expect(c.mapStageMisses, 1);
      SrsService.applyMapStage(c, SrsQuality.again, ease);
      expect(c.mapStage, 0);
      expect(c.mapStageMisses, 0);
    });

    test('any other answer resets the count', () {
      final c = card(stage: 1, misses: 1);
      SrsService.applyMapStage(c, SrsQuality.hard, ease);
      expect(c.mapStage, 1);
      expect(c.mapStageMisses, 0);
    });

    test('graduating again does not restart the schedule', () {
      final c = card(stage: 1, streak: 2);
      SrsService.applyMapStage(c, SrsQuality.good, ease);
      expect(c.mapStage, 1);
      expect(c.streak, 2);
      expect(c.nextReview, t0.add(const Duration(days: 3)));
    });
  });

  group('border modes', () {
    test('mixed honours a custom miss count', () {
      final c = card(stage: 1);
      SrsService.applyMapStage(c, SrsQuality.again, ease, maxMisses: 3);
      SrsService.applyMapStage(c, SrsQuality.again, ease, maxMisses: 3);
      expect(c.mapStage, 1);
      expect(c.mapStageMisses, 2);
      SrsService.applyMapStage(c, SrsQuality.again, ease, maxMisses: 3);
      expect(c.mapStage, 0);
      expect(c.mapStageMisses, 0);
    });

    test('always leaves a graduated card on its stage and schedule', () {
      final c = card(streak: 1);
      SrsService.applyMapStage(c, SrsQuality.good, ease,
          mode: MapBorderMode.always);
      expect(c.mapStage, 0);
      expect(c.streak, 1);
      expect(c.nextReview, t0.add(const Duration(days: 3)));
    });

    test('never moves a card to stage 1 without a restart', () {
      final c = card(streak: 1);
      SrsService.applyMapStage(c, SrsQuality.good, ease,
          mode: MapBorderMode.never);
      expect(c.mapStage, 1);
      expect(c.streak, 1);
      expect(c.nextReview, t0.add(const Duration(days: 3)));
      for (var i = 0; i < 3; i++) {
        SrsService.applyMapStage(c, SrsQuality.again, ease,
            mode: MapBorderMode.never);
      }
      expect(c.mapStage, 1, reason: 'misses never bring the borders back');
    });

    test('showsMapBorders follows the mode', () {
      final learning = card();
      final review = card(stage: 1);
      for (final c in [learning, review, null]) {
        expect(SrsService.showsMapBorders(c, MapBorderMode.always), isTrue);
        expect(SrsService.showsMapBorders(c, MapBorderMode.never), isFalse);
      }
      expect(SrsService.showsMapBorders(learning, MapBorderMode.mixed), isTrue);
      expect(SrsService.showsMapBorders(review, MapBorderMode.mixed), isFalse);
      expect(SrsService.showsMapBorders(null, MapBorderMode.mixed), isTrue);
    });
  });

  test('copy keeps the stage', () {
    final c = card(stage: 1, misses: 1).copy();
    expect(c.mapStage, 1);
    expect(c.mapStageMisses, 1);
  });

  group('sync merge', () {
    late Directory tempDir;
    final srs = SrsService();

    setUpAll(() async {
      tempDir = await Directory.systemTemp.createTemp('map_stage_test');
      Hive.init(tempDir.path);
      if (!Hive.isAdapterRegistered(0)) {
        Hive.registerAdapter(UserQuestionDataAdapter());
      }
      await srs.init();
    });

    tearDownAll(() async {
      await Hive.deleteFromDisk();
      await tempDir.delete(recursive: true);
    });

    test('the stage follows the newer schedule, and survives the box', () async {
      await srs.upsertUserData(card(streak: 1));
      final newer = card(stage: 1, misses: 1)
        ..streak = 0
        ..intervalSeconds = 60
        ..lastReviewed = t0.add(const Duration(hours: 1));
      expect(await srs.upsertUserData(newer), isTrue);
      final stored = srs.getStoredUserData('q')!;
      expect(stored.mapStage, 1);
      expect(stored.mapStageMisses, 1);

      // An older entry does not take the stage back.
      await srs.upsertUserData(card(streak: 4));
      expect(srs.getStoredUserData('q')!.mapStage, 1);
    });
  });
}
