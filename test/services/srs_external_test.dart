import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/models/answer_configs.dart';
import 'package:leerlus/models/fsrs_settings.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/services/external_score_service.dart';
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/services/review_log_service.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/services/srs_service.dart';

/// External quizzes stay out of the review log and the new-question queue, and
/// never come back within a day.
void main() {
  late Directory tempDir;
  late AppDatabase db;
  final srs = SrsService();
  final settings = SettingsService();

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('srs_external_test');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(UserQuestionDataAdapter());
    }
    await settings.init();
    await srs.init();

    db = AppDatabase.forTesting(NativeDatabase.memory());
    final folderId = await db.insertFolder(
        const FoldersCompanion(id: Value('f'), title: Value('F')));
    final quizId = await db.insertQuiz(QuizzesCompanion(
      id: const Value('quiz'),
      title: const Value('Quiz'),
      folderId: Value(folderId),
    ));
    QuestionsCompanion question(String id, String type, Object config) =>
        QuestionsCompanion(
          id: Value(id),
          questionText: Value(id),
          answerType: Value(type),
          answerConfig: Value(jsonEncode(config)),
        );
    await db.insertQuestionIntoQuiz(
      question: question('ext', 'external',
          ExternalConfig(url: 'https://example.org', itemCount: 45).toJson()),
      quizId: quizId,
    );
    await db.insertQuestionIntoQuiz(
      question: question('card', 'flashcard',
          FlashcardConfig(frontText: 'a', backText: 'b').toJson()),
      quizId: quizId,
    );
    await QuestionService().init(db);
  });

  setUp(() async {
    await Hive.box<UserQuestionData>(SrsService.boxName).clear();
    await Hive.box('settings').clear();
    await ReviewLogService().debugClear();
    await ExternalScoreService().debugClear();
    await settings.setSrsNewCardLimit(10);
  });

  tearDownAll(() async {
    await db.close();
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  test('an external answer is scheduled and scored but not logged', () async {
    final q = QuestionService().getQuestion('ext')!;
    await srs.setQuestionSrs(q, true);

    final quality = await srs.updateAfterExternalAnswer(q, 38, 45);

    expect(quality, SrsQuality.hard); // 84% against SM-2's 95% target
    expect(ReviewLogService().length, 0);
    final score = ExternalScoreService().entriesFor('ext').single;
    expect([score.correct, score.total], [38, 45]);
    expect(srs.getUserData(q).hasProgress, isTrue);
  });

  test('the grade target follows FSRS desired retention', () async {
    expect(srs.externalGradeTarget, ExternalConfig.defaultTarget);
    await settings.setSrsAlgorithm(SrsAlgorithm.fsrs);
    await settings.setFsrsSettings(
        const FsrsSettings(desiredRetention: 0.9));
    expect(srs.externalGradeTarget, 0.9);

    final q = QuestionService().getQuestion('ext')!;
    await srs.setQuestionSrs(q, true);
    expect(await srs.updateAfterExternalAnswer(q, 38, 45), SrsQuality.good);
    expect(srs.getUserData(q).fsrsState, isNotNull);
  });

  test('again still waits at least a day', () async {
    for (final algorithm in SrsAlgorithm.values) {
      await settings.setSrsAlgorithm(algorithm);
      final q = QuestionService().getQuestion('ext')!;
      await srs.setQuestionSrs(q, true);
      final before = DateTime.now();
      expect(await srs.updateAfterExternalAnswer(q, 1, 45), SrsQuality.again);
      expect(
        srs.getUserData(q).nextReview.isBefore(
            before.add(SrsService.externalMinInterval)),
        isFalse,
        reason: algorithm.name,
      );
    }
  });

  test('an external quiz skips the new-question queue', () async {
    final ext = QuestionService().getQuestion('ext')!;
    final card = QuestionService().getQuestion('card')!;
    await srs.setQuestionSrs(ext, true);
    await srs.setQuestionSrs(card, true);

    final box = Hive.box<UserQuestionData>(SrsService.boxName);
    expect(box.get('ext')!.queued, isFalse);
    expect(box.get('card')!.queued, isTrue);
    expect(srs.getUserData(ext).isDue, isTrue);
  });

  test('the forecast includes external quizzes', () async {
    await srs.setQuestionSrs(QuestionService().getQuestion('ext')!, true);
    expect(srs.dueForecast(7).first, 1);
  });

  test('memory statistics leave external quizzes out', () async {
    await srs.setQuestionSrs(QuestionService().getQuestion('ext')!, true);
    await srs.setQuestionSrs(QuestionService().getQuestion('card')!, true);
    expect(srs.getRecallUserData().map((d) => d.questionId), ['card']);
  });
}
