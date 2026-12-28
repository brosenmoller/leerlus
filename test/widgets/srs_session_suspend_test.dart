import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart' hide Column;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/answer_configs.dart';
import 'package:leerlus/models/effects_level.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/screens/question_display/continue_button.dart';
import 'package:leerlus/screens/question_display/question_display_screen.dart';
import 'package:leerlus/screens/srs_completion_screen.dart';
import 'package:leerlus/screens/srs_session_screen.dart';
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/services/srs_service.dart';
import 'package:leerlus/services/statistics_service.dart';
import 'package:leerlus/services/streak_service.dart';

/// Suspending a card from the session's menu moves on to the next card.
void main() {
  late Directory tempDir;
  late AppDatabase db;
  const ids = ['q1', 'q2', 'q3'];

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('srs_session_suspend');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(UserQuestionDataAdapter());
    }
    await SettingsService().init();
    await StatisticsService().init();
    await StreakService().init();
    await SrsService().init();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    final quizId = await db.insertQuiz(
        const QuizzesCompanion(id: Value('quiz'), title: Value('Quiz')));
    for (final id in ids) {
      await db.insertQuestionIntoQuiz(
        question: QuestionsCompanion(
          id: Value(id),
          questionText: Value(id),
          answerType: const Value('typed'),
          answerConfig: Value(
              jsonEncode(TypedAnswerConfig(acceptedAnswers: ['right']).toJson())),
        ),
        quizId: quizId,
      );
    }
    await QuestionService().init(db);
  });

  setUp(() async {
    final srs = SrsService();
    await Hive.box<UserQuestionData>(SrsService.boxName).clear();
    for (final id in ids) {
      await srs.setQuestionSrs(QuestionService().getQuestion(id)!, true);
    }
    await srs.releaseNewCards(manual: true);
  });

  tearDownAll(() async {
    await db.close();
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  /// Lets Hive's real file writes finish, then draws the result.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  /// Taps in the real zone, so the Hive writes the tap starts can finish
  /// (under fake async they hold the box's lock forever).
  Future<void> tapReal(WidgetTester tester, Finder finder) =>
      tester.runAsync(() => tester.tap(finder));

  Future<void> open(WidgetTester tester, int count) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: SrsSessionScreen(
        sessionTitle: 'S',
        questions: [
          for (final id in ids.take(count)) QuestionService().getQuestion(id)!,
        ],
      ),
    ));
    await settle(tester);
  }

  String shown(WidgetTester tester) => tester
      .widget<QuestionDisplayScreen>(find.byType(QuestionDisplayScreen))
      .question
      .id;

  Future<void> suspend(WidgetTester tester) async {
    await tester.tap(find.byType(PopupMenuButton<void>));
    await settle(tester);
    await tapReal(tester, find.text('Suspend card'));
    await settle(tester);
  }

  Future<void> answerWrong(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField), 'completely different');
    await tester.runAsync(
        () => tester.testTextInput.receiveAction(TextInputAction.done));
    await settle(tester);
  }

  testWidgets('an unanswered card', (tester) async {
    await open(tester, 3);
    final first = shown(tester);
    await suspend(tester);
    expect(tester.takeException(), isNull);
    expect(shown(tester), isNot(first));
    expect(SrsService().getStoredUserData(first)!.suspended, isTrue);
  });

  testWidgets('a card already answered wrong', (tester) async {
    await open(tester, 3);
    final first = shown(tester);
    await answerWrong(tester);
    expect(find.byType(ContinueButton), findsOneWidget);
    await suspend(tester);
    expect(tester.takeException(), isNull);
    expect(shown(tester), isNot(first));
  });

  testWidgets('the next card can be answered after a suspend', (tester) async {
    await open(tester, 3);
    await suspend(tester);
    final second = shown(tester);
    await answerWrong(tester);
    await tapReal(tester, find.byType(ContinueButton));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(shown(tester), isNot(second));
  });

  // The combo meter once threw while its question screen was disposed, which
  // left a dead Scaffold behind for the suspend snackbar to trip over.
  testWidgets('with the combo meter, after an answered card', (tester) async {
    await tester.runAsync(
        () => SettingsService().setEffectsLevel(EffectsLevel.lively));
    addTearDown(() => SettingsService().setEffectsLevel(EffectsLevel.subtle));
    await open(tester, 3);
    await answerWrong(tester);
    await tapReal(tester, find.byType(ContinueButton));
    await settle(tester);
    expect(tester.takeException(), isNull);
    final second = shown(tester);
    await suspend(tester);
    expect(tester.takeException(), isNull);
    expect(shown(tester), isNot(second));
  });

  testWidgets('the last card leaves the screen before the session is saved',
      (tester) async {
    await open(tester, 1);
    await tester.tap(find.byType(PopupMenuButton<void>));
    await settle(tester);
    await tapReal(tester, find.text('Suspend card'));
    // Step through the real writes one event at a time, so the frames while
    // the session is being wrapped up are seen too.
    var sawWrapUp = false;
    for (var i = 0; i < 500; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 1));
      if (find.byType(SrsCompletionScreen).evaluate().isNotEmpty) break;
      if (find.text('Card suspended').evaluate().isEmpty) continue;
      sawWrapUp = true;
      expect(find.byType(QuestionDisplayScreen), findsNothing);
    }
    expect(sawWrapUp, isTrue);
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(SrsCompletionScreen), findsOneWidget);
  });
}
