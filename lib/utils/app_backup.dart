import 'dart:convert';
import 'dart:io';

import 'package:hive/hive.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/models/fsrs_settings.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/services/external_score_service.dart';
import 'package:leerlus/services/favorites_service.dart';
import 'package:leerlus/services/review_log_service.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/services/srs_service.dart';
import 'package:leerlus/services/statistics_service.dart';
import 'package:path/path.dart' as p;

/// Why a backup was made. Stored by name in its `info.json`.
enum BackupReason { manual, preFsrs, preRestore }

class BackupInfo {
  final Directory dir;
  final DateTime createdAt;
  final BackupReason reason;

  /// The algorithm that was active when the backup was made.
  final SrsAlgorithm algorithm;
  final int cardCount;

  /// False for the older backups that hold only the SRS data and settings.
  final bool full;

  const BackupInfo({
    required this.dir,
    required this.createdAt,
    required this.reason,
    required this.algorithm,
    required this.cardCount,
    required this.full,
  });
}

/// Manual backups of everything the app stores except media: the database
/// (folders, quizzes, questions, tombstones) and every Hive box (SRS data,
/// review log, statistics, streak, settings, favorites). They live in
/// `<storage>/backups/backup_<timestamp>/`, beside the live files.
///
/// Media is left out on purpose: it can be large, and files are named by
/// their content hash and only deleted by an explicit cleanup, so a restored
/// database still finds them.
///
/// The files are plain copies (the database through `VACUUM INTO`, which is
/// safe while it is open), so any build of the app can read them. A restore
/// cannot swap files the running app holds open, so [scheduleRestore] only
/// records it and [applyPendingRestore] performs it at the next launch,
/// before anything is opened.
///
/// Older SRS-only backups (`srs_<timestamp>`, the userQuestions and settings
/// boxes) are still listed and restored the same way.
class AppBackup {
  /// How many manual and pre-restore backups are kept. The pre-FSRS backup is
  /// never pruned.
  static const keep = 4;

  static const _info = 'info.json';
  static const _pending = 'pending_restore.json';
  static const _dbFile = 'leerlus.db';

  static const _hiveBoxes = [
    SrsService.boxName,
    ReviewLogService.boxName,
    ExternalScoreService.boxName,
    StatisticsService.boxName,
    'streak',
    'settings',
    FavoritesService.boxName,
    FavoritesService.tombstoneBoxName,
  ];

  /// The folder holding the database and Hive boxes. Set in `main()`.
  static late String storagePath;

  static Directory _root() => Directory(p.join(storagePath, 'backups'));

  static String _hiveFile(String box) => '${box.toLowerCase()}.hive';

  static Future<BackupInfo> create(BackupReason reason,
      {Directory? protect}) async {
    final now = DateTime.now();
    final stamp = now
        .toIso8601String()
        .replaceAll(RegExp(r'[:.]'), '-')
        .replaceAll('T', '_');
    var dir = Directory(p.join(_root().path, 'backup_$stamp'));
    for (var n = 2; await dir.exists(); n++) {
      dir = Directory(p.join(_root().path, 'backup_${stamp}_$n'));
    }
    await dir.create(recursive: true);
    try {
      await AppDatabase.instance
          .customStatement('VACUUM INTO ?', [p.join(dir.path, _dbFile)]);
      for (final box in _hiveBoxes) {
        await _flush(box);
        final source = File(p.join(storagePath, _hiveFile(box)));
        if (await source.exists()) {
          await source.copy(p.join(dir.path, _hiveFile(box)));
        }
      }
      final info = BackupInfo(
        dir: dir,
        createdAt: now,
        reason: reason,
        algorithm: SettingsService().srsAlgorithm,
        cardCount: SrsService().getAllUserData().length,
        full: true,
      );
      // Written last: a folder without it is an unfinished backup and is
      // never listed.
      await File(p.join(dir.path, _info)).writeAsString(jsonEncode({
        'createdAt': now.toIso8601String(),
        'reason': reason.name,
        'algorithm': info.algorithm.name,
        'cardCount': info.cardCount,
        'full': true,
      }));
      await _prune(protect: protect);
      return info;
    } catch (_) {
      await dir.delete(recursive: true).catchError((_) => dir);
      rethrow;
    }
  }

