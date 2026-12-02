import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:hive/hive.dart';
import 'package:leerlus/models/answer_type.dart';
import 'package:leerlus/models/fsrs_settings.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/services/review_log_service.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/services/srs_service.dart';

/// [SrsService] with the algorithm setting: answers go to the selected
/// scheduler and are logged, sync merges carry the FSRS state with the
/// schedule it belongs to, and a backup file restores the whole box.
void main() {
  late Directory tempDir;
  final srs = SrsService();
  final settings = SettingsService();
  final log = ReviewLogService();
  final t0 = DateTime(2026, 6, 1, 12);

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('srs_algorithm_test');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(UserQuestionDataAdapter());
    }
    await settings.init();
    await srs.init();
  });

  setUp(() async {
    await Hive.box<UserQuestionData>(SrsService.boxName).clear();
    await Hive.box('settings').clear();
    await log.debugClear();
  });

  tearDownAll(() async {
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  UserQuestionData stored(String id) => srs.getStoredUserData(id)!;

  UserQuestionData reviewed(String id,
          {DateTime? lastReviewed, int streak = 3}) =>
      UserQuestionData(
        questionId: id,
        streak: streak,
        easeFactor: 2.5,
        intervalSeconds: 10 * 86400,
        spacedRepetitionEnabled: true,
        enrollmentChangedAt: t0,
        lastReviewed: lastReviewed ?? t0,
        nextReview: (lastReviewed ?? t0).add(const Duration(days: 10)),
      );

  QuestionData question(String id) => QuestionData(
      id: id, questionVariants: const ['?'], answerType: AnswerType.flashcard);

  test('answers follow the selected algorithm and are logged', () async {
    await srs.updateUserData(reviewed('q1', lastReviewed: DateTime.now()));

    await srs.updateAfterAnswer(question('q1'), SrsQuality.good);
    expect(stored('q1').hasFsrsState, isFalse, reason: 'SM-2 by default');

    await settings.setSrsAlgorithm(SrsAlgorithm.fsrs);
    await srs.updateAfterAnswer(question('q1'), SrsQuality.good);
    expect(stored('q1').fsrsState, fsrs.State.review.value);

    final entries = log.entries.toList()..sort((a, b) => a.seq - b.seq);
    expect(entries.map((e) => e.algorithm), ['sm2', 'fsrs']);
    expect(entries.map((e) => e.priorState),
        [ReviewLogEntry.stateReview, ReviewLogEntry.stateReview]);
    expect(entries.every((e) => e.questionId == 'q1'), isTrue);
  });

  test('the button preview matches the real answer under FSRS', () async {
    await settings.setSrsAlgorithm(SrsAlgorithm.fsrs);
    await srs.updateUserData(reviewed('q1'));
    final preview = srs.getUserData(question('q1')).copy();
    srs.applyAnswer(preview, SrsQuality.easy);
    await srs.updateAfterAnswer(question('q1'), SrsQuality.easy);
    // Same day, so the elapsed whole days and thus the interval agree.
    expect(stored('q1').nextReview.difference(stored('q1').lastReviewed),
        preview.nextReview.difference(preview.lastReviewed));
  });

  test('a merge takes the FSRS state from the side whose schedule wins',
      () async {
    await settings.setSrsAlgorithm(SrsAlgorithm.fsrs);
    await srs.updateUserData(reviewed('q1'));
    srs.applyAnswer(stored('q1'), SrsQuality.good);
    final local = stored('q1');
    await srs.updateUserData(local);
    expect(local.hasFsrsState, isTrue);

    // An older peer (no FSRS fields) reviewed it later with SM-2: its
    // schedule wins, and so does its lack of FSRS state.
    expect(
        await srs.upsertUserData(reviewed('q1',
            lastReviewed: local.lastReviewed.add(const Duration(hours: 1)),
            streak: 7)),
        isTrue);
    expect(stored('q1').streak, 7);
    expect(stored('q1').hasFsrsState, isFalse);

    // A peer that reviewed it under FSRS even later brings its state along.
    final peer = reviewed('q1',
        lastReviewed: local.lastReviewed.add(const Duration(hours: 2)))
      ..stability = 42
      ..difficulty = 4
      ..fsrsState = fsrs.State.review.value;
    await srs.upsertUserData(peer);
    expect(stored('q1').stability, 42);
    expect(stored('q1').difficulty, 4);

    // An older entry changes nothing.
    expect(await srs.upsertUserData(reviewed('q1')), isFalse);
    expect(stored('q1').stability, 42);
  });

  test('restoring a backup file brings the whole box back', () async {
    await srs.updateUserData(reviewed('q1'));
    await srs.updateUserData(reviewed('q2'));
    await srs.flush();
    final backup = File('${tempDir.path}/backup.hive');
    await File(srs.boxPath).copy(backup.path);

    await srs.deleteUserData('q1');
    await srs.updateUserData(reviewed('q3'));
    srs.applyAnswer(stored('q2'), SrsQuality.again);
    await srs.updateUserData(stored('q2'));

    await srs.restoreBoxFile(backup.path);
    expect(srs.getAllUserData().map((d) => d.questionId).toSet(),
        {'q1', 'q2'});
    expect(stored('q2').streak, 3);
  });

  test('custom FSRS weights from settings reach the scheduler', () async {
    final weights = List<double>.of(fsrs.defaultParameters)..[2] = 7.5;
    await settings.setFsrsParameters(weights);
    await settings.setFsrsSettings(
        const FsrsSettings(learningStepsMinutes: []));
    await settings.setSrsAlgorithm(SrsAlgorithm.fsrs);
    final fresh = UserQuestionData(questionId: 'n', lastReviewed: t0);
    srs.applyAnswer(fresh, SrsQuality.good);
    expect(fresh.stability, 7.5);
  });
}
