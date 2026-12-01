import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/screens/question_display/explanation_overlay.dart';
import 'package:leerlus/services/settings_service.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('explanation_overlay_test');
    Hive.init(tempDir.path);
    await SettingsService().init();
  });

  tearDownAll(() async {
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  const markdown = '### Incorrect Answers\n\n* ***Beta blockers*** first line';

  Future<void> pumpOverlay(WidgetTester tester, {required bool enabled}) {
    return tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ExplanationOverlay(
          explanation: markdown,
          enabled: enabled,
          child: const Scaffold(body: Center(child: Text('question'))),
        ),
      ),
    );
  }

  testWidgets('no tab until the explanation is enabled', (tester) async {
    await pumpOverlay(tester, enabled: false);
    expect(find.byIcon(Icons.question_mark), findsNothing);

    await pumpOverlay(tester, enabled: true);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.question_mark), findsOneWidget);
    expect(find.text('Explanation'), findsNothing);
  });

  testWidgets('tab opens the rendered Markdown, X closes it', (tester) async {
    await pumpOverlay(tester, enabled: true);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.question_mark));
    await tester.pumpAndSettle();
    expect(find.text('Explanation'), findsOneWidget);
    // Rendered, not raw: the heading text appears without its ### marker.
    expect(find.textContaining('Incorrect Answers'), findsOneWidget);
    expect(find.textContaining('###'), findsNothing);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('Explanation'), findsNothing);
  });

  testWidgets('swipe left opens, back closes before leaving', (tester) async {
    await pumpOverlay(tester, enabled: true);
    await tester.pumpAndSettle();

    await tester.fling(find.text('question'), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Explanation'), findsOneWidget);

    final popped = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(popped, isTrue);
    expect(find.text('Explanation'), findsNothing);
    expect(find.text('question'), findsOneWidget);
  });

  testWidgets('a mouse drag does not open it (it selects text)',
      (tester) async {
    await pumpOverlay(tester, enabled: true);
    await tester.pumpAndSettle();

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('question')),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(-400, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('Explanation'), findsNothing);
  });
}
