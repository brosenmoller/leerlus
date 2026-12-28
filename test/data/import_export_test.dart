import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/models/answer_configs.dart';

/// Round-trip tests for `exportToJsonMap` / `importFromJson`.
///
///  - Every answer type must survive the trip. `set` and `sorting` used to be
///    dropped by both switches: the config was never written on export and was
///    replaced by `{}` on import, so the questions came back unanswerable.
///  - `updateExisting` is how a corrected pack is delivered: ids stay the same
///    (so SRS history keyed by question id survives) while the content is
///    overwritten, and the counts distinguish inserts from updates.
void main() {
  late AppDatabase source;
  late AppDatabase target;

  // Two independent in-memory databases (an "export from" and an "import into")
  // are the point here, so the multiple-instance warning is just noise.
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() {
    source = AppDatabase.forTesting(NativeDatabase.memory());
    target = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await source.close();
    await target.close();
  });

  QuestionsCompanion question(
    String id,
    String text,
    String answerType,
    Map<String, dynamic> config,
  ) =>
      QuestionsCompanion(
        id: Value(id),
        questionText: Value(text),
        answerType: Value(answerType),
        answerConfig: Value(jsonEncode(config)),
      );

  Future<String> seedQuiz(AppDatabase db, {String id = 'quiz-1'}) async {
    final folderId = await db.insertFolder(
        const FoldersCompanion(id: Value('folder-1'), title: Value('F')));
    return db.insertQuiz(QuizzesCompanion(
      id: Value(id),
      title: const Value('Quiz'),
      folderId: Value(folderId),
    ));
  }

  group('answer config round trip', () {
    test('set and sorting configs survive export → import', () async {
      final quizId = await seedQuiz(source);
      final setConfig = SetConfig(
        answers: ['heart', 'lung'],
        alternatives: [
          ['cor'],
          [],
        ],
      );
      final sortingConfig = SortingConfig(
        items: ['first', 'second', 'third'],
        showPreFilled: false,
      );
      await source.insertQuestionIntoQuiz(
        question: question('q-set', 'Name them', 'set', setConfig.toJson()),
        quizId: quizId,
      );
      await source.insertQuestionIntoQuiz(
        question:
            question('q-sort', 'Order them', 'sorting', sortingConfig.toJson()),
        quizId: quizId,
      );

      final exported = await source.exportToJsonMap();

      // The configs must actually be in the export — losing them there is
      // unrecoverable no matter what the importer does.
      final exportedQuestions =
          (exported['questions'] as List).cast<Map<String, dynamic>>();
      expect(
        exportedQuestions.firstWhere((q) => q['id'] == 'q-set')['setConfig'],
        isNotNull,
      );
      expect(
        exportedQuestions
            .firstWhere((q) => q['id'] == 'q-sort')['sortingConfig'],
        isNotNull,
      );

      await target.importFromJson(exported);

      final importedSet = SetConfig.fromJson(jsonDecode(
          (await target.getQuestionById('q-set'))!.answerConfig)
          as Map<String, dynamic>);
      expect(importedSet.answers, ['heart', 'lung']);
      expect(importedSet.alternatives.first, ['cor']);

      final importedSorting = SortingConfig.fromJson(jsonDecode(
          (await target.getQuestionById('q-sort'))!.answerConfig)
          as Map<String, dynamic>);
      expect(importedSorting.items, ['first', 'second', 'third']);
      expect(importedSorting.showPreFilled, isFalse);
    });

    test('multiple choice still round trips', () async {
      final quizId = await seedQuiz(source);
      await source.insertQuestionIntoQuiz(
        question: question(
          'q-mc',
          'Pick one',
          'multipleChoice',
          MultipleChoiceConfig(options: ['a', 'b'], correctIndices: [1])
              .toJson(),
        ),
        quizId: quizId,
      );

      await target.importFromJson(await source.exportToJsonMap());

      final config = MultipleChoiceConfig.fromJson(jsonDecode(
          (await target.getQuestionById('q-mc'))!.answerConfig)
          as Map<String, dynamic>);
      expect(config.options, ['a', 'b']);
      expect(config.correctIndices, [1]);
    });

    test('external quiz config round trips', () async {
      final quizId = await seedQuiz(source);
      await source.insertQuestionIntoQuiz(
        question: question(
          'q-ext',
          'Countries of Africa',
          'external',
          ExternalConfig(
            url: 'https://example.org/africa',
            appInstructions: 'Map app, Africa level',
            appPlatforms: {'android'},
            itemCount: 54,
          ).toJson(),
        ),
        quizId: quizId,
      );

      final exported = await source.exportToJsonMap();
      expect(
        (exported['questions'] as List)
            .cast<Map<String, dynamic>>()
            .single['externalConfig'],
        isNotNull,
      );
      await target.importFromJson(exported);

      final config = ExternalConfig.fromJson(jsonDecode(
          (await target.getQuestionById('q-ext'))!.answerConfig)
          as Map<String, dynamic>);
      expect(config.url, 'https://example.org/africa');
      expect(config.appInstructions, 'Map app, Africa level');
      expect(config.appPlatforms, {'android'});
      expect(config.itemCount, 54);
    });

    test('map region config and its map file round trip', () async {
      final quizId = await seedQuiz(source);
      await source.insertQuestionIntoQuiz(
        question: question('q-map', 'Kab. Bogor', 'mapRegion',
                const MapRegionConfig(regionId: 'kab_bogor').toJson())
            .copyWith(imagePath: const Value('idn_jawa_barat_0123abcd.lmap')),
        quizId: quizId,
      );

      final exported = await source.exportToJsonMap();
      final q = (exported['questions'] as List)
          .cast<Map<String, dynamic>>()
          .single;
      expect(q['mapRegionConfig'], {'regionId': 'kab_bogor'});
      expect(q['imagePath'], 'idn_jawa_barat_0123abcd.lmap');
      await target.importFromJson(exported);

      final row = (await target.getQuestionById('q-map'))!;
      expect(row.answerType, 'mapRegion');
      expect(row.imagePath, 'idn_jawa_barat_0123abcd.lmap');
      expect(
          MapRegionConfig.fromJson(
                  jsonDecode(row.answerConfig) as Map<String, dynamic>)
              .regionId,
          'kab_bogor');
    });

    test('the layer of a shared country map round trips', () async {
      final quizId = await seedQuiz(source);
      await source.insertQuestionIntoQuiz(
        question: question('q-city', 'Berlin', 'mapRegion',
                const MapRegionConfig(regionId: 'berlin', layer: 'cities')
                    .toJson())
            .copyWith(imagePath: const Value('country_deu_0123abcd.lmap')),
        quizId: quizId,
      );

      final exported = await source.exportToJsonMap();
      final q = (exported['questions'] as List)
          .cast<Map<String, dynamic>>()
          .single;
      expect(q['mapRegionConfig'], {'regionId': 'berlin', 'layer': 'cities'});
      await target.importFromJson(exported);

      final row = (await target.getQuestionById('q-city'))!;
      final config = MapRegionConfig.fromJson(
          jsonDecode(row.answerConfig) as Map<String, dynamic>);
      expect(config.regionId, 'berlin');
      expect(config.layer, 'cities');
    });
  });

  test('a quiz without typo tolerance keeps it through export and import',
      () async {
    final quizId = await seedQuiz(source);
    await source.updateQuiz(QuizzesCompanion(
      id: Value(quizId),
      title: const Value('Quiz'),
      folderId: const Value('folder-1'),
      typoTolerance: const Value(false),
    ));
    final json = await source.exportToJsonMap();
    final quizzes = (json['quizzes'] as List).cast<Map<String, dynamic>>();
    expect(quizzes.single['typoTolerance'], false);

    await target.importFromJson(json);
    expect((await target.getQuizById(quizId))!.typoTolerance, isFalse);

    // A pack without the key (the default) means typos are allowed, also
    // when it updates a quiz that had them off.
    quizzes.single.remove('typoTolerance');
    await target.importFromJson(json, updateExisting: true);
    expect((await target.getQuizById(quizId))!.typoTolerance, isTrue);
  });

  group('importFromJson update mode', () {
    test('default import stays idempotent and reports nothing new', () async {
      final quizId = await seedQuiz(source);
      await source.insertQuestionIntoQuiz(
        question: question('q-1', 'Original', 'typed',
            TypedAnswerConfig(acceptedAnswers: ['x']).toJson()),
        quizId: quizId,
      );
      final exported = await source.exportToJsonMap();

      final first = await target.importFromJson(exported);
      expect(first.inserted, 3); // folder + quiz + question
      expect(first.updated, 0);

      // Correct the question, then re-import without the update flag.
      await source.updateQuestion(QuestionsCompanion(
        id: const Value('q-1'),
        questionText: const Value('Corrected'),
        answerType: const Value('typed'),
        answerConfig:
            Value(jsonEncode(TypedAnswerConfig(acceptedAnswers: ['y']).toJson())),
      ));
      final second =
          await target.importFromJson(await source.exportToJsonMap());

      expect(second.inserted, 0);
      expect(second.updated, 0);
      expect((await target.getQuestionById('q-1'))!.questionText, 'Original');
    });

    test('updateExisting overwrites in place, keeping the id', () async {
      final quizId = await seedQuiz(source);
      await source.insertQuestionIntoQuiz(
        question: question('q-1', 'Original', 'typed',
            TypedAnswerConfig(acceptedAnswers: ['x']).toJson()),
        quizId: quizId,
      );
      await target.importFromJson(await source.exportToJsonMap());

      await source.updateQuestion(QuestionsCompanion(
        id: const Value('q-1'),
        questionText: const Value('Corrected'),
        answerType: const Value('typed'),
        answerConfig:
            Value(jsonEncode(TypedAnswerConfig(acceptedAnswers: ['y']).toJson())),
        explanation: const Value('Because.'),
      ));
      await source.updateQuiz(QuizzesCompanion(
        id: Value(quizId),
        title: const Value('Renamed quiz'),
        folderId: const Value('folder-1'),
      ));

      final result = await target
          .importFromJson(await source.exportToJsonMap(), updateExisting: true);

      expect(result.inserted, 0);
      expect(result.updated, 3); // folder + quiz + question

      final updated = (await target.getQuestionById('q-1'))!;
      expect(updated.id, 'q-1', reason: 'id is what keeps SRS history attached');
      expect(updated.questionText, 'Corrected');
      expect(updated.explanation, 'Because.');
      expect(
        TypedAnswerConfig.fromJson(
                jsonDecode(updated.answerConfig) as Map<String, dynamic>)
            .acceptedAnswers,
        ['y'],
      );
      expect((await target.getQuizById(quizId))!.title, 'Renamed quiz');
    });

    test('updateExisting clears fields the new version dropped', () async {
      final quizId = await seedQuiz(source);
      await source.insertQuestionIntoQuiz(
        question: QuestionsCompanion(
          id: const Value('q-1'),
          questionText: const Value('Q'),
          answerType: const Value('typed'),
          answerConfig: Value(
              jsonEncode(TypedAnswerConfig(acceptedAnswers: ['x']).toJson())),
          explanation: const Value('Old explanation'),
        ),
        quizId: quizId,
      );
      await target.importFromJson(await source.exportToJsonMap());

      await source.updateQuestion(QuestionsCompanion(
        id: const Value('q-1'),
        questionText: const Value('Q'),
        answerType: const Value('typed'),
        answerConfig: Value(
            jsonEncode(TypedAnswerConfig(acceptedAnswers: ['x']).toJson())),
        explanation: const Value(null),
      ));

      await target.importFromJson(await source.exportToJsonMap(),
          updateExisting: true);

      expect((await target.getQuestionById('q-1'))!.explanation, isNull);
    });

    test('updateExisting links questions added to an existing quiz', () async {
      final quizId = await seedQuiz(source);
      await source.insertQuestionIntoQuiz(
        question: question('q-1', 'First', 'typed',
            TypedAnswerConfig(acceptedAnswers: ['x']).toJson()),
        quizId: quizId,
      );
      await target.importFromJson(await source.exportToJsonMap());

      await source.insertQuestionIntoQuiz(
        question: question('q-2', 'Second', 'typed',
            TypedAnswerConfig(acceptedAnswers: ['y']).toJson()),
        quizId: quizId,
      );

      final result = await target
          .importFromJson(await source.exportToJsonMap(), updateExisting: true);

      expect(result.inserted, 1); // the new question
      final linked = await target.getQuestionsForQuiz(quizId);
      expect(linked.map((q) => q.id), ['q-1', 'q-2'],
          reason: 'a new pack question must not land in the DB unreachable');
    });
  });

  group('import keeps the layout of the library', () {
    Future<void> addFolder(AppDatabase db, String id, [String? parent]) =>
        db.insertFolder(FoldersCompanion(
            id: Value(id), title: Value(id), parentFolderId: Value(parent)));
    Future<void> addQuiz(AppDatabase db, String id, String? folder) =>
        db.insertQuiz(QuizzesCompanion(
            id: Value(id), title: Value(id), folderId: Value(folder)));
    Future<String?> parentOf(String id) async =>
        (await target.getFolderById(id))!.parentFolderId;
    Future<String?> folderOf(String id) async =>
        (await target.getQuizById(id))!.folderId;
    Future<ImportResult> import({bool update = true}) async =>
        target.importFromJson(await source.exportToJsonMap(),
            updateExisting: update);

    // Pack: a > b > quiz, imported into a library with a folder "mine".
    setUp(() async {
      await addFolder(source, 'a');
      await addFolder(source, 'b', 'a');
      await addQuiz(source, 'quiz', 'b');
      await import();
      await addFolder(target, 'mine');
    });

    for (final update in [true, false]) {
      test('moved items stay put (update: $update)', () async {
        await target.moveFolderToParent('b', 'mine');
        await target.moveQuizToFolder('quiz', 'a');
        await source.updateQuiz(const QuizzesCompanion(
            id: Value('quiz'), title: Value('New'), folderId: Value('b')));

        await import(update: update);

        expect(await parentOf('b'), 'mine');
        expect(await folderOf('quiz'), 'a');
        expect((await target.getQuizById('quiz'))!.title,
            update ? 'New' : 'quiz');
      });
    }

    test('a quiz moved to the root stays there', () async {
      await target.moveQuizToFolder('quiz', null);
      await import();
      expect(await folderOf('quiz'), isNull);
    });

    test('an inverted hierarchy does not become a loop', () async {
      await target.moveFolderToParent('b', null);
      await target.moveFolderToParent('a', 'b');
      await import();
      expect(await parentOf('b'), isNull);
      expect(await parentOf('a'), 'b');
    });

    test('new items follow a moved pack folder', () async {
      await target.moveFolderToParent('b', 'mine');
      await addFolder(source, 'c', 'b');
      await addQuiz(source, 'quiz-2', 'b');
      await import();
      expect(await parentOf('b'), 'mine');
      expect(await parentOf('c'), 'b');
      expect(await folderOf('quiz-2'), 'b');
    });

    test('a deleted wrapper only returns when it gets new content', () async {
      await target.moveFolderToParent('b', 'mine');
      await target.deleteFolder('a');

      final result = await import();
      expect(result.inserted, 0);
      expect(await target.getFolderById('a'), isNull);
      expect(await parentOf('b'), 'mine');

      await addQuiz(source, 'quiz-2', 'a');
      await import();
      expect(await parentOf('a'), isNull);
      expect(await folderOf('quiz-2'), 'a');
      expect(await parentOf('b'), 'mine');
    });
  });

  test('a selection export carries folder subtrees and loose quizzes',
      () async {
    await source.insertFolder(
        const FoldersCompanion(id: Value('outer'), title: Value('Outer')));
    await source.insertFolder(const FoldersCompanion(
        id: Value('sel'), title: Value('Selected'), parentFolderId: Value('outer')));
    await source.insertFolder(const FoldersCompanion(
        id: Value('child'), title: Value('Child'), parentFolderId: Value('sel')));
    await source.insertQuiz(const QuizzesCompanion(
        id: Value('in-child'), title: Value('In child'), folderId: Value('child')));
    await source.insertQuiz(const QuizzesCompanion(
        id: Value('loose'), title: Value('Loose'), folderId: Value('outer')));
    await source.insertQuiz(const QuizzesCompanion(
        id: Value('other'), title: Value('Not selected'), folderId: Value('outer')));

    final map = await source
        .exportSelectionToJsonMap(folderIds: {'sel'}, quizIds: {'loose'});
    await target.importFromJson(map);

    expect((await target.getAllFolders()).map((f) => f.id).toSet(),
        {'sel', 'child'});
    expect((await target.getAllQuizzes()).map((q) => q.id).toSet(),
        {'in-child', 'loose'});
    // The parent outside the export is dropped, so the selection lands at
    // the root while its own nesting survives.
    expect((await target.getFolderById('sel'))!.parentFolderId, isNull);
    expect((await target.getFolderById('child'))!.parentFolderId, 'sel');
  });
}
