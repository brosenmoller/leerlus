import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/painting.dart';
import 'package:path/path.dart' as p;

import 'package:leerlus/models/media_kind.dart';
import 'package:leerlus/utils/app_storage.dart';

/// Storage of user media. Stored values are bare filenames carrying a content
/// hash (see [hashedImageName]), so they are unique and valid on every device.

Directory? _contentDir;

/// Await in `main()` before any widget renders, since [imageProviderFor] is
/// synchronous. Inside [getAppStorageDir], so debug builds have their own.
Future<Directory> initContentDir() async {
  final existing = _contentDir;
  if (existing != null) return existing;
  final base = await getAppStorageDir();
  final dir = Directory(p.join(base.path, 'content'));
  if (!dir.existsSync()) dir.createSync(recursive: true);
  return _contentDir = dir;
}

/// Throws before [initContentDir] has completed.
Directory get contentDir {
  final dir = _contentDir;
  if (dir == null) {
    throw StateError('initContentDir() must be awaited before use');
  }
  return dir;
}

/// Absolute paths pass through, so editors can preview a pick before it is
/// stored.
File mediaFileFor(String name) =>
    p.isAbsolute(name) ? File(name) : File(p.join(contentDir.path, name));

/// Shared by [AppImage] and eviction, which need the same cache key.
ImageProvider imageProviderFor(String name) => FileImage(mediaFileFor(name));

final _hashSuffix = RegExp(r'_[0-9a-f]{8}$');

/// `photo.png` -> `photo_1a2b3c4d.png`, by content, so different files never
/// share a name. Replaces an existing hash suffix, which makes it idempotent.
String hashedImageName(List<int> bytes, String originalName) {
  final ext = p.extension(originalName);
  final base = p
      .basenameWithoutExtension(originalName)
      .replaceFirst(_hashSuffix, '');
  final digest = md5.convert(bytes).toString().substring(0, 8);
  return '${base}_$digest$ext';
}

/// Returns the stored filename, or null if the copy failed.
Future<String?> copyMediaIntoStorage(String sourcePath) async {
  try {
    final bytes = await File(sourcePath).readAsBytes();
    final name = hashedImageName(bytes, p.basename(sourcePath));
    final dest = File(p.join(contentDir.path, name));
    // The same name means the same content.
    if (!dest.existsSync() || dest.lengthSync() != bytes.length) {
      await dest.writeAsBytes(bytes, flush: true);
    }
    await evictImageCache(name);
    return name;
  } catch (_) {
    return null;
  }
}

/// For the cover-art picker, which only takes images.
Future<String?> copyImageIntoStorage(String sourcePath) =>
    copyMediaIntoStorage(sourcePath);

/// Drops the cached bitmap of [name]. `FileImage` is keyed on the path alone,
/// so call this whenever the bytes at a path change.
Future<void> evictImageCache(String? name) async {
  if (name == null || name.isEmpty) return;
  // Audio and video never enter the image cache.
  if (!mediaKindOf(name).isImage) return;
  try {
    await imageProviderFor(name).evict();
  } catch (_) {}
}

/// False for a pick that is not saved yet: its absolute path is the user's own
/// file and must not be deleted.
bool isStoredMedia(String? name) =>
    name != null && name.isNotEmpty && !p.isAbsolute(name);

/// Also evicts the cached bitmap. Silent if the file is already gone.
Future<void> deleteAppImageFile(String name) async {
  try {
    final file = mediaFileFor(name);
    if (file.existsSync()) await file.delete();
  } catch (_) {}
  await evictImageCache(name);
}

/// In bytes; null if unreadable.
Future<int?> mediaFileSize(String sourcePath) async {
  try {
    return await File(sourcePath).length();
  } catch (_) {
    return null;
  }
}

/// The picker warns above this size, since large files slow down sync and bloat
/// exports.
const largeMediaWarningBytes = 25 * 1024 * 1024;
