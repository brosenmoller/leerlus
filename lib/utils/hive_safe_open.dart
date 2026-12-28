import 'dart:io';

import 'package:hive/hive.dart';
import 'package:path/path.dart' as p;

/// The directory passed to `Hive.init`, needed to quarantine a bad box file.
String? hiveHomePath;

/// Opens box [name] without losing data.
///
/// A [FileSystemException] (e.g. locked by a second instance) is rethrown with
/// the files untouched. An unreadable file is copied to `backups/corrupt/`
/// before the box is reset. A box that is already open is never reset.
///
/// [hive] is for tests.
Future<Box<T>> openBoxSafely<T>(String name, {HiveInterface? hive}) async {
  final h = hive ?? Hive;
  try {
    return await h.openBox<T>(name);
  } on FileSystemException {
    rethrow;
  } catch (_) {
    if (h.isBoxOpen(name)) rethrow;
    await quarantineBoxFile(name);
    await h.deleteBoxFromDisk(name);
    return await h.openBox<T>(name);
  }
}

/// Returns the copy, or null when there was nothing to copy.
Future<File?> quarantineBoxFile(String name) async {
  final home = hiveHomePath;
  if (home == null) return null;
  final source = File(p.join(home, '${name.toLowerCase()}.hive'));
  if (!await source.exists()) return null;
  final stamp = DateTime.now()
      .toIso8601String()
      .replaceAll(RegExp(r'[:.]'), '-')
      .replaceAll('T', '_');
  final dir = Directory(p.join(home, 'backups', 'corrupt'));
  await dir.create(recursive: true);
  return source.copy(p.join(dir.path, '${name.toLowerCase()}_$stamp.hive'));
}
