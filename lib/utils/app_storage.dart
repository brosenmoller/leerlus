import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Directory of the database and Hive boxes: %AppData%\Roaming\<app> on
/// Windows, the documents directory elsewhere. Debug builds use a `debug`
/// subdirectory, so they never touch live data.
Future<Directory> getAppStorageDir() async {
  final base = Platform.isWindows
      ? await getApplicationSupportDirectory()
      : await getApplicationDocumentsDirectory();

  final dir = kDebugMode ? Directory(p.join(base.path, 'debug')) : base;

  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }

  return dir;
}
