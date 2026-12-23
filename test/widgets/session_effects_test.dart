import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/effects_level.dart';
import 'package:leerlus/models/session_tracker.dart';
import 'package:leerlus/screens/question_display/combo_meter.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/widgets/effects/lightning_overlay.dart';
import 'package:leerlus/widgets/effects/session_effects_layer.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('session_effects_test');
    Hive.init(tempDir.path);
    await SettingsService().init();
  });

  tearDownAll(() async {
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  Widget app(Widget child) => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: child,
      );

  group('ComboMeter', () {
    testWidgets('hidden below three, shown from three', (tester) async {
      await tester.pumpWidget(app(const Scaffold(body: ComboMeter(combo: 2))));
      expect(find.text('x2'), findsNothing);
      await tester.pumpWidget(app(const Scaffold(body: ComboMeter(combo: 3))));
      await tester.pumpAndSettle();
      expect(find.text('x3'), findsOneWidget);
    });

    testWidgets('a broken combo shakes away', (tester) async {
      await tester.pumpWidget(app(const Scaffold(body: ComboMeter(combo: 8))));
      await tester.pumpWidget(app(const Scaffold(body: ComboMeter(combo: 0))));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('x8'), findsOneWidget);
      await tester.pumpAndSettle();
      final opacity = tester.widget<Opacity>(find.ancestor(
          of: find.text('x8'), matching: find.byType(Opacity)).first);
      expect(opacity.opacity, 0);
    });
  });

  group('SessionEffectsLayer', () {
    final key = GlobalKey<SessionEffectsLayerState>();
    const milestone = AnswerFeedback(
        combo: 10,
        answered: 10,
        lightning: true,
        encouragement: EncouragementKind.combo);

    Future<void> pump(WidgetTester tester) => tester.pumpWidget(app(
        SessionEffectsLayer(key: key, child: const Scaffold(body: SizedBox()))));

    Finder lightning() => find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is LightningPainter);

    testWidgets('Full plays the lightning and a message', (tester) async {
      await tester.runAsync(
          () => SettingsService().setEffectsLevel(EffectsLevel.full));
      await pump(tester);
      key.currentState!.celebrate(milestone);
      // A ticker starts counting on the first frame after it is started.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(lightning(), findsOneWidget);
      expect(find.textContaining('10'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(lightning(), findsNothing);
      expect(find.textContaining('10'), findsNothing);
    });

    testWidgets('Lively plays neither', (tester) async {
      await tester.runAsync(
          () => SettingsService().setEffectsLevel(EffectsLevel.lively));
      await pump(tester);
      key.currentState!.celebrate(milestone);
      await tester.pump(const Duration(milliseconds: 300));
      expect(lightning(), findsNothing);
      expect(find.textContaining('10'), findsNothing);
    });

    testWidgets('reduced motion holds Full back', (tester) async {
      await tester.runAsync(
          () => SettingsService().setEffectsLevel(EffectsLevel.full));
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await pump(tester);
      key.currentState!.celebrate(milestone);
      await tester.pump(const Duration(milliseconds: 300));
      expect(lightning(), findsNothing);
    });
  });

  test('the lightning bolt runs between its end points', () {
    final points = LightningPainter.bolt(
        const Offset(10, 0), const Offset(30, 200), Random(3));
    expect(points.first, const Offset(10, 0));
    expect(points.last, const Offset(30, 200));
    expect(points.length, 65); // 2^6 segments
    expect(LightningPainter.intensity(0), 0);
    expect(LightningPainter.intensity(1), closeTo(0, 1e-9));
  });
}
