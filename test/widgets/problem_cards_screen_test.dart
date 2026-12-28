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
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/screens/srs_overview/problem_cards_screen.dart';
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/services/srs_service.dart';

/// The selection mode and card menu of the problem cards screen. Two leeches and two suspended cards.
void main() {
  late Directory tempDir;
  late AppDatabase db;
  const leeches = ['leech one', 'leech two'];
  const suspended = ['parked one', 'parked two'];

  Box<UserQuestionData> box() => Hive.box<UserQuestionData>(SrsService.boxName);
  bool isSuspended(String id) => box().get(id)!.suspended;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('problem_cards_screen');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(UserQuestionDataAdapter());
    }
    await SettingsService().init();
    await SrsService().init();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    final quizId = await db.insertQuiz(
        const QuizzesCompanion(id: Value('quiz'), title: Value('Quiz')));
    for (final id in [...leeches, ...suspended]) {
      await db.insertQuestionIntoQuiz(
        question: QuestionsCompanion(
          id: Value(id),
          questionText: Value(id),
          answerType: const Value('typed'),
          answerConfig: Value(
              jsonEncode(TypedAnswerConfig(acceptedAnswers: ['a']).toJson())),
        ),
        quizId: quizId,
      );
    }
    await QuestionService().init(db);
  });

  setUp(() async {
    await box().clear();
    for (final id in [...leeches, ...suspended]) {
      await box().put(
        id,
        UserQuestionData(
          questionId: id,
          spacedRepetitionEnabled: true,
          lapses: leeches.contains(id) ? 20 : 0,
          suspended: suspended.contains(id),
        ),
      );
    }
  });

  tearDownAll(() async {
    await db.close();
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  /// Lets Hive's real file writes finish, then draws the result.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  /// Taps in the real zone, so the Hive writes the tap starts can finish.
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.runAsync(() => tester.tap(finder));
    await settle(tester);
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: ProblemCardsScreen(db: db),
    ));
    await settle(tester);
  }

  /// Opens the three dots menu inside [parent] and picks [label].
  Future<void> pickFromMenu(
      WidgetTester tester, Finder parent, String label) async {
    await tap(tester,
        find.descendant(of: parent, matching: find.byIcon(Icons.more_vert)));
    await tap(tester, find.text(label));
  }

  testWidgets('"Select all" during a search covers only the matches',
      (tester) async {
    await open(tester);
    await tap(tester, find.byIcon(Icons.search));
    await tester.enterText(find.byType(TextField), 'one');
    await settle(tester);
    await tester.longPress(find.widgetWithText(ListTile, 'leech one'));
    await settle(tester);
    await tap(tester, find.byIcon(Icons.select_all));
    expect(find.text('2 selected'), findsOneWidget);
    await pickFromMenu(tester, find.byType(AppBar), 'Unsuspend');
    expect(isSuspended('parked one'), isFalse);
    expect(isSuspended('parked two'), isTrue);
  });

  testWidgets('bulk suspend touches only unsuspended cards and can be undone',
      (tester) async {
    await open(tester);
    await tester.longPress(find.text('leech one'));
    await settle(tester);
    expect(find.text('1 selected'), findsOneWidget);
    await tap(tester, find.text('parked one'));
    expect(find.text('2 selected'), findsOneWidget);

    await pickFromMenu(tester, find.byType(AppBar), 'Suspend');
    expect(isSuspended('leech one'), isTrue);
    expect(isSuspended('leech two'), isFalse);
    expect(find.byType(Checkbox), findsNothing);

    await tap(tester, find.text('Undo'));
    expect(isSuspended('leech one'), isFalse);
    expect(isSuspended('parked one'), isTrue);
  });

  // Last: the question is gone from the shared database afterwards.
  testWidgets('a card menu can delete the question, after asking',
      (tester) async {
    await open(tester);
    final tile = find.widgetWithText(ListTile, 'parked two');
    await pickFromMenu(tester, tile, 'Delete');
    await tap(tester, find.text('Cancel'));
    expect(tile, findsOneWidget);

    await pickFromMenu(tester, tile, 'Delete');
    await tap(tester, find.widgetWithText(FilledButton, 'Delete'));
    expect(tile, findsNothing);
    expect(box().get('parked two'), isNull);
    expect(QuestionService().getQuestion('parked two'), isNull);
  });
}
