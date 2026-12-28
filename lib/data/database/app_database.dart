import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as path_dart;
import 'package:uuid/uuid.dart';
import 'package:leerlus/utils/app_storage.dart';
import 'package:leerlus/models/answer_type.dart';
import 'package:leerlus/utils/media_paths.dart';
import 'package:leerlus/services/lus_archive_service.dart';
import 'package:leerlus/services/srs_service.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// Counts of an import. [updated] stays 0 without `updateExisting`.
class ImportResult {
  final int inserted;
  final int updated;

  /// Items that could not be converted (Anki). Always 0 for `.lus`.
  final int skipped;

  const ImportResult({this.inserted = 0, this.updated = 0, this.skipped = 0});

  bool get isEmpty => inserted == 0 && updated == 0;

  @override
  String toString() =>
      'ImportResult(inserted: $inserted, updated: $updated, skipped: $skipped)';
}

/// A background decode followed by the database import. [cancel] stops the
/// decode before anything is written.
class CancellableLusImport {
  final CancellableLusDecode _decode;
  final Future<ImportResult> Function(Map<String, dynamic>) _import;

  CancellableLusImport(this._decode, this._import);

  Future<ImportResult> get result async {
    final data = await _decode.result;
    final r = await _import(data);
    return ImportResult(
      inserted: r.inserted,
      updated: r.updated,
      skipped: data['skipped'] as int? ?? 0,
    );
  }

  void cancel() => _decode.cancel();
}

@DriftDatabase(tables: [Folders, Quizzes, Questions, QuizQuestions, Tombstones])
class AppDatabase extends _$AppDatabase {
  /// Set once in main.dart.
  static late final AppDatabase instance;

  AppDatabase() : super(_openConnection()) {
    instance = this;
  }

  /// Does not register the static [instance].
  AppDatabase.forTesting(super.e);

  static QueryExecutor _openConnection() {
    return LazyDatabase(() async {
      final dir = await getAppStorageDir();
      final file = File(path_dart.join(dir.path, 'leerlus.db'));
      return NativeDatabase.createInBackground(
        file,
        setup: (db) {
          db.execute('PRAGMA foreign_keys = ON');
        },
      );
    });
  }

