import 'dart:convert';
import 'dart:io';

import 'package:leerlus/models/fsrs_settings.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/services/srs_service.dart';
import 'package:leerlus/utils/app_storage.dart';
import 'package:path/path.dart' as p;

/// Why a backup was made. Stored by name in its `info.json`.
enum SrsBackupReason { manual, preFsrs, preRestore }

class SrsBackupInfo {
  final Directory dir;
  final DateTime createdAt;
  final SrsBackupReason reason;

  /// The algorithm that was active when the backup was made; a restore
  /// switches back to it.
  final SrsAlgorithm algorithm;
  final int cardCount;

  const SrsBackupInfo({
    required this.dir,
    required this.createdAt,
    required this.reason,
    required this.algorithm,
    required this.cardCount,
  });
}

/// Byte-exact copies of the SRS data (`userQuestions` box) and the settings
/// box, under `<getAppStorageDir()>/backups/srs_<timestamp>/`.
///
/// Because they are the Hive files themselves, any build of the app can read
/// them, including one from before FSRS: close the app and copy
/// `userquestions.hive` back over the live file. [restore] does the same
/// in-app for the SRS data only (settings stay as they are, apart from the
/// algorithm, which goes back to the one the backup was made under).
class SrsBackup {
  static const _info = 'info.json';

  static Future<Directory> _root() async =>
      Directory(p.join((await getAppStorageDir()).path, 'backups'));

  static Future<SrsBackupInfo> create(SrsBackupReason reason) async {
    final srs = SrsService();
    final settings = SettingsService();
    await srs.flush();
    await settings.flush();

    final now = DateTime.now();
    final stamp = now
        .toIso8601String()
        .replaceAll(RegExp(r'[:.]'), '-')
        .replaceAll('T', '_');
    final dir = Directory(p.join((await _root()).path, 'srs_$stamp'));
    await dir.create(recursive: true);
    await File(srs.boxPath).copy(p.join(dir.path, p.basename(srs.boxPath)));
    await File(settings.boxPath)
        .copy(p.join(dir.path, p.basename(settings.boxPath)));

    final info = SrsBackupInfo(
      dir: dir,
      createdAt: now,
      reason: reason,
      algorithm: settings.srsAlgorithm,
      cardCount: srs.getAllUserData().length,
    );
    await File(p.join(dir.path, _info)).writeAsString(jsonEncode({
      'createdAt': now.toIso8601String(),
      'reason': reason.name,
      'algorithm': info.algorithm.name,
      'cardCount': info.cardCount,
    }));
    return info;
  }

  /// All backups, newest first. Folders without a readable `info.json` are
  /// skipped.
  static Future<List<SrsBackupInfo>> list() async {
    final root = await _root();
    if (!await root.exists()) return [];
    final out = <SrsBackupInfo>[];
    await for (final entity in root.list()) {
      if (entity is! Directory) continue;
      try {
        final json = jsonDecode(
                await File(p.join(entity.path, _info)).readAsString())
            as Map<String, dynamic>;
        out.add(SrsBackupInfo(
          dir: entity,
          createdAt: DateTime.parse(json['createdAt'] as String),
          reason: SrsBackupReason.values.firstWhere(
              (r) => r.name == json['reason'],
              orElse: () => SrsBackupReason.manual),
          algorithm: SrsAlgorithm.values.firstWhere(
              (a) => a.name == json['algorithm'],
              orElse: () => SrsAlgorithm.sm2),
          cardCount: (json['cardCount'] as num?)?.toInt() ?? 0,
        ));
      } catch (_) {}
    }
    out.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return out;
  }

  /// Whether a backup from before the first switch to FSRS exists.
  static Future<bool> hasPreFsrsBackup() async =>
      (await list()).any((b) => b.reason == SrsBackupReason.preFsrs);

  /// Replaces the SRS data with [backup] and switches back to its algorithm.
  /// Backs up the current state first, so a restore can itself be undone.
  static Future<void> restore(SrsBackupInfo backup) async {
    final srs = SrsService();
    final source = File(p.join(backup.dir.path, p.basename(srs.boxPath)));
    if (!await source.exists()) {
      throw FileSystemException('Backup has no SRS data', source.path);
    }
    await create(SrsBackupReason.preRestore);
    await srs.restoreBoxFile(source.path);
    await SettingsService().setSrsAlgorithm(backup.algorithm);
  }

  static Future<void> delete(SrsBackupInfo backup) =>
      backup.dir.delete(recursive: true);
}