  /// Writes [box]'s pending changes to disk. Hive hands out an open box only
  /// under the type it was opened with.
  static Future<void> _flush(String box) async {
    if (!Hive.isBoxOpen(box)) return;
    if (box == SrsService.boxName) {
      return Hive.box<UserQuestionData>(box).flush();
    }
    if (box == FavoritesService.boxName ||
        box == FavoritesService.tombstoneBoxName) {
      return Hive.box<String>(box).flush();
    }
    return Hive.box(box).flush();
  }

  /// Deletes all but the newest [keep] manual and pre-restore backups.
  static Future<void> _prune({Directory? protect}) async {
    final prunable = (await list())
        .where((b) => b.reason != BackupReason.preFsrs)
        .toList();
    for (final b in prunable.skip(keep)) {
      if (protect != null && p.equals(b.dir.path, protect.path)) continue;
      await b.dir.delete(recursive: true);
    }
  }

  /// All backups, newest first. Folders without a readable `info.json` are
  /// skipped.
  static Future<List<BackupInfo>> list() async {
    final root = _root();
    if (!await root.exists()) return [];
    final out = <BackupInfo>[];
    await for (final entity in root.list()) {
      if (entity is! Directory) continue;
      try {
        final json = jsonDecode(
                await File(p.join(entity.path, _info)).readAsString())
            as Map<String, dynamic>;
        out.add(BackupInfo(
          dir: entity,
          createdAt: DateTime.parse(json['createdAt'] as String),
          reason: BackupReason.values.firstWhere(
              (r) => r.name == json['reason'],
              orElse: () => BackupReason.manual),
          algorithm: SrsAlgorithm.values.firstWhere(
              (a) => a.name == json['algorithm'],
              orElse: () => SrsAlgorithm.sm2),
          cardCount: (json['cardCount'] as num?)?.toInt() ?? 0,
          full: json['full'] == true,
        ));
      } catch (_) {}
    }
    out.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return out;
  }

  /// Whether a backup from before the first switch to FSRS exists.
  static Future<bool> hasPreFsrsBackup() async =>
      (await list()).any((b) => b.reason == BackupReason.preFsrs);

  /// Backs up the current state, then marks [backup] to be restored at the
  /// next launch. The caller closes the app afterwards.
  static Future<void> scheduleRestore(BackupInfo backup) async {
    await create(BackupReason.preRestore, protect: backup.dir);
    await File(p.join(_root().path, _pending))
        .writeAsString(jsonEncode({'dir': backup.dir.path}));
  }

  /// Performs a restore scheduled by [scheduleRestore]. Call at the very start
  /// of `main()`, before the database or any Hive box is opened. Returns true
  /// when a restore was applied.
  static Future<bool> applyPendingRestore() async {
    final marker = File(p.join(_root().path, _pending));
    if (!await marker.exists()) return false;
    final String dirPath;
    try {
      dirPath = (jsonDecode(await marker.readAsString()) as Map)['dir']
          as String;
    } finally {
      // Removed first, so a failure below can never repeat on every launch.
      await marker.delete();
    }
    final dir = Directory(dirPath);
    if (!await dir.exists()) return false;

    final db = File(p.join(dir.path, _dbFile));
    if (await db.exists()) {
      for (final suffix in ['-wal', '-shm', '-journal']) {
        final side = File(p.join(storagePath, '$_dbFile$suffix'));
        if (await side.exists()) await side.delete();
      }
      await db.copy(p.join(storagePath, _dbFile));
    }
    for (final box in _hiveBoxes) {
      final source = File(p.join(dir.path, _hiveFile(box)));
      if (await source.exists()) {
        await source.copy(p.join(storagePath, _hiveFile(box)));
      }
    }
    return true;
  }

  static Future<void> delete(BackupInfo backup) =>
      backup.dir.delete(recursive: true);
}
