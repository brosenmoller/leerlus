import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/services/srs_service.dart';
import 'package:leerlus/utils/app_backup.dart';
import 'package:path/path.dart' as p;

/// [AppBackup]: a backup holds the database and the Hive boxes, only the
/// newest [AppBackup.keep] are kept, and a scheduled restore swaps the files
/// in at the next launch without losing the backup it restores.
void main() {
  late Directory tempDir;
  late AppDatabase db;
  final srs = SrsService();

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('app_backup_test');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(UserQuestionDataAdapter());
    }
    AppBackup.storagePath = tempDir.path;
    await SettingsService().init();
    await srs.init();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    AppDatabase.instance = db;
  });

  tearDownAll(() async {
    await db.close();
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  Future<void> card(String id) =>
      srs.updateUserData(UserQuestionData(questionId: id, streak: 2));

  test('a backup holds the database and the boxes; only 4 are kept',
      () async {
    await card('q1');
    await db.insertFolder(const FoldersCompanion(title: Value('F')));

    final preFsrs = await AppBackup.create(BackupReason.preFsrs);
    for (var i = 0; i < AppBackup.keep + 2; i++) {
      await AppBackup.create(BackupReason.manual);
    }

    final backups = await AppBackup.list();
    expect(backups, hasLength(AppBackup.keep + 1));
    expect(backups.where((b) => b.reason == BackupReason.manual),
        hasLength(AppBackup.keep));
    expect(backups.last.dir.path, preFsrs.dir.path,
        reason: 'the pre-FSRS backup is never pruned');
    expect(await AppBackup.hasPreFsrsBackup(), isTrue);

    final newest = backups.first;
    expect(newest.full, isTrue);
    expect(newest.cardCount, 1);
    expect(File(p.join(newest.dir.path, 'leerlus.db')).existsSync(), isTrue);
    expect(File(p.join(newest.dir.path, 'userquestions.hive')).existsSync(),
        isTrue);
    expect(File(p.join(newest.dir.path, 'settings.hive')).existsSync(),
        isTrue);
  });

  // Last: it closes Hive to simulate the restart.
  test('a scheduled restore is applied at the next launch', () async {
    for (final b in await AppBackup.list()) {
      await AppBackup.delete(b);
    }
    await srs.resetAll();
    await card('q1');
    final target = await AppBackup.create(BackupReason.manual);
    // Three newer ones make the target the oldest of the kept four.
    for (var i = 0; i < 3; i++) {
      await AppBackup.create(BackupReason.manual);
    }

    await srs.deleteUserData('q1');
    await card('q2');
    await db.insertFolder(const FoldersCompanion(title: Value('after')));
    await AppBackup.scheduleRestore(target);

    expect(target.dir.existsSync(), isTrue,
        reason: 'the pre-restore backup must not prune what it restores');
    expect((await AppBackup.list()).first.reason, BackupReason.preRestore);

    await Hive.close();
    expect(await AppBackup.applyPendingRestore(), isTrue);
    expect(await AppBackup.applyPendingRestore(), isFalse,
        reason: 'the marker is consumed');

    final box = await Hive.openBox<UserQuestionData>(SrsService.boxName);
    expect(box.keys.toSet(), {'q1'});
    final restored =
        AppDatabase.forTesting(NativeDatabase(File(p.join(tempDir.path, 'leerlus.db'))));
    expect((await restored.getAllFolders()).map((f) => f.title), ['F']);
    await restored.close();
  });
}