  @override
  int get schemaVersion => 12;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 8) {
        // These versions predate UUID keys and have no migration path, so
        // everything is recreated.
        await customStatement('DROP TABLE IF EXISTS quiz_questions');
        await customStatement('DROP TABLE IF EXISTS questions');
        await customStatement('DROP TABLE IF EXISTS quizzes');
        await customStatement('DROP TABLE IF EXISTS folders');
        await customStatement('DROP TABLE IF EXISTS categories');
        await m.createAll();
      } else if (from < 9) {
        await m.addColumn(questions, questions.occlusionConfig);
      }
      if (from >= 8 && from < 10) {
        // ALTER TABLE ADD COLUMN forbids an expression default, so the column
        // gets a constant and is backfilled from created_at. The existence
        // check makes it safe to re-run after an interrupted upgrade.
        for (final table in const ['folders', 'quizzes', 'questions']) {
          final cols = await customSelect('PRAGMA table_info($table)').get();
          final hasUpdatedAt =
              cols.any((row) => row.data['name'] == 'updated_at');
          if (!hasUpdatedAt) {
            await customStatement(
                'ALTER TABLE $table ADD COLUMN updated_at INTEGER NOT NULL DEFAULT 0');
            await customStatement('UPDATE $table SET updated_at = created_at');
          }
        }
      }
      if (from >= 8 && from < 11) {
        // Checked because the from<8 path already created every table.
        final existing = await customSelect(
                "SELECT name FROM sqlite_master WHERE type='table' AND name='tombstones'")
            .get();
        if (existing.isEmpty) {
          await m.createTable(tombstones);
        }
      }
      if (from >= 8 && from < 12) {
        // Idempotent like the v10 step.
        final cols = await customSelect('PRAGMA table_info(quizzes)').get();
        if (!cols.any((row) => row.data['name'] == 'typo_tolerance')) {
          await m.addColumn(quizzes, quizzes.typoTolerance);
        }
      }
    },
  );

  // ─── Tombstones (deletion propagation) ────────────────────────

  /// Keeps the latest [deletedAt].
  Future<void> recordTombstone(String entityId, String entityType,
      [DateTime? when]) async {
    final ts = when ?? DateTime.now();
    final existing = await (select(tombstones)
          ..where((t) =>
              t.entityId.equals(entityId) & t.entityType.equals(entityType)))
        .getSingleOrNull();
    if (existing != null && !ts.isAfter(existing.deletedAt)) return;
    await into(tombstones).insert(
      TombstonesCompanion.insert(
        entityId: entityId,
        entityType: entityType,
        deletedAt: ts,
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  Future<List<Tombstone>> getAllTombstones() => select(tombstones).get();

  /// Used when a newer edit or re-creation supersedes the deletion.
  Future<void> clearTombstone(String entityId, String entityType) =>
      (delete(tombstones)
            ..where((t) =>
                t.entityId.equals(entityId) & t.entityType.equals(entityType)))
          .go();

  // ─── Export ───────────────────────────────────────────────────

  Future<Map<String, dynamic>> exportToJsonMap() async {
    final allFolders = await getAllFolders();
    final allQuizzes = await getAllQuizzes();

    final foldersJson = allFolders.map((f) => {
      'id': f.id,
      'parentFolderId': f.parentFolderId,
      'title': f.title,
      'imagePath': f.imagePath,
    }).toList();

    final quizzesAndQuestions = await _buildJsonForQuizzes(allQuizzes);

    return {
      'folders': foldersJson,
      'quizzes': quizzesAndQuestions['quizzes'],
      'questions': quizzesAndQuestions['questions'],
    };
  }

  Future<Map<String, dynamic>> exportFolderToJsonMap(String folderId) =>
      exportSelectionToJsonMap(folderIds: {folderId});

  /// Exports folders (with their subtrees) and loose quizzes in one map. The
  /// importer ignores a `parentFolderId` outside the file, so selected folders
  /// land at the root.
  Future<Map<String, dynamic>> exportSelectionToJsonMap({
    Set<String> folderIds = const {},
    Set<String> quizIds = const {},
  }) async {
    final allFolderIds = <String>{};
    for (final id in folderIds) {
      allFolderIds.addAll(await _collectFolderSubtree(id));
    }
    final folderList = await (select(folders)
      ..where((t) => t.id.isIn(allFolderIds))).get();
    final quizList = await (select(quizzes)
      ..where((t) => t.folderId.isIn(allFolderIds) | t.id.isIn(quizIds))).get();

    final foldersJson = folderList.map((f) => {
      'id': f.id,
      'parentFolderId': f.parentFolderId,
      'title': f.title,
      'imagePath': f.imagePath,
    }).toList();

    final quizzesAndQuestions = await _buildJsonForQuizzes(quizList);

    return {
      'folders': foldersJson,
      'quizzes': quizzesAndQuestions['quizzes'],
      'questions': quizzesAndQuestions['questions'],
    };
  }

  Future<Map<String, dynamic>> exportQuizToJsonMap(String quizId) async {
    final quiz = await (select(quizzes)..where((t) => t.id.equals(quizId))).getSingleOrNull();
    if (quiz == null) return {'folders': [], 'quizzes': [], 'questions': []};
    final quizzesAndQuestions = await _buildJsonForQuizzes([quiz]);
    return {
      'folders': <Map<String, dynamic>>[],
      'quizzes': quizzesAndQuestions['quizzes'],
      'questions': quizzesAndQuestions['questions'],
    };
  }

  // ─── .lus (ZIP) export ────────────────────────────────────────

  /// Queries and image reads run here; only the encoding runs in the isolate.
  Future<CancellableLusEncode> startExportToLus() async =>
      CancellableLusEncode.start(
          await LusArchiveService.gatherEntries(await exportToJsonMap()));

  Future<CancellableLusEncode> startExportFolderToLus(String folderId) async =>
      CancellableLusEncode.start(await LusArchiveService.gatherEntries(
          await exportFolderToJsonMap(folderId)));

  Future<CancellableLusEncode> startExportSelectionToLus({
    Set<String> folderIds = const {},
    Set<String> quizIds = const {},
  }) async =>
      CancellableLusEncode.start(await LusArchiveService.gatherEntries(
          await exportSelectionToJsonMap(
              folderIds: folderIds, quizIds: quizIds)));

  Future<CancellableLusEncode> startExportQuizToLus(String quizId) async =>
      CancellableLusEncode.start(await LusArchiveService.gatherEntries(
          await exportQuizToJsonMap(quizId)));

  /// Decodes [bytes] in the background, then imports on this isolate.
  Future<CancellableLusImport> startImportFromLus(Uint8List bytes,
      {bool updateExisting = false}) async {
    final decode = await CancellableLusDecode.start(bytes);
    return CancellableLusImport(
        decode, (data) => importFromJson(data, updateExisting: updateExisting));
  }

  /// Like [startImportFromLus], for content converted by [work].
  Future<CancellableLusImport> startConvertedImport(
    Map<String, dynamic> Function() work, {
    bool updateExisting = false,
  }) async {
    final decode = await CancellableLusDecode.run(work);
    return CancellableLusImport(
        decode, (data) => importFromJson(data, updateExisting: updateExisting));
  }

  // ─── Internal helpers ─────────────────────────────────────────

  /// Includes [folderId] itself.
  Future<Set<String>> _collectFolderSubtree(String folderId) async {
    final result = <String>{folderId};
    final children = await (select(folders)
      ..where((t) => t.parentFolderId.equals(folderId))).get();
    for (final child in children) {
      result.addAll(await _collectFolderSubtree(child.id));
    }
    return result;
  }

  Future<Map<String, List<Map<String, dynamic>>>> _buildJsonForQuizzes(
      List<Quiz> quizList) async {
    final seenQuestionIds = <String>{};
    final quizzesJson = <Map<String, dynamic>>[];
    final questionsJson = <Map<String, dynamic>>[];

    for (final quiz in quizList) {
      final questionList = await getQuestionsForQuiz(quiz.id);
      quizzesJson.add({
        'id': quiz.id,
        'folderId': quiz.folderId,
        'title': quiz.title,
        'imagePath': quiz.imagePath,
        'languageCode': quiz.languageCode,
        // Written only when off; a missing key means on.
        if (!quiz.typoTolerance) 'typoTolerance': false,
        'questionIds': questionList.map((q) => q.id).toList(),
      });

      for (final question in questionList) {
        if (seenQuestionIds.contains(question.id)) continue;
        seenQuestionIds.add(question.id);

        final Map<String, dynamic> config;
        try {
          config = jsonDecode(question.answerConfig) as Map<String, dynamic>;
        } catch (_) {
          continue;
        }
        final questionJson = <String, dynamic>{
          'id': question.id,
          'questionVariants': question.questionVariants != null
              ? jsonDecode(question.questionVariants!)
              : [question.questionText],
          'answerType': question.answerType,
          'imagePath': question.imagePath,
          'imagePathVariants': question.imagePathVariants != null
              ? jsonDecode(question.imagePathVariants!)
              : null,
          'explanation': question.explanation,
          if (question.occlusionConfig != null)
            'occlusionConfig': jsonDecode(question.occlusionConfig!),
        };

        final type = answerTypeFromName(question.answerType);
        assert(type != null,
            'Unknown answerType "${question.answerType}": its answer config '
            'would be dropped from the export');
        if (type != null) questionJson[type.configJsonKey] = config;

        questionsJson.add(questionJson);
      }
    }

    return {'quizzes': quizzesJson, 'questions': questionsJson};
  }

  // ─── Import ───────────────────────────────────────────────────

  /// Imports content from a JSON map.
  ///
  /// Existing ids are skipped, or overwritten with [updateExisting]; ids stay
  /// the same, so SRS history survives. An existing folder or quiz is never
  /// moved: that would undo the user's layout and could close a folder loop.
  Future<ImportResult> importFromJson(
    Map<String, dynamic> data, {
    bool updateExisting = false,
  }) async {
    int inserted = 0;
    int updated = 0;

    await transaction(() async {
      final questionsRaw = data['questions'] as List;
      final quizzesRaw = data['quizzes'] as List;

      final Map<String, String> questionIdMap = {};
      final Map<String, String> folderIdMap = {};

      for (final q in questionsRaw) {
        final importedId = q['id'] as String;

        final answerType = q['answerType'] as String;
        final type = answerTypeFromName(answerType);
        assert(type != null,
            'Unknown answerType "$answerType": its answer config cannot be '
            'imported and the question would end up unanswerable');
        final rawConfig = type != null ? q[type.configJsonKey] : null;

        final variants = (q['questionVariants'] as List?)?.cast<String>();
        final importedVariants = q['imagePathVariants'] as List?;

        // Every column is set, so an update also clears fields the file
        // dropped.
        final companion = QuestionsCompanion(
          id: Value(importedId),
          questionText: Value(variants?.first ?? ''),
          questionVariants: Value(variants != null && variants.length > 1
              ? jsonEncode(variants)
              : null),
          answerType: Value(answerType),
          answerConfig: Value(rawConfig != null ? jsonEncode(rawConfig) : '{}'),
          explanation: Value(q['explanation'] as String?),
          imagePath: Value(q['imagePath'] as String?),
          imagePathVariants: Value(importedVariants != null
              ? jsonEncode(importedVariants.cast<String>())
              : null),
          occlusionConfig: Value(q['occlusionConfig'] != null
              ? jsonEncode(q['occlusionConfig'])
              : null),
          updatedAt: Value(DateTime.now()),
        );

        final existing = await getQuestionById(importedId);
        if (existing != null) {
          questionIdMap[importedId] = existing.id;
          if (updateExisting) {
            await updateQuestion(companion);
            updated++;
          }
          continue;
        }

        questionIdMap[importedId] = await insertQuestion(companion);
        await clearTombstone(importedId, 'question');
        inserted++;
      }

      if (data.containsKey('folders')) {
        final foldersRaw = data['folders'] as List;
        final insertedFolderIds = <String>{};
        final emptyWrappers =
            await _foldersLeftEmptyByImport(foldersRaw, quizzesRaw);
        for (final f in foldersRaw) {
          final importedId = f['id'] as String;

          final existing = await getFolderById(importedId);
          if (existing != null) {
            folderIdMap[importedId] = existing.id;
            if (updateExisting) {
              await updateFolder(FoldersCompanion(
                id: Value(existing.id),
                // Only newly inserted folders are placed by the file.
                parentFolderId: Value(existing.parentFolderId),
                title: Value(f['title'] as String),
                imagePath: Value(f['imagePath'] as String?),
                // replace() resets omitted columns to their SQL default.
                createdAt: Value(existing.createdAt),
                updatedAt: Value(DateTime.now()),
              ));
              updated++;
            }
            continue;
          }
          if (emptyWrappers.contains(importedId)) continue;

          final newId = await insertFolder(FoldersCompanion(
            id: Value(importedId),
            title: Value(f['title'] as String),
            imagePath: Value(f['imagePath'] as String?),
          ));
          folderIdMap[importedId] = newId;
          insertedFolderIds.add(importedId);
          await clearTombstone(importedId, 'folder');
          inserted++;
        }
        // Second pass: parents of the new folders.
        for (final f in foldersRaw) {
          if (!insertedFolderIds.contains(f['id'])) continue;
          final parentIdStr = f['parentFolderId'] as String?;
          if (parentIdStr != null) {
            final newId = folderIdMap[f['id'] as String]!;
            final newParentId = folderIdMap[parentIdStr];
            if (newParentId != null) {
              await (update(folders)..where((t) => t.id.equals(newId)))
                  .write(FoldersCompanion(parentFolderId: Value(newParentId)));
            }
          }
        }
      } else if (data.containsKey('categories')) {
        // Legacy format: categories become root folders.
        final categoriesRaw = data['categories'] as List;
        for (final c in categoriesRaw) {
          final newId = await insertFolder(FoldersCompanion(
            title: Value(c['title'] as String),
            imagePath: Value(c['imagePath'] as String?),
          ));
          folderIdMap[c['id'] as String] = newId;
          inserted++;
        }
      }

      for (final quiz in quizzesRaw) {
        final importedId = quiz['id'] as String;

        String? targetFolderId;
        if (quiz.containsKey('folderId') && quiz['folderId'] != null) {
          targetFolderId = folderIdMap[quiz['folderId'] as String];
        } else if (data.containsKey('categories')) {
          final categoriesRaw = data['categories'] as List;
          final owner = categoriesRaw
              .cast<Map<String, dynamic>>()
              .firstWhere(
                (c) => (c['quizIds'] as List).contains(quiz['id']),
                orElse: () => <String, dynamic>{},
              );
          final ownerCatId = owner['id'] as String?;
          if (ownerCatId != null) {
            targetFolderId = folderIdMap[ownerCatId];
          }
        }

        // 'questionSyncIds' is the legacy key.
        final questionIdList = (quiz['questionIds'] ?? quiz['questionSyncIds']) as List? ?? [];

        final existing = await getQuizById(importedId);
        if (existing != null) {
          if (updateExisting) {
            await updateQuiz(QuizzesCompanion(
              id: Value(existing.id),
              // Never moved, also when it is at the root (null).
              folderId: Value(existing.folderId),
              title: Value(quiz['title'] as String),
              imagePath: Value(quiz['imagePath'] as String?),
              languageCode: Value(quiz['languageCode'] as String?),
              typoTolerance: Value(quiz['typoTolerance'] as bool? ?? true),
              // replace() resets omitted columns to their SQL default.
              createdAt: Value(existing.createdAt),
              updatedAt: Value(DateTime.now()),
            ));
            await _linkMissingQuizQuestions(
                existing.id, questionIdList, questionIdMap);
            updated++;
          }
          continue;
        }

        final newQuizId = await insertQuiz(QuizzesCompanion(
          id: Value(importedId),
          folderId: Value(targetFolderId),
          title: Value(quiz['title'] as String),
          imagePath: Value(quiz['imagePath'] as String?),
          languageCode: Value(quiz['languageCode'] as String?),
          typoTolerance: Value(quiz['typoTolerance'] as bool? ?? true),
        ));
        await clearTombstone(importedId, 'quiz');
        inserted++;

        int order = 0;
        for (final qStringId in questionIdList) {
          final qId = questionIdMap[qStringId as String];
          if (qId == null) continue;
          await into(quizQuestions).insert(QuizQuestionsCompanion.insert(
            quizId: newQuizId,
            questionId: qId,
            sortOrder: Value(order++),
          ));
        }
      }
    });

    return ImportResult(inserted: inserted, updated: updated);
  }

  /// Folders missing from the library whose contents all exist elsewhere
  /// already, so importing them would create empty folders. Folders that are
  /// empty in the file are not included.
  Future<Set<String>> _foldersLeftEmptyByImport(
      List<dynamic> foldersRaw, List<dynamic> quizzesRaw) async {
    final newFolderIds = <String>{};
    final childFolderIds = <String, List<String>>{};
    for (final f in foldersRaw) {
      final id = f['id'] as String;
      if (await getFolderById(id) == null) newFolderIds.add(id);
      final parentId = f['parentFolderId'] as String?;
      if (parentId != null) (childFolderIds[parentId] ??= []).add(id);
    }

    final withQuizzes = <String>{};
    final withNewQuizzes = <String>{};
    for (final q in quizzesRaw) {
      final folderId = q['folderId'] as String?;
      if (folderId == null) continue;
      withQuizzes.add(folderId);
      if (await getQuizById(q['id'] as String) == null) {
        withNewQuizzes.add(folderId);
      }
    }

    // [seen] guards against folder loops in a malformed file.
    bool isNeeded(String id, Set<String> seen) {
      if (!newFolderIds.contains(id) || !seen.add(id)) return false;
      if (withNewQuizzes.contains(id)) return true;
      final children = childFolderIds[id] ?? const <String>[];
      if (children.isEmpty) return !withQuizzes.contains(id);
      return children.any((child) => isNeeded(child, seen));
    }

    return {
      for (final id in newFolderIds)
        if (!isNeeded(id, {})) id,
    };
  }

  /// Appends the questions the existing quiz lacks. Current members keep their
  /// position; an unlinked question would be unreachable.
  Future<void> _linkMissingQuizQuestions(
    String quizId,
    List<dynamic> importedQuestionIds,
    Map<String, String> questionIdMap,
  ) async {
    final rows = await (select(quizQuestions)
          ..where((t) => t.quizId.equals(quizId)))
        .get();
    final present = rows.map((r) => r.questionId).toSet();
    var order = rows.fold<int>(-1, (max, r) => r.sortOrder > max ? r.sortOrder : max);

    for (final importedQuestionId in importedQuestionIds) {
      final qId = questionIdMap[importedQuestionId as String];
      if (qId == null || !present.add(qId)) continue;
      await into(quizQuestions).insert(QuizQuestionsCompanion.insert(
        quizId: quizId,
        questionId: qId,
        sortOrder: Value(++order),
      ));
    }
  }

  // ─── Folders ──────────────────────────────────────────────────

  Future<List<Folder>> getAllFolders() => select(folders).get();

  Stream<List<Folder>> watchAllFolders() => select(folders).watch();

  Stream<List<Folder>> watchSubfolders(String? parentId) {
    if (parentId == null) {
      return (select(folders)..where((t) => t.parentFolderId.isNull())).watch();
    }
    return (select(folders)..where((t) => t.parentFolderId.equals(parentId))).watch();
  }

  Future<String> insertFolder(FoldersCompanion entry) async {
    final id = entry.id.present ? entry.id.value : const Uuid().v4();
    await into(folders).insert(entry.copyWith(id: Value(id)));
    return id;
  }

  Future<bool> updateFolder(FoldersCompanion entry) =>
      update(folders).replace(entry);

  Future<void> deleteFolder(String id) =>
      transaction(() => _deleteFolderRecursive(id));

  /// Does not recurse. The sync path passes [tombstone] false, since it records
  /// the peer's deletedAt itself.
  Future<void> deleteFolderRow(String id, {bool tombstone = true}) async {
    await (delete(folders)..where((t) => t.id.equals(id))).go();
    if (tombstone) await recordTombstone(id, 'folder');
  }

  Future<void> _deleteFolderRecursive(String id) async {
    final subs = await (select(folders)
      ..where((t) => t.parentFolderId.equals(id))).get();
    for (final sub in subs) {
      await _deleteFolderRecursive(sub.id);
    }
    final quizzesInFolder = await (select(quizzes)
      ..where((t) => t.folderId.equals(id))).get();
    for (final quiz in quizzesInFolder) {
      await deleteQuiz(quiz.id);
    }
    await (delete(folders)..where((t) => t.id.equals(id))).go();
    await recordTombstone(id, 'folder');
  }

  // ─── Quizzes ──────────────────────────────────────────────────

  Future<List<Quiz>> getAllQuizzes() => select(quizzes).get();

  Stream<List<Quiz>> watchAllQuizzes() => select(quizzes).watch();

  Stream<List<Quiz>> watchQuizzesInFolder(String? folderId) {
    if (folderId == null) {
      return (select(quizzes)..where((t) => t.folderId.isNull())).watch();
    }
    return (select(quizzes)..where((t) => t.folderId.equals(folderId))).watch();
  }

  Future<String> insertQuiz(QuizzesCompanion entry) async {
    final id = entry.id.present ? entry.id.value : const Uuid().v4();
    await into(quizzes).insert(entry.copyWith(id: Value(id)));
    return id;
  }

  Future<bool> updateQuiz(QuizzesCompanion entry) =>
      update(quizzes).replace(entry);

  Future<void> deleteQuiz(String id, {bool tombstone = true}) async {
    // Read before the junction rows are removed.
    final rows = await (select(quizQuestions)
      ..where((t) => t.quizId.equals(id))).get();
    final questionIds = rows.map((r) => r.questionId).toList();

    await (delete(quizQuestions)..where((t) => t.quizId.equals(id))).go();
    await (delete(quizzes)..where((t) => t.id.equals(id))).go();
    if (tombstone) await recordTombstone(id, 'quiz');

    // Delete questions no other quiz uses.
    for (final qId in questionIds) {
      final remaining = await (select(quizQuestions)
        ..where((t) => t.questionId.equals(qId))).get();
      if (remaining.isEmpty) {
        await (delete(questions)..where((t) => t.id.equals(qId))).go();
        await SrsService().deleteUserData(qId);
        if (tombstone) await recordTombstone(qId, 'question');
      }
    }
  }

  // ─── Questions ────────────────────────────────────────────────

  Future<List<Question>> getAllQuestions() => select(questions).get();

  Stream<List<Question>> watchAllQuestions() => select(questions).watch();

  Future<List<Question>> getQuestionsForQuiz(String quizId) {
    final query = select(questions).join([
      innerJoin(
        quizQuestions,
        quizQuestions.questionId.equalsExp(questions.id),
      ),
    ])
      ..where(quizQuestions.quizId.equals(quizId))
      ..orderBy([OrderingTerm(expression: quizQuestions.sortOrder)]);

    return query.map((row) => row.readTable(questions)).get();
  }

  /// Each question with the id of its quiz, ordered by quiz and position, in a
  /// single query.
  Future<List<(String, Question)>> getAllQuizQuestionRows() {
    final query = select(questions).join([
      innerJoin(
        quizQuestions,
        quizQuestions.questionId.equalsExp(questions.id),
      ),
    ])
      ..orderBy([
        OrderingTerm(expression: quizQuestions.quizId),
        OrderingTerm(expression: quizQuestions.sortOrder),
      ]);

    return query
        .map((row) =>
            (row.readTable(quizQuestions).quizId, row.readTable(questions)))
        .get();
  }

  Stream<List<Question>> watchQuestionsForQuiz(String quizId) {
    final query = select(questions).join([
      innerJoin(
        quizQuestions,
        quizQuestions.questionId.equalsExp(questions.id),
      ),
    ])
      ..where(quizQuestions.quizId.equals(quizId))
      ..orderBy([OrderingTerm(expression: quizQuestions.sortOrder)]);

    return query.map((row) => row.readTable(questions)).watch();
  }

  /// Bumps [updatedAt], so membership changes and revived quizzes win a sync.
  Future<void> touchQuiz(String quizId) =>
      (update(quizzes)..where((t) => t.id.equals(quizId)))
          .write(QuizzesCompanion(updatedAt: Value(DateTime.now())));

  /// Used to cancel an incoming quiz deletion that would take newer edits
  /// along.
  Future<bool> quizHasQuestionEditedSince(String quizId, DateTime when) async {
    final newer = await (select(questions).join([
      innerJoin(quizQuestions, quizQuestions.questionId.equalsExp(questions.id)),
    ])
          ..where(quizQuestions.quizId.equals(quizId) &
              questions.updatedAt.isBiggerOrEqualValue(when))
          ..limit(1))
        .get();
    return newer.isNotEmpty;
  }

  Future<String> insertQuestion(QuestionsCompanion question) async {
    final id = question.id.present ? question.id.value : const Uuid().v4();
    await into(questions).insert(question.copyWith(id: Value(id)));
    return id;
  }

  Future<String> insertQuestionIntoQuiz({
    required QuestionsCompanion question,
    required String quizId,
  }) {
    return transaction(() async {
      final questionId = await insertQuestion(question);
      final maxExpr = quizQuestions.sortOrder.max();
      final maxOrder = await (selectOnly(quizQuestions)
            ..where(quizQuestions.quizId.equals(quizId))
            ..addColumns([maxExpr]))
          .map((row) => row.read(maxExpr) ?? -1)
          .getSingle();
      await into(quizQuestions).insert(
        QuizQuestionsCompanion.insert(
          quizId: quizId,
          questionId: questionId,
          sortOrder: Value(maxOrder + 1),
        ),
      );
      await touchQuiz(quizId);
      return questionId;
    });
  }

  /// SRS data is untouched. Bumps both quizzes, so the change wins a sync.
  Future<void> moveQuestionToQuiz({
    required String questionId,
    required String fromQuizId,
    required String toQuizId,
  }) {
    if (fromQuizId == toQuizId) return Future.value();
    return transaction(() async {
      await (delete(quizQuestions)
            ..where((t) =>
                t.quizId.equals(fromQuizId) & t.questionId.equals(questionId)))
          .go();
      final maxExpr = quizQuestions.sortOrder.max();
      final maxOrder = await (selectOnly(quizQuestions)
            ..where(quizQuestions.quizId.equals(toQuizId))
            ..addColumns([maxExpr]))
          .map((row) => row.read(maxExpr) ?? -1)
          .getSingle();
      await into(quizQuestions).insert(
        QuizQuestionsCompanion.insert(
          quizId: toQuizId,
          questionId: questionId,
          sortOrder: Value(maxOrder + 1),
        ),
        mode: InsertMode.insertOrIgnore, // already in the target
      );
      await touchQuiz(fromQuizId);
      await touchQuiz(toQuizId);
    });
  }

  Future<bool> updateQuestion(QuestionsCompanion entry) =>
      update(questions).replace(entry);

  Future<void> deleteQuestion(String id,
      {bool tombstone = true, bool touchQuizzes = true}) async {
    // Bumping makes the membership change win a sync. Skipped when applying
    // tombstones: the quiz would look newer than its own deletion.
    if (touchQuizzes) {
      final refs = await (select(quizQuestions)
        ..where((t) => t.questionId.equals(id))).get();
      for (final quizId in refs.map((r) => r.quizId).toSet()) {
        await touchQuiz(quizId);
      }
    }
    await (delete(quizQuestions)..where((t) => t.questionId.equals(id))).go();
    await (delete(questions)..where((t) => t.id.equals(id))).go();
    if (tombstone) await recordTombstone(id, 'question');
  }

  // ─── Lookup helpers ───────────────────────────────────────────

  Future<Folder?> getFolderById(String id) =>
      (select(folders)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<Quiz?> getQuizById(String id) =>
      (select(quizzes)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<Question?> getQuestionById(String id) =>
      (select(questions)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<void> updateFolderParentId(String folderId, String parentFolderId) =>
      (update(folders)..where((t) => t.id.equals(folderId)))
          .write(FoldersCompanion(parentFolderId: Value(parentFolderId)));

  Future<void> moveFolderToParent(String folderId, String? newParentId) =>
      (update(folders)..where((t) => t.id.equals(folderId)))
          .write(FoldersCompanion(
            parentFolderId: Value(newParentId),
            updatedAt: Value(DateTime.now()),
          ));

  Future<void> moveQuizToFolder(String quizId, String? newFolderId) =>
      (update(quizzes)..where((t) => t.id.equals(quizId)))
          .write(QuizzesCompanion(
            folderId: Value(newFolderId),
            updatedAt: Value(DateTime.now()),
          ));

  Future<Set<String>> getFolderSubtreeIds(String folderId) =>
      _collectFolderSubtree(folderId);

  /// Bumps [updatedAt], so a revived folder wins a sync.
  Future<void> touchFolder(String id) =>
      (update(folders)..where((t) => t.id.equals(id)))
          .write(FoldersCompanion(updatedAt: Value(DateTime.now())));

  /// Whether any subfolder or quiz in the subtree is newer than [when]. Used to
  /// cancel an incoming folder deletion.
  Future<bool> folderHasContentNewerThan(String id, DateTime when) async {
    final subtree = await getFolderSubtreeIds(id); // includes id itself
    final newerSub = await (select(folders)
          ..where((t) =>
              t.parentFolderId.isIn(subtree) &
              t.updatedAt.isBiggerThanValue(when)))
        .get();
    if (newerSub.isNotEmpty) return true;
    final newerQuiz = await (select(quizzes)
          ..where((t) =>
              t.folderId.isIn(subtree) & t.updatedAt.isBiggerThanValue(when)))
        .get();
    return newerQuiz.isNotEmpty;
  }

  /// Whether [id] directly contains a subfolder or quiz.
  Future<bool> folderHasChildren(String id) async {
    final sub = await (select(folders)
          ..where((t) => t.parentFolderId.equals(id))
          ..limit(1))
        .get();
    if (sub.isNotEmpty) return true;
    final quiz = await (select(quizzes)
          ..where((t) => t.folderId.equals(id))
          ..limit(1))
        .get();
    return quiz.isNotEmpty;
  }

  /// Moves items with a missing parent folder to the root and returns how many.
  /// Leaves [updatedAt] alone, since a local repair must not win a sync.
  Future<int> rescueOrphans() => transaction(() async {
        final ids = (await getAllFolders()).map((f) => f.id).toSet();
        var moved = 0;
        for (final f in await getAllFolders()) {
          final parent = f.parentFolderId;
          if (parent != null && !ids.contains(parent)) {
            await (update(folders)..where((t) => t.id.equals(f.id)))
                .write(const FoldersCompanion(parentFolderId: Value(null)));
            moved++;
          }
        }
        for (final q in await getAllQuizzes()) {
          final parent = q.folderId;
          if (parent != null && !ids.contains(parent)) {
            await (update(quizzes)..where((t) => t.id.equals(q.id)))
                .write(const QuizzesCompanion(folderId: Value(null)));
            moved++;
          }
        }
        return moved;
      });

  /// Also clears tombstones, which could otherwise delete content on a peer at
  /// the next sync.
  Future<void> wipeAllContent() => transaction(() async {
        await delete(quizQuestions).go();
        await delete(questions).go();
        await delete(quizzes).go();
        await delete(folders).go();
        await delete(tombstones).go();
      });

  Future<void> insertJunctionRowSafe(String quizId, String questionId, int sortOrder) =>
      into(quizQuestions).insert(
        QuizQuestionsCompanion.insert(
          quizId: quizId,
          questionId: questionId,
          sortOrder: Value(sortOrder),
        ),
        mode: InsertMode.insertOrIgnore,
      );

  /// Replaces a quiz's ordered question membership. Leaves the question rows
  /// alone.
  Future<void> replaceQuizJunctions(
      String quizId, List<String> orderedQuestionIds) async {
    await (delete(quizQuestions)..where((t) => t.quizId.equals(quizId))).go();
    int order = 0;
    for (final qId in orderedQuestionIds) {
      await into(quizQuestions).insert(
        QuizQuestionsCompanion.insert(
          quizId: quizId,
          questionId: qId,
          sortOrder: Value(order++),
        ),
        mode: InsertMode.insertOrIgnore,
      );
    }
  }

  // ─── Image reference helpers ──────────────────────────────────

  /// Whether [name] refers to a file in the content folder.
  static bool isUserImagePath(String? name) => name != null && name.isNotEmpty;

  Set<String> _extractUserImagePathsFromQuestion(Question q) {
    final paths = <String>{};
    if (isUserImagePath(q.imagePath)) paths.add(q.imagePath!);
    if (q.imagePathVariants != null) {
      try {
        final variants = jsonDecode(q.imagePathVariants!) as List;
        for (final v in variants) {
          if (v is String && isUserImagePath(v)) paths.add(v);
        }
      } catch (_) {}
    }
    if (q.answerType == 'flashcard') {
      try {
        paths.addAll(flashcardConfigMediaPaths(jsonDecode(q.answerConfig))
            .where(isUserImagePath));
      } catch (_) {}
    }
    return paths;
  }

  /// Covers and question images.
  Future<Set<String>> getImagePathsForQuizzes(Set<String> quizIds) async {
    if (quizIds.isEmpty) return {};
    final paths = <String>{};
    for (final quizId in quizIds) {
      final quiz = await getQuizById(quizId);
      if (quiz != null && isUserImagePath(quiz.imagePath)) paths.add(quiz.imagePath!);
      final qs = await getQuestionsForQuiz(quizId);
      for (final q in qs) {
        paths.addAll(_extractUserImagePathsFromQuestion(q));
      }
    }
    return paths;
  }

  /// Cover images only.
  Future<Set<String>> getImagePathsForFolders(Set<String> folderIds) async {
    if (folderIds.isEmpty) return {};
    final paths = <String>{};
    for (final folderId in folderIds) {
      final folder = await getFolderById(folderId);
      if (folder != null && isUserImagePath(folder.imagePath)) paths.add(folder.imagePath!);
    }
    return paths;
  }

  /// Includes subfolders.
  Future<Set<String>> getFolderQuizIds(String folderId) async {
    final folderIds = await _collectFolderSubtree(folderId);
    final result = <String>{};
    for (final id in folderIds) {
      final folderQuizzes = await (select(quizzes)
        ..where((t) => t.folderId.equals(id))).get();
      for (final quiz in folderQuizzes) {
        result.add(quiz.id);
      }
    }
    return result;
  }

  /// Every user image path in use, leaving out the excluded quizzes and
  /// folders.
  Future<Set<String>> getAllReferencedUserImagePaths({
    Set<String> excludeQuizIds = const {},
    Set<String> excludeFolderIds = const {},
  }) async {
    final paths = <String>{};

    final allFolders = await getAllFolders();
    for (final f in allFolders) {
      if (excludeFolderIds.contains(f.id)) continue;
      if (isUserImagePath(f.imagePath)) paths.add(f.imagePath!);
    }

    final allQuizzes = await getAllQuizzes();
    for (final q in allQuizzes) {
      if (excludeQuizIds.contains(q.id)) continue;
      if (isUserImagePath(q.imagePath)) paths.add(q.imagePath!);
    }

    // A single query, since the delete dialog waits for this.
    final quizzesByQuestion = <String, List<String>>{};
    if (excludeQuizIds.isNotEmpty) {
      for (final r in await select(quizQuestions).get()) {
        (quizzesByQuestion[r.questionId] ??= []).add(r.quizId);
      }
    }

    final allQuestions = await getAllQuestions();
    for (final q in allQuestions) {
      final quizIds = quizzesByQuestion[q.id];
      if (quizIds != null && quizIds.every(excludeQuizIds.contains)) continue;
      paths.addAll(_extractUserImagePathsFromQuestion(q));
    }

    return paths;
  }

  /// Rewrites every stored media reference to a bare filename. Returns the
  /// number of rows changed.
  ///
  /// Idempotent. Rows that are already normalized are not written, so their
  /// `updatedAt` does not make sync see an edit.
  Future<int> normalizeMediaPathsToBasenames() async {
    var changed = 0;

    for (final f in await getAllFolders()) {
      final name = _basenameOrNull(f.imagePath);
      if (name == f.imagePath) continue;
      await (update(folders)..where((t) => t.id.equals(f.id)))
          .write(FoldersCompanion(imagePath: Value(name)));
      changed++;
    }

    for (final q in await getAllQuizzes()) {
      final name = _basenameOrNull(q.imagePath);
      if (name == q.imagePath) continue;
      await (update(quizzes)..where((t) => t.id.equals(q.id)))
          .write(QuizzesCompanion(imagePath: Value(name)));
      changed++;
    }

    for (final q in await getAllQuestions()) {
      final imagePath = _basenameOrNull(q.imagePath);

      final variants = basenameVariants(q.imagePathVariants);
      final variantsJson =
          variants == null || variants.isEmpty ? null : jsonEncode(variants);

      String? answerConfig = q.answerConfig;
      try {
        final decoded =
            Map<String, dynamic>.from(jsonDecode(q.answerConfig) as Map);
        final normalized = basenameConfigImagePaths(decoded, q.answerType);
        // Compared as maps: re-encoding can change the key order alone.
        if (!_mapsEqual(decoded, normalized)) {
          answerConfig = jsonEncode(normalized);
        }
      } catch (_) {}

      String? occlusionConfig = q.occlusionConfig;
      if (q.occlusionConfig != null) {
        try {
          final before = Map<String, dynamic>.from(
              jsonDecode(q.occlusionConfig!) as Map);
          final after = basenameOcclusionConfig(before, q.answerType);
          if (after != null && !_mapsEqual(before, after)) {
            occlusionConfig = jsonEncode(after);
          }
        } catch (_) {}
      }

      if (imagePath == q.imagePath &&
          variantsJson == q.imagePathVariants &&
          answerConfig == q.answerConfig &&
          occlusionConfig == q.occlusionConfig) {
        continue;
      }

      await (update(questions)..where((t) => t.id.equals(q.id))).write(
        QuestionsCompanion(
          imagePath: Value(imagePath),
          imagePathVariants: Value(variantsJson),
          answerConfig: Value(answerConfig!),
          occlusionConfig: Value(occlusionConfig),
        ),
      );
      changed++;
    }

    return changed;
  }

  static String? _basenameOrNull(String? value) =>
      (value == null || value.isEmpty) ? null : path_dart.basename(value);

  /// Shallow, with nested maps compared by their JSON form.
  static bool _mapsEqual(Map<String, dynamic> a, Map<String, dynamic> b) =>
      jsonEncode(a) == jsonEncode(b);

  /// Image path -> titles of the quizzes and folders using it.
  Future<Map<String, List<String>>> getImageUsageMap() async {
    final usageMap = <String, Set<String>>{};

    void record(String? path, String label) {
      if (!isUserImagePath(path)) return;
      usageMap.putIfAbsent(path!, () => {}).add(label);
    }

    final allFolders = await getAllFolders();
    for (final f in allFolders) {
      record(f.imagePath, f.title);
    }

    final allQuizzes = await getAllQuizzes();
    for (final quiz in allQuizzes) {
      record(quiz.imagePath, quiz.title);
      final qs = await getQuestionsForQuiz(quiz.id);
      for (final q in qs) {
        for (final path in _extractUserImagePathsFromQuestion(q)) {
          usageMap.putIfAbsent(path, () => {}).add(quiz.title);
        }
      }
    }

    return usageMap.map((k, v) => MapEntry(k, v.toList()..sort()));
  }
}
