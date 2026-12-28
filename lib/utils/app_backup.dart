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

/// Stored by name in `info.json`.
enum BackupReason { manual, preFsrs, preRestore }

class BackupInfo {
  final Directory dir;
  final DateTime createdAt;
  final BackupReason reason;

  /// The active algorithm at the time.
  final SrsAlgorithm algorithm;
  final int cardCount;

  /// False for older backups, which hold only SRS data and settings.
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

/// Backups of the database and every Hive box, in
/// `<storage>/backups/backup_<timestamp>/`.
///
/// Media is left out for its size; files are only deleted by an explicit
/// cleanup, so a restored database still finds them. A restore cannot replace
/// open files, so [scheduleRestore] records it and [applyPendingRestore]
/// performs it at the next launch. Older SRS-only backups (`srs_<timestamp>`)
/// restore the same way.
class AppBackup {
  /// Manual and pre-restore backups. The pre-FSRS one is never pruned.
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

  /// The folder with the database and Hive boxes. Set in `main()`.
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
      // Written last, so an unfinished backup is never listed.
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

  /// Hive returns an open box only under the type it was opened with.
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

  /// Keeps the newest [keep] manual and pre-restore backups.
  static Future<void> _prune({Directory? protect}) async {
    final prunable = (await list())
        .where((b) => b.reason != BackupReason.preFsrs)
        .toList();
    for (final b in prunable.skip(keep)) {
      if (protect != null && p.equals(b.dir.path, protect.path)) continue;
      await b.dir.delete(recursive: true);
    }
  }

  /// Newest first. Skips folders without a readable `info.json`.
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

  static Future<bool> hasPreFsrsBackup() async =>
      (await list()).any((b) => b.reason == BackupReason.preFsrs);

  /// Backs up the current state and marks [backup] for the next launch. The
  /// caller closes the app.
  static Future<void> scheduleRestore(BackupInfo backup) async {
    await create(BackupReason.preRestore, protect: backup.dir);
    await File(p.join(_root().path, _pending))
        .writeAsString(jsonEncode({'dir': backup.dir.path}));
  }

  /// Must run before the database or any Hive box opens. Returns whether a
  /// restore was applied.
  static Future<bool> applyPendingRestore() async {
    final marker = File(p.join(_root().path, _pending));
    if (!await marker.exists()) return false;
    final String dirPath;
    try {
      dirPath = (jsonDecode(await marker.readAsString()) as Map)['dir']
          as String;
    } finally {
      // Removed first, so a failure cannot repeat on every launch.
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
