import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/models/answer_type.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/services/srs_service.dart';

/// [SrsService.releaseNewCards]: at most `limit` cards per day and `limit`
/// active never-studied cards; a manual release adds a batch.
void main() {
  late Directory tempDir;
  late AppDatabase db;
  final srs = SrsService();
  final settings = SettingsService();

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('srs_new_queue_test');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(UserQuestionDataAdapter());
    }
    await settings.init();
    await srs.init();
    // The queue skips entries whose question does not exist.
    db = AppDatabase.forTesting(NativeDatabase.memory());
    final quizId = await db.insertQuiz(const QuizzesCompanion(
      id: Value('quiz'),
      title: Value('Quiz'),
    ));
    for (final id in [
      for (var i = 0; i < 50; i++) 'q$i',
      for (var i = 0; i < 6; i++) 'a$i',
      for (var i = 0; i < 20; i++) 'b$i',
    ]) {
      await db.insertQuestionIntoQuiz(
        question: QuestionsCompanion(
          id: Value(id),
          questionText: Value(id),
          answerType: const Value('flashcard'),
          answerConfig: const Value('{"frontText":"f","backText":"b"}'),
        ),
        quizId: quizId,
      );
    }
    await QuestionService().init(db);
  });

  setUp(() async {
    await Hive.box<UserQuestionData>(SrsService.boxName).clear();
    await Hive.box('settings').clear();
    await settings.setSrsNewCardLimit(10);
  });

  tearDownAll(() async {
    await db.close();
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  QuestionData question(String id) => QuestionData(
        id: id,
        questionVariants: const ['q'],
        answerType: AnswerType.flashcard,
      );

  UserQuestionData stored(String id) =>
      Hive.box<UserQuestionData>(SrsService.boxName).get(id)!;

  List<UserQuestionData> all() =>
      Hive.box<UserQuestionData>(SrsService.boxName).values.toList();

  int activeNew() => all()
      .where((d) => d.spacedRepetitionEnabled && !d.queued && !d.hasProgress)
      .length;

  /// Enrolls like the quiz tile: [SrsService.setQuestionSrs] per question, then
  /// one release.
  Future<void> enroll(int count, {String prefix = 'q'}) async {
    for (var i = 0; i < count; i++) {
      await srs.setQuestionSrs(question('$prefix$i'), true);
    }
    await srs.releaseNewCards();
  }

  /// Moves the stored release day to yesterday.
  Future<void> nextDay() async {
    final y = DateTime.now().subtract(const Duration(days: 1));
    await Hive.box('settings').put('srs_new_release_day',
        '${y.year.toString().padLeft(4, '0')}-${y.month.toString().padLeft(2, '0')}-${y.day.toString().padLeft(2, '0')}');
  }

  Future<void> study(int count) async {
    final active = all()
        .where((d) => d.spacedRepetitionEnabled && !d.queued && !d.hasProgress)
        .take(count)
        .toList();
    for (final d in active) {
      await srs.updateAfterAnswer(question(d.questionId), SrsQuality.good);
    }
  }

  test('enrolling a large quiz only lets the limit into rotation', () async {
    await enroll(50);
    expect(activeNew(), 10);
    expect(srs.queuedCount, 40);
    expect(all().where((d) => d.queued).any((d) => d.isDue), isFalse);
  });

  test('a second top-up on the same day releases nothing', () async {
    await enroll(50);
    expect(await srs.releaseNewCards(), 0);
    expect(srs.queuedCount, 40);
  });

  test('studied cards are only replaced on the next day', () async {
    await enroll(50);
    await study(4);
    expect(await srs.releaseNewCards(), 0, reason: 'daily budget spent');

    await nextDay();
    expect(await srs.releaseNewCards(), 4, reason: 'fills up to the limit');
    expect(activeNew(), 10);
  });

  test('unstudied cards block the next day\'s top-up', () async {
    await enroll(50);
    await nextDay();
    expect(await srs.releaseNewCards(), 0);
    expect(srs.queuedCount, 40);
  });

  test('cards enrolled later the same day use the remaining budget', () async {
    await enroll(6, prefix: 'a');
    expect(activeNew(), 6);
    await study(6);
    await enroll(20, prefix: 'b');
    expect(activeNew(), 4, reason: '6 of today\'s 10 already released');
    expect(srs.queuedCount, 16);
  });

  test('manual release adds a batch regardless of the budget', () async {
    await enroll(50);
    expect(await srs.releaseNewCards(manual: true), 10);
    expect(activeNew(), 20);
    expect(srs.queuedCount, 30);
    expect(settings.newCardsReleasedToday, 10,
        reason: 'manual releases do not count against the day');
  });

  test('released cards are due immediately', () async {
    await enroll(12);
    final released = all().where((d) => !d.queued);
    expect(released.length, 10);
    // nextReview is "now", so it is due once the clock moves on.
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(released.every((d) => d.isDue), isTrue);
  });

  test('turning the limit off releases the whole queue and stops queueing',
      () async {
    await enroll(30);
    await settings.setNewCardLimitEnabled(false);
    expect(await srs.releaseNewCards(), 20);
    expect(srs.queuedCount, 0);

    await enroll(5, prefix: 'b');
    expect(srs.queuedCount, 0);
  });

  test('re-enrolling a studied card never queues it', () async {
    await enroll(15);
    await study(1);
    final studied = all().firstWhere((d) => d.hasProgress).questionId;
    await srs.setQuestionSrs(question(studied), false);
    await srs.setQuestionSrs(question(studied), true);
    expect(stored(studied).queued, isFalse);
  });

  test('disabling a queued card clears its queued flag', () async {
    await enroll(15);
    final queuedId = all().firstWhere((d) => d.queued).questionId;
    await srs.setQuestionSrs(question(queuedId), false);
    expect(stored(queuedId).queued, isFalse);
    expect(srs.queuedCount, 4);
  });

  test('entries of deleted questions are not counted or released', () async {
    await settings.setSrsNewCardLimit(1);
    UserQuestionData leftover(String id, {required bool queued}) =>
        UserQuestionData(
          questionId: id,
          spacedRepetitionEnabled: true,
          enrollmentChangedAt: DateTime(2026),
          queued: queued,
        );
    await srs.upsertUserData(leftover('gone1', queued: true));
    await srs.upsertUserData(leftover('gone2', queued: false));
    expect(srs.queuedCount, 0);

    await srs.setQuestionSrs(question('q0'), true);
    expect(srs.queuedCount, 1);
    expect(await srs.releaseNewCards(), 1);
    expect(stored('q0').queued, isFalse);
    expect(stored('gone1').queued, isTrue);
  });

  group('sync merge', () {
    final t0 = DateTime(2026, 6, 1, 12);

    UserQuestionData entry({required bool queued}) => UserQuestionData(
          questionId: 'm1',
          spacedRepetitionEnabled: true,
          enrollmentChangedAt: t0,
          lastReviewed: t0,
          nextReview: t0,
          queued: queued,
        );

    test('a release on the peer wins', () async {
      await srs.upsertUserData(entry(queued: true));
      expect(await srs.upsertUserData(entry(queued: false)), isTrue);
      expect(stored('m1').queued, isFalse);
    });

    test('a queued peer does not re-queue a released card', () async {
      await srs.upsertUserData(entry(queued: false));
      expect(await srs.upsertUserData(entry(queued: true)), isFalse);
      expect(stored('m1').queued, isFalse);
    });

    test('progress from the peer releases the card', () async {
      await srs.upsertUserData(entry(queued: true));
      final studied = entry(queued: true)
        ..streak = 1
        ..intervalSeconds = 600
        ..lastReviewed = t0.add(const Duration(hours: 1));
      await srs.upsertUserData(studied);
      expect(stored('m1').queued, isFalse);
      expect(stored('m1').streak, 1);
    });
  });
}
