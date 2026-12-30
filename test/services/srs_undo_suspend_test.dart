import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/models/answer_configs.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/screens/srs_overview/srs_overview_data.dart';
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/services/review_log_service.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/services/srs_service.dart';

void main() {
  late Directory tempDir;
  late AppDatabase db;
  final srs = SrsService();
  final settings = SettingsService();
  final log = ReviewLogService();

  const ids = ['c1', 'c2', 'c3', 'c4', 'c5', 'c6'];

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('srs_undo_suspend_test');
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
    for (final id in ids) {
      await db.insertQuestionIntoQuiz(
        question: QuestionsCompanion(
          id: Value(id),
          questionText: Value(id),
          answerType: const Value('flashcard'),
          answerConfig: Value(jsonEncode(
              FlashcardConfig(frontText: id, backText: 'b').toJson())),
        ),
        quizId: quizId,
      );
    }
    await QuestionService().init(db);
  });

  setUp(() async {
    await Hive.box<UserQuestionData>(SrsService.boxName).clear();
    await Hive.box('settings').clear();
    await log.debugClear();
    await settings.setSrsNewCardLimit(10);
  });

  tearDownAll(() async {
    await db.close();
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  Box<UserQuestionData> box() => Hive.box<UserQuestionData>(SrsService.boxName);

  Future<UserQuestionData> enroll(String id) async {
    await srs.setQuestionSrs(QuestionService().getQuestion(id)!, true);
    await srs.releaseNewCards(manual: true);
    return box().get(id)!;
  }

  group('undo', () {
    test('restores the card exactly and removes the log entry', () async {
      await enroll('c1');
      final q = QuestionService().getQuestion('c1')!;
      await srs.updateAfterAnswer(q, SrsQuality.good);
      final before = box().get('c1')!.copy();
      final headsBefore = log.heads;
      final lengthBefore = log.length;

      final step = await srs.updateAfterAnswer(q, SrsQuality.again);
      expect(box().get('c1')!.lapses, 1);
      expect(log.length, lengthBefore + 1);

      await srs.undo(step);
      final after = box().get('c1')!;
      expect(after.toString(), before.toString());
      expect(after.lastReviewed, before.lastReviewed);
      expect(after.easeFactor, before.easeFactor);
      expect(after.lapses, 0);
      expect(log.length, lengthBefore);

      // The head is not rewound, so the next answer gets a fresh seq.
      final origin = headsBefore.keys.single;
      expect(log.heads[origin], headsBefore[origin]! + 1);
      await srs.updateAfterAnswer(q, SrsQuality.good);
      expect(log.heads[origin], headsBefore[origin]! + 2);
    });

    test('of a card without stored data removes it again', () async {
      final q = QuestionService().getQuestion('c2')!;
      final step = await srs.updateAfterAnswer(q, SrsQuality.good);
      expect(box().get('c2'), isNotNull);
      await srs.undo(step);
      expect(box().get('c2'), isNull);
      expect(log.length, 0);
    });
  });

  group('lapses and leeches', () {
    test('only Again on a card in review counts as a lapse', () async {
      await enroll('c1');
      final q = QuestionService().getQuestion('c1')!;
      await srs.updateAfterAnswer(q, SrsQuality.again); // still learning
      expect(box().get('c1')!.lapses, 0);
      await srs.updateAfterAnswer(q, SrsQuality.good); // graduates
      await srs.updateAfterAnswer(q, SrsQuality.again); // lapse
      expect(box().get('c1')!.lapses, 1);
    });

    test('leeches follow the threshold, 0 turns them off', () async {
      final d = await enroll('c1');
      d.lapses = 3;
      await box().put('c1', d);
      await settings.setLeechThreshold(3);
      expect(srs.leeches().map((e) => e.questionId), ['c1']);
      await settings.setLeechThreshold(4);
      expect(srs.leeches(), isEmpty);
      await settings.setLeechThreshold(0);
      expect(srs.leeches(), isEmpty);
    });

    test('a bulk reset can be taken back, keeping newer lapses', () async {
      final d = await enroll('c1');
      d.lapses = 3;
      await box().put('c1', d);
      await enroll('c2');

      final cleared = await srs.resetLapsesAll(['c1', 'c2', 'missing']);
      expect(cleared, {'c1': 3});
      expect(box().get('c1')!.lapses, 0);

      final again = box().get('c1')!..lapses = 1;
      await box().put('c1', again);
      await srs.restoreLapses(cleared);
      expect(box().get('c1')!.lapses, 4);
      expect(box().get('c2')!.lapses, 0);
    });
  });

  group('suspend', () {
    test('a suspended card is not due and keeps its schedule', () async {
      final d = await enroll('c1');
      final next = DateTime.now().subtract(const Duration(hours: 1));
      d.nextReview = next;
      await box().put('c1', d);
      expect(box().get('c1')!.isDue, isTrue);
      await srs.setSuspended('c1', true);
      expect(box().get('c1')!.isDue, isFalse);
      expect(srs.suspendedCards().map((e) => e.questionId), ['c1']);
      await srs.setSuspended('c1', false);
      expect(box().get('c1')!.nextReview, next);
      expect(srs.suspendedCards(), isEmpty);
    });

    test('in bulk keeps every schedule and notifies once', () async {
      final next = DateTime(2026, 1, 1);
      for (final id in ['c1', 'c2']) {
        final d = await enroll(id);
        d.nextReview = next;
        await box().put(id, d);
      }
      final revision = srs.enrollmentRevision.value;
      await srs.setSuspendedAll(['c1', 'c2'], true);
      expect(srs.enrollmentRevision.value, revision + 1);
      expect(srs.suspendedCards().length, 2);
      await srs.setSuspendedAll(['c1', 'c2'], false);
      expect(srs.suspendedCards(), isEmpty);
      expect(box().get('c1')!.nextReview, next);
      expect(box().get('c2')!.nextReview, next);
    });

    test('a suspended queued card is not released', () async {
      await srs.setQuestionSrs(QuestionService().getQuestion('c1')!, true);
      await srs.setSuspended('c1', true);
      expect(srs.queuedCount, 0);
      await srs.releaseNewCards(manual: true);
      expect(box().get('c1')!.queued, isTrue);
    });

    test('merge is last-write-wins by the suspend timestamp', () async {
      final t0 = DateTime(2026, 1, 1);
      UserQuestionData entry(bool suspended, DateTime? at) => UserQuestionData(
            questionId: 'c1',
            spacedRepetitionEnabled: true,
            enrollmentChangedAt: t0,
            lastReviewed: t0,
            nextReview: t0,
            suspended: suspended,
            suspendedChangedAt: at,
          );

      await box().put('c1', entry(true, DateTime(2026, 1, 3)));
      expect(await srs.upsertUserData(entry(false, DateTime(2026, 1, 2))),
          isFalse);
      expect(box().get('c1')!.suspended, isTrue);

      expect(await srs.upsertUserData(entry(false, DateTime(2026, 1, 4))),
          isTrue);
      expect(box().get('c1')!.suspended, isFalse);

      // An unstamped entry does not override a stamped one.
      await box().put('c1', entry(true, DateTime(2026, 1, 3)));
      await srs.upsertUserData(entry(false, null));
      expect(box().get('c1')!.suspended, isTrue);
    });

    test('lapses follow the winning schedule', () async {
      final t0 = DateTime(2026, 1, 1);
      await box().put(
          'c1',
          UserQuestionData(
            questionId: 'c1',
            streak: 2,
            intervalSeconds: 86400,
            lapses: 1,
            lastReviewed: t0,
          ));
      await srs.upsertUserData(UserQuestionData(
        questionId: 'c1',
        streak: 3,
        intervalSeconds: 3 * 86400,
        lapses: 4,
        lastReviewed: t0.add(const Duration(days: 1)),
      ));
      expect(box().get('c1')!.lapses, 4);
    });
  });

  test('the overview leaves suspended cards out of next and queued', () async {
    Future<void> put(String id, DateTime next,
            {bool queued = false, bool suspended = false}) =>
        box().put(
            id,
            UserQuestionData(
              questionId: id,
              spacedRepetitionEnabled: true,
              queued: queued,
              suspended: suspended,
              nextReview: next,
            ));
    final past = DateTime.now().subtract(const Duration(hours: 1));
    final tomorrow = DateTime.now().add(const Duration(days: 1));

    await put('c1', past, suspended: true);
    await put('c2', past, queued: true, suspended: true);
    var entry = computeSrsEntries(QuestionService(), srs).single;
    expect(entry.dueQuestions, isEmpty);
    expect(entry.nextUpcoming, isNull);
    expect(entry.queuedCount, 0);

    await put('c3', tomorrow);
    entry = computeSrsEntries(QuestionService(), srs).single;
    expect(entry.dueQuestions, isEmpty);
    expect(entry.nextUpcoming, tomorrow);
  });

  test('dueForecast buckets by local day and skips queued and suspended',
      () async {
    final now = DateTime(2026, 6, 10, 12);
    Future<void> put(String id, DateTime next,
        {bool queued = false, bool suspended = false}) {
      return box().put(
          id,
          UserQuestionData(
            questionId: id,
            spacedRepetitionEnabled: true,
            queued: queued,
            suspended: suspended,
            nextReview: next,
          ));
    }

    await put('c1', DateTime(2026, 6, 1)); // overdue: today
    await put('c2', DateTime(2026, 6, 10, 23)); // later today
    await put('c3', DateTime(2026, 6, 11, 8)); // tomorrow
    await put('c4', DateTime(2026, 7, 30)); // past the window
    await put('c5', DateTime(2026, 6, 11), queued: true);
    await put('c6', DateTime(2026, 6, 11), suspended: true);
    await box().put(
        'gone',
        UserQuestionData(
            questionId: 'gone',
            spacedRepetitionEnabled: true,
            nextReview: DateTime(2026, 6, 10)));

    final forecast = srs.dueForecast(30, now: now);
    expect(forecast.length, 30);
    expect(forecast[0], 2);
    expect(forecast[1], 1);
    expect(forecast.skip(2).every((c) => c == 0), isTrue);
  });
}
