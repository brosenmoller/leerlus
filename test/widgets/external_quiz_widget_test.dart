import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/answer_configs.dart';
import 'package:leerlus/models/answer_type.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/services/external_score_service.dart';
import 'package:leerlus/widgets/external_quiz_widget.dart';

/// [ExternalQuizWidget] shows what fits the current platform, offers skip or
/// practise-anyway when nothing does, and validates the score it reports.
void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('external_widget_test');
    Hive.init(tempDir.path);
    await ExternalScoreService().init();
  });

  tearDownAll(() async {
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  final scored = <List<int>>[];
  var skips = 0;
  setUp(() {
    scored.clear();
    skips = 0;
  });

  Future<AppLocalizations> pump(
      WidgetTester tester, ExternalConfig config) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: ExternalQuizWidget(
          question: QuestionData(
            id: 'ext',
            questionVariants: const ['Countries'],
            answerType: AnswerType.external,
            externalConfig: config,
          ),
          locked: false,
          onScored: (c, t) => scored.add([c, t]),
          onSkip: () => skips++,
        ),
      ),
    ));
    return AppLocalizations.of(tester.element(find.byType(ExternalQuizWidget)));
  }

  final appOnly = ExternalConfig(
      appInstructions: 'ECG app, level 3', appPlatforms: {'android'});

  testWidgets('a website shows on desktop, an Android-only app does not',
      (tester) async {
    final l10n = await pump(
        tester,
        ExternalConfig(
            url: 'https://example.org',
            appInstructions: 'ECG app',
            appPlatforms: {'android'}));
    expect(find.text(l10n.externalOpenWebsite), findsOneWidget);
    expect(find.text('ECG app'), findsNothing);
    expect(find.text(l10n.externalNotAvailableTitle), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('the app instructions show where the app exists',
      (tester) async {
    final l10n = await pump(tester, appOnly);
    expect(find.text('ECG app, level 3'), findsOneWidget);
    expect(find.text(l10n.externalOpenWebsite), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('incompatible: skip reports a skip and nothing else',
      (tester) async {
    final l10n = await pump(tester, appOnly);
    expect(find.text(l10n.externalNotAvailableTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('externalCorrect')), findsNothing);

    await tester.tap(find.text(l10n.externalSkipForNow));
    await tester.pump();
    expect(skips, 1);
    expect(scored, isEmpty);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('incompatible: practise anyway reveals the app and the score',
      (tester) async {
    final l10n = await pump(tester, appOnly);
    await tester.tap(find.text(l10n.externalPractiseAnyway));
    await tester.pump();
    expect(find.text('ECG app, level 3'), findsOneWidget);
    expect(find.byKey(const ValueKey('externalCorrect')), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('the score is validated, then reported', (tester) async {
    final l10n = await pump(
        tester,
        ExternalConfig(url: 'https://example.org', itemCount: 45));
    // The total is prefilled from the item count.
    expect(find.text('45'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('externalCorrect')), '50');
    await tester.tap(find.text(l10n.externalSubmit));
    await tester.pump();
    expect(find.text(l10n.externalScoreInvalid), findsOneWidget);
    expect(scored, isEmpty);

    await tester.enterText(find.byKey(const ValueKey('externalCorrect')), '38');
    await tester.tap(find.text(l10n.externalSubmit));
    await tester.pump();
    expect(scored, [
      [38, 45]
    ]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
