import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/answer_configs.dart';
import 'package:leerlus/models/answer_state.dart';
import 'package:leerlus/models/answer_type.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/services/map_cache.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/widgets/map_region_widget.dart';

/// Tapping regions of a map question: the right region grades correct, a
/// neighbour grades wrong and names what was tapped, the sea is ignored.
///
/// The map is a 100x100 grid: `big` is the square 0..60 with a hole 20..40,
/// which is the region `enclave`.
void main() {
  late Directory tempDir;
  late String mapPath;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('map_region_widget_test');
    Hive.init(tempDir.path);
    await SettingsService().init();
    // Absolute, so it bypasses the content folder.
    mapPath = '${tempDir.path}${Platform.pathSeparator}test.lmap';
    File(mapPath).writeAsBytesSync(gzip.encode(utf8.encode(jsonEncode({
      'v': 1,
      'w': 100,
      'h': 100,
      'regions': [
        {
          'id': 'big',
          'name': 'Big',
          'rings': [
            [0, 0, 60, 0, 60, 60, 0, 60],
            [20, 20, 40, 20, 40, 40, 20, 40],
          ],
        },
        {
          'id': 'enclave',
          'name': 'Enclave',
          'rings': [
            [20, 20, 40, 20, 40, 40, 20, 40],
          ],
        },
      ],
    }))));
  });

  tearDownAll(() async {
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  setUp(() => MapCache().clear());

  QuestionData question(String regionId) => QuestionData(
        id: 'q',
        questionVariants: const ['Enclave'],
        answerType: AnswerType.mapRegion,
        imagePath: mapPath,
        mapRegionConfig: MapRegionConfig(regionId: regionId),
      );

  /// Pumps the widget at 416x416 (a 400x400 map after the 8px padding) and
  /// waits for the map to load. Returns the answers it reported.
  Future<List<bool>> pump(WidgetTester tester, QuestionData q,
      {AnswerState state = AnswerState.unanswered, bool? showBorders}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(416, 424);
    addTearDown(tester.view.reset);
    final answers = <bool>[];
    Widget build(AnswerState s) => MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: MapRegionWidget(
              question: q,
              locked: s != AnswerState.unanswered,
              answerState: s,
              onAnswered: answers.add,
              showBorders: showBorders,
            ),
          ),
        );
    // Load first, for real: file I/O and the parsing isolate never complete
    // under fake async. The widget then gets the cached, completed future.
    await tester.runAsync(() => MapCache().load(mapPath));
    await tester.pumpWidget(build(state));
    // The completed future delivers to the widget in the real zone.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    return answers;
  }

  /// The global position of grid point ([x], [y]) on the 400x400 map.
  Offset at(WidgetTester tester, double x, double y) {
    final box = tester.getRect(find.byType(InteractiveViewer));
    return box.topLeft + Offset(box.width * x / 100, box.height * y / 100);
  }

  testWidgets('the asked region grades correct', (tester) async {
    final answers = await pump(tester, question('enclave'));
    await tester.tapAt(at(tester, 30, 30));
    expect(answers, [true]);
  });

  testWidgets('another region grades wrong', (tester) async {
    final answers = await pump(tester, question('enclave'));
    await tester.tapAt(at(tester, 10, 10));
    expect(answers, [false]);
  });

  testWidgets('a tap far out at sea is not an answer', (tester) async {
    final answers = await pump(tester, question('enclave'));
    await tester.tapAt(at(tester, 90, 90));
    expect(answers, isEmpty);
  });

  testWidgets('a region id missing from the map shows an error',
      (tester) async {
    await pump(tester, question('nowhere'));
    expect(find.textContaining('nowhere'), findsOneWidget);
  });

  group('borders', () {
    testWidgets('practice has a toggle that is remembered', (tester) async {
      // Hive writes do real file I/O, which never completes in fake async.
      await tester.runAsync(() => SettingsService().setPracticeMapBorders(true));
      await pump(tester, question('enclave'));
      expect(find.byTooltip('Hide borders'), findsOneWidget);
      // In the real zone, so the setting write the tap starts completes
      // (later writes to the box queue behind it).
      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('Hide borders'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      expect(find.byTooltip('Show borders'), findsOneWidget);
      expect(SettingsService().practiceMapBorders, isFalse);
      await tester.runAsync(() => SettingsService().setPracticeMapBorders(true));
    });

    testWidgets('SRS decides, without a toggle', (tester) async {
      await pump(tester, question('enclave'), showBorders: false);
      expect(find.byTooltip('Hide borders'), findsNothing);
      expect(find.byTooltip('Show borders'), findsNothing);
    });

    testWidgets('no online toggle for a map without a georeference',
        (tester) async {
      await pump(tester, question('enclave'));
      expect(find.byTooltip('Online map'), findsNothing);
      expect(find.byTooltip('Offline map'), findsNothing);
    });

    testWidgets('a tap still answers with the borders hidden', (tester) async {
      final answers =
          await pump(tester, question('enclave'), showBorders: false);
      await tester.tapAt(at(tester, 30, 30));
      expect(answers, [true]);
    });
  });

  group('a layered map, cities layer', () {
    // States West (0..50) and East (50..100) on the land 0..100 x 0..60
    // (also the context); cities Westtown and Port are small squares on it.
    late String layeredPath;

    setUpAll(() {
      layeredPath = '${tempDir.path}${Platform.pathSeparator}layered.lmap';
      File(layeredPath).writeAsBytesSync(gzip.encode(utf8.encode(jsonEncode({
        'v': 1,
        'w': 100,
        'h': 100,
        'regions': [
          {
            'id': 'west',
            'name': 'West',
            'layer': 'states',
            'rings': [
              [0, 0, 50, 0, 50, 60, 0, 60],
            ],
          },
          {
            'id': 'east',
            'name': 'East',
            'layer': 'states',
            'rings': [
              [50, 0, 100, 0, 100, 60, 50, 60],
            ],
          },
          {
            'id': 'westtown',
            'name': 'Westtown',
            'layer': 'cities',
            'rings': [
              [10, 10, 20, 10, 20, 20, 10, 20],
            ],
          },
          {
            'id': 'port',
            'name': 'Port',
            'layer': 'cities',
            'rings': [
              [80, 10, 90, 10, 90, 20, 80, 20],
            ],
          },
        ],
        'context': [
          [0, 0, 100, 0, 100, 60, 0, 60],
        ],
        'layers': {
          'cities': {'places': false, 'points': true},
        },
      }))));
    });

    QuestionData city(String regionId) => QuestionData(
          id: 'q',
          questionVariants: const ['Port'],
          answerType: AnswerType.mapRegion,
          imagePath: layeredPath,
          mapRegionConfig: MapRegionConfig(regionId: regionId, layer: 'cities'),
        );

    Future<List<bool>> pumpLayered(WidgetTester tester, QuestionData q,
        {bool? showBorders}) async {
      await tester.runAsync(() => MapCache().load(layeredPath));
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(416, 424);
      addTearDown(tester.view.reset);
      final answers = <bool>[];
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: MapRegionWidget(
            question: q,
            locked: false,
            answerState: AnswerState.unanswered,
            onAnswered: answers.add,
            showBorders: showBorders,
          ),
        ),
      ));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      return answers;
    }

    testWidgets('only the question\'s layer answers', (tester) async {
      final answers = await pumpLayered(tester, city('port'));
      await tester.tapAt(at(tester, 85, 15));
      expect(answers, [true]);
    });

    testWidgets('a region of another layer is not an answer', (tester) async {
      final answers = await pumpLayered(tester, city('port'), showBorders: true);
      // Inside the state East, but on no city: with borders shown every
      // answer is in sight, so this tap does nothing.
      await tester.tapAt(at(tester, 70, 40));
      expect(answers, isEmpty);
    });

    testWidgets('borders hidden: a tap on land beside every city is wrong',
        (tester) async {
      final answers =
          await pumpLayered(tester, city('port'), showBorders: false);
      await tester.tapAt(at(tester, 50, 45));
      expect(answers, [false]);
    });

    testWidgets('borders hidden: a tap in the sea is still no answer',
        (tester) async {
      final answers =
          await pumpLayered(tester, city('port'), showBorders: false);
      await tester.tapAt(at(tester, 50, 90));
      expect(answers, isEmpty);
    });

    testWidgets('borders hidden: a tap on a city still answers',
        (tester) async {
      final answers =
          await pumpLayered(tester, city('port'), showBorders: false);
      await tester.tapAt(at(tester, 15, 15));
      expect(answers, [false], reason: 'Westtown, not Port');
    });
  });

  group('the view carries over to the next question on the map', () {
    Matrix4 zoomed(double scale, double dx, double dy) => Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);

    testWidgets('exactly, in a view of the same size', (tester) async {
      await pump(tester, question('enclave'));
      final size = tester.getSize(find.byType(InteractiveViewer));
      await tester.pumpWidget(const SizedBox());

      final view = zoomed(3, -120, -80);
      MapCache().rememberView(mapPath, view, size);
      await pump(tester, question('big'));
      final viewer =
          tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
      expect(viewer.transformationController!.value, view);
      await tester.pumpWidget(const SizedBox());
      expect(MapCache().viewFor(mapPath)!.matrix, view);
    });

    testWidgets('at the same scale on screen, in a view of another size',
        (tester) async {
      // A 100x100 map fits 200x200 at 2 px per unit; zoom 4 is 8 px.
      MapCache().rememberView(mapPath, zoomed(4, -300, -300), const Size(200, 200));
      await pump(tester, question('big'));
      await tester.pump(); // the carried view lands after the first frame
      final size = tester.getSize(find.byType(InteractiveViewer));
      final fit = size.shortestSide / 100;
      final viewer =
          tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
      expect(viewer.transformationController!.value.getMaxScaleOnAxis(),
          closeTo(8 / fit, 1e-9));
    });

    testWidgets('a wrong answer leaves the view where the reveal put it',
        (tester) async {
      await pump(tester, question('enclave'));
      final size = tester.getSize(find.byType(InteractiveViewer));
      await tester.pumpWidget(const SizedBox());
      // Zoomed in on the top left, away from the enclave.
      MapCache().rememberView(mapPath, zoomed(6, 0, 0), size);
      final answers = await pump(tester, question('enclave'));
      // Grid (1.7, 2.5) at zoom 6: inside Big, near its top left corner.
      final box = tester.getRect(find.byType(InteractiveViewer));
      await tester.tapAt(box.topLeft + const Offset(40, 60));
      expect(answers, [false]);
      await tester.pumpAndSettle();
      final viewer =
          tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
      final after = viewer.transformationController!.value.clone();
      expect(after, isNot(zoomed(6, 0, 0)), reason: 'the reveal moved it');
      await tester.pumpWidget(const SizedBox());
      expect(MapCache().viewFor(mapPath)!.matrix, after);
    });

    test('only the last map shown keeps its view', () {
      final view = zoomed(3, -120, -80);
      MapCache().rememberView('a.lmap', view, const Size(200, 200));
      expect(MapCache().viewFor('a.lmap')!.matrix, view);
      expect(MapCache().viewFor('b.lmap'), isNull,
          reason: 'another map starts zoomed out');
      MapCache().rememberView('b.lmap', Matrix4.identity(), const Size(200, 200));
      expect(MapCache().viewFor('a.lmap'), isNull,
          reason: 'back on a after b: zoomed out, not a stale view');
    });
  });

  testWidgets(
      'a session swapping in the next question keeps the view, in the same '
      'frame', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(416, 424);
    addTearDown(tester.view.reset);
    // Like the session screens: a new widget per question, keyed by index.
    // Flutter builds the new one before it disposes the old one.
    Widget session(int index, String regionId) => MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: MapRegionWidget(
              key: ValueKey(index),
              question: question(regionId),
              locked: false,
              answerState: AnswerState.unanswered,
              onAnswered: (_) {},
            ),
          ),
        );
    TransformationController controller() => tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!;

    await tester.runAsync(() => MapCache().load(mapPath));
    await tester.pumpWidget(session(0, 'enclave'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();

    final view = Matrix4.identity()
      ..translateByDouble(-150, -90, 0, 1)
      ..scaleByDouble(2.5, 2.5, 1, 1);
    controller().value = view; // the user pans and zooms
    await tester.pump();

    // One frame: the next question is on screen with the map drawn (no
    // loading frame) and the very same view.
    await tester.pumpWidget(session(1, 'big'));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(controller().value, view);

    // And the question after that too.
    await tester.pumpWidget(session(2, 'enclave'));
    expect(controller().value, view);
  });
}
