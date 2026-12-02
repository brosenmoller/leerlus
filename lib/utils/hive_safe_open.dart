import 'dart:io';

import 'package:hive/hive.dart';
import 'package:path/path.dart' as p;

/// The directory passed to `Hive.init`. Set it right after that call so a
/// box that fails to open can be quarantined before it is reset.
String? hiveHomePath;

/// Opens box [name] without ever silently losing its data.
///
/// - A [FileSystemException] (the file is locked by a second instance of the
///   app, or the disk is unreadable) is rethrown and the files are left alone.
///   Resetting the box there would wipe data that is perfectly fine.
/// - Any other error means the file itself cannot be read. It is copied to
///   `<hive dir>/backups/corrupt/<name>_<timestamp>.hive` first, and only then
///   is the box deleted and recreated empty, so the app can still start and
///   the old file can be recovered by hand.
/// - A box that is already open (opened again with another type, a
///   programming error) is never reset either.
///
/// [hive] is only for tests, which open the file as a different build would.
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

/// Copies box [name]'s file into `backups/corrupt/`. Returns the copy, or null
/// when there was nothing to copy.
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
