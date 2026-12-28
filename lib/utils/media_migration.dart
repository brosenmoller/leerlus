import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/models/media_kind.dart';
import 'package:leerlus/utils/image_storage.dart';

/// Copies media from the legacy folders into [contentDir] and reduces stored
/// paths to filenames, once.
///
/// The old files stay as a backup. Idempotent, so an interrupted run completes
/// at the next launch.
class MediaMigration {
  /// Inside the content folder, so wiping that folder also resets the
  /// migration.
  static const _markerName = '.migrated_v1';

  /// Null when it had already run.
  static Future<({int filesCopied, int rowsRewritten})?> run(
      AppDatabase db) async {
    final marker = File(p.join(contentDir.path, _markerName));
    if (marker.existsSync()) return null;

    final filesCopied = await _copyLegacyFiles();
    final rowsRewritten = await db.normalizeMediaPathsToBasenames();

    marker.writeAsStringSync(DateTime.now().toIso8601String());
    debugPrint('[media] migrated $filesCopied file(s), '
        '$rowsRewritten row(s) into ${contentDir.path}');
    return (filesCopied: filesCopied, rowsRewritten: rowsRewritten);
  }

  /// Release builds only used `<documents>/images`; debug builds used that and
  /// the repo's `assets/images`.
  static Future<List<Directory>> _legacyDirs() async {
    final docs = await getApplicationDocumentsDirectory();
    return [
      Directory(p.join(docs.path, 'images')),
      Directory(p.join(Directory.current.path, 'assets', 'images')),
    ];
  }

  static Future<int> _copyLegacyFiles() async {
    var copied = 0;
    for (final legacy in await _legacyDirs()) {
      if (!legacy.existsSync()) continue;
      // Avoids copying a folder onto itself.
      if (p.equals(legacy.path, contentDir.path)) continue;

      for (final entity in legacy.listSync()) {
        if (entity is! File) continue;
        if (!isMediaPath(entity.path)) continue;
        // Names are kept as they are, since the database references them.
        final dest = File(p.join(contentDir.path, p.basename(entity.path)));
        if (dest.existsSync()) continue;
        try {
          entity.copySync(dest.path);
          copied++;
        } catch (e) {
          debugPrint('[media] could not copy ${entity.path}: $e');
        }
      }
    }
    return copied;
  }
}
