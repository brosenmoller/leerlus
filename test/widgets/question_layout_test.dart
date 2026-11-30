import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/screens/question_display/question_layout.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/widgets/auto_scale_text.dart';
import 'package:leerlus/widgets/question_media.dart';

void main() {
  late Directory tempDir;
  late String imagePath;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('question_layout_test');
    Hive.init(tempDir.path);
    await SettingsService().init();
    // Absolute, so it bypasses the content folder. It never loads under fake
    // async, which is fine: only the layout is under test.
    imagePath = '${tempDir.path}${Platform.pathSeparator}photo.png';
  });

  tearDownAll(() async {
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  final longQuestion = 'Which structure is indicated by the arrow? ' * 30;

  Future<void> pumpLayout(
    WidgetTester tester,
    Size size, {
    int options = 6,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: LayoutBuilder(
            builder: (context, constraints) => QuestionLayout(
              header: Padding(
                key: const Key('header'),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: constraints.maxHeight * 0.4,
                  ),
                  child: AutoScaleText(text: longQuestion, expand: false),
                ),
              ),
              body: Column(
                key: const Key('body'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < options; i++)
                    const SizedBox(height: 60, child: Text('option')),
                ],
              ),
              mediaPath: imagePath,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('narrow: long text gives way so the image keeps its floor', (
    tester,
  ) async {
    await pumpLayout(tester, const Size(400, 800));

    final media = tester.getRect(find.byType(QuestionMedia));
    final header = tester.getRect(find.byKey(const Key('header')));
    final body = tester.getRect(find.byKey(const Key('body')));

    expect(media.height, greaterThanOrEqualTo(kMinQuestionImageHeight));
    expect(media.top, greaterThanOrEqualTo(header.bottom));
    expect(media.bottom, lessThanOrEqualTo(body.top));
    // Squeezed to the floor, so the zoom hint shows.
    expect(find.byIcon(Icons.zoom_in), findsOneWidget);
  });

  testWidgets('wide window: image stays between text and options', (
    tester,
  ) async {
    await pumpLayout(tester, const Size(1200, 700));

    final media = tester.getRect(find.byType(QuestionMedia));
    final header = tester.getRect(find.byKey(const Key('header')));
    final body = tester.getRect(find.byKey(const Key('body')));

    expect(media.top, greaterThanOrEqualTo(header.bottom));
    expect(media.bottom, lessThanOrEqualTo(body.top));
  });

  testWidgets('tapping the image opens the viewer, back closes it', (
    tester,
  ) async {
    await pumpLayout(tester, const Size(400, 800));

    await tester.tap(find.byType(QuestionMedia));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Close image'), findsOneWidget);

    final popped = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(popped, isTrue);
    expect(find.byTooltip('Close image'), findsNothing);
    expect(find.byType(QuestionMedia), findsOneWidget);
  });
}
