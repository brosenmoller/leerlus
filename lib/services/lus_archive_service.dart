import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

import 'package:leerlus/utils/image_storage.dart';
import 'package:leerlus/utils/media_paths.dart';

class LusArchiveException implements Exception {
  final String message;
  const LusArchiveException(this.message);
  @override
  String toString() => 'LusArchiveException: $message';
}

/// Thrown by [CancellableLusEncode.result] and [CancellableLusDecode.result]
/// after a cancel.
class LusEncodeCancelled implements Exception {
  const LusEncodeCancelled();
  @override
  String toString() => 'LusEncodeCancelled';
}

/// A cancellable ZIP encode in a background isolate. [result] gives the file's
/// bytes.
class CancellableLusEncode {
  final Isolate _isolate;
  final ReceivePort _port;
  final Completer<Uint8List> _completer = Completer<Uint8List>();
  bool _done = false;

  CancellableLusEncode._(this._isolate, this._port) {
    _port.listen((message) {
      if (_done) return;
      _done = true;
      _port.close();
      _isolate.kill(priority: Isolate.immediate);
      if (message is Uint8List) {
        _completer.complete(message);
      } else if (message is List && message.length == 2 && message[0] == '_e') {
        _completer.completeError(LusArchiveException(message[1].toString()));
      } else {
        _completer.completeError(
          const LusArchiveException('Unexpected encode result'),
        );
      }
    });
  }

  Future<Uint8List> get result => _completer.future;

  /// Kills the isolate. No-op once finished.
  void cancel() {
    if (_done) return;
    _done = true;
    _port.close();
    _isolate.kill(priority: Isolate.immediate);
    _completer.completeError(const LusEncodeCancelled());
  }

  /// Encodes [entries] (path -> bytes).
  static Future<CancellableLusEncode> start(Map<String, Uint8List> entries) =>
      run(() => encodeZip(entries));

  /// Runs [work], which builds the file's bytes. Used by the `.apkg` export.
  static Future<CancellableLusEncode> run(Uint8List Function() work) async {
    final port = ReceivePort();
    final isolate = await Isolate.spawn(
      _encodeIsolateEntry,
      [port.sendPort, work],
    );
    return CancellableLusEncode._(isolate, port);
  }
}

/// Sends back the bytes, or an error marker.
void _encodeIsolateEntry(List<dynamic> args) {
  final SendPort sendPort = args[0] as SendPort;
  final work = args[1] as Uint8List Function();
  try {
    sendPort.send(work());
  } catch (e) {
    sendPort.send(['_e', e.toString()]);
  }
}

/// Shared by `.lus` and `.apkg`.
Uint8List encodeZip(Map<String, Uint8List> entries) {
  final archive = Archive();
  entries.forEach((name, bytes) {
    archive.addFile(ArchiveFile.bytes(name, bytes));
  });
  return ZipEncoder().encodeBytes(archive);
}

/// Throws on damaged data; archive 4 only reports errors when asked to.
Archive decodeZip(List<int> bytes) =>
    ZipDecoder().decodeBytes(bytes, throwOnError: true);

/// A cancellable ZIP decode in a background isolate. [result] gives the
/// `content.json` map.
class CancellableLusDecode {
  final Isolate _isolate;
  final ReceivePort _port;
  final Completer<Map<String, dynamic>> _completer =
      Completer<Map<String, dynamic>>();
  bool _done = false;

  CancellableLusDecode._(this._isolate, this._port) {
    _port.listen((message) {
      if (_done) return;
      _done = true;
      _port.close();
      _isolate.kill(priority: Isolate.immediate);
      if (message is List && message.length == 2 && message[0] == '_e') {
        _completer.completeError(LusArchiveException(message[1].toString()));
      } else if (message is Map) {
        _completer.complete(Map<String, dynamic>.from(message));
      } else {
        _completer.completeError(
          const LusArchiveException('Unexpected decode result'),
        );
      }
    });
  }

  Future<Map<String, dynamic>> get result => _completer.future;

  /// Kills the isolate. No-op once finished.
  void cancel() {
    if (_done) return;
    _done = true;
    _port.close();
    _isolate.kill(priority: Isolate.immediate);
    _completer.completeError(const LusEncodeCancelled());
  }

  /// Decodes [lusBytes] and extracts its media. The directory is resolved here,
  /// since plugins only work on the main isolate.
  static Future<CancellableLusDecode> start(Uint8List lusBytes) {
    final imgDir = contentDir.path;
    return run(() => LusArchiveService.decodeAndLocalize(lusBytes, imgDir));
  }

  /// Runs [work], which returns a map in the `content.json` shape with its
  /// media already stored. Used by the Anki and text importers. The error is
  /// the exception's `toString()` or [LusArchiveException.message].
  static Future<CancellableLusDecode> run(
      Map<String, dynamic> Function() work) async {
    final port = ReceivePort();
    final isolate = await Isolate.spawn(
      _decodeIsolateEntry,
      [port.sendPort, work],
    );
    return CancellableLusDecode._(isolate, port);
  }
}

/// Sends back the content map, or an error marker.
void _decodeIsolateEntry(List<dynamic> args) {
  final SendPort sendPort = args[0] as SendPort;
  final work = args[1] as Map<String, dynamic> Function();
  try {
    sendPort.send(work());
  } on LusArchiveException catch (e) {
    sendPort.send(['_e', e.message]);
  } catch (e) {
    sendPort.send(['_e', e.toString()]);
  }
}

/// Packs and unpacks `.lus` files, which are ZIPs containing:
/// - content.json: the export JSON, with media as basenames
/// - images/: the media files
class LusArchiveService {
  /// `content.json` plus every referenced media file. Encoding is separate (see
  /// [CancellableLusEncode]), so it can run in an isolate.
  static Future<Map<String, Uint8List>> gatherEntries(
    Map<String, dynamic> contentJson,
  ) async {
    final normalized = _normalizeImagePaths(contentJson);
    final basenames = _collectImageBasenames(contentJson);
    final imgDir = contentDir.path;

    final entries = <String, Uint8List>{};
    entries['content.json'] = Uint8List.fromList(
      const Utf8Encoder().convert(
        const JsonEncoder.withIndent('  ').convert(normalized),
      ),
    );

    for (final name in basenames) {
      final file = File(p.join(imgDir, name));
      if (!await file.exists()) continue;
      entries['images/$name'] = await file.readAsBytes();
    }

    return entries;
  }

  /// Extracts the media into [imgDir], skipping existing files, and returns the
  /// `content.json` map. Synchronous, for use in an isolate.
  static Map<String, dynamic> decodeAndLocalize(
    Uint8List lusBytes,
    String imgDir,
  ) {
    late final Archive archive;
    try {
      archive = decodeZip(lusBytes);
    } catch (_) {
      throw const LusArchiveException('Not a valid .lus archive');
    }

    final contentEntry = archive.findFile('content.json');
    if (contentEntry == null) {
      throw const LusArchiveException('Archive is missing content.json');
    }

    final contentJson = jsonDecode(
      const Utf8Decoder().convert(contentEntry.content),
    ) as Map<String, dynamic>;

    for (final entry in archive) {
      if (!entry.name.startsWith('images/')) continue;
      final safeName = p.basename(entry.name);
      if (safeName.isEmpty) continue;
      final localFile = File(p.join(imgDir, safeName));
      if (localFile.existsSync()) continue;
      localFile.writeAsBytesSync(entry.content);
    }

    // Older archives may carry absolute paths.
    return _normalizeImagePaths(contentJson);
  }

  static bool _isUserPath(String? path) => path != null && path.isNotEmpty;

  static String? _normalizePath(String? path) =>
      _isUserPath(path) ? p.basename(path!) : path;

  static Set<String> _collectImageBasenames(Map<String, dynamic> json) {
    final names = <String>{};

    void add(String? path) {
      if (_isUserPath(path)) names.add(p.basename(path!));
    }

    for (final f in (json['folders'] as List? ?? [])) {
      add((f as Map)['imagePath'] as String?);
    }
    for (final q in (json['quizzes'] as List? ?? [])) {
      add((q as Map)['imagePath'] as String?);
    }
    for (final q in (json['questions'] as List? ?? [])) {
      final qm = q as Map;
      add(qm['imagePath'] as String?);
      for (final v in (qm['imagePathVariants'] as List? ?? [])) {
        add(v as String?);
      }
      flashcardConfigMediaPaths(qm['flashcardConfig']).forEach(add);
    }

    return names;
  }

  static Map<String, dynamic> _normalizeImagePaths(Map<String, dynamic> json) {
    return {
      ...json,
      'folders': (json['folders'] as List? ?? []).map((f) {
        final m = Map<String, dynamic>.from(f as Map);
        m['imagePath'] = _normalizePath(m['imagePath'] as String?);
        return m;
      }).toList(),
      'quizzes': (json['quizzes'] as List? ?? []).map((q) {
        final m = Map<String, dynamic>.from(q as Map);
        m['imagePath'] = _normalizePath(m['imagePath'] as String?);
        return m;
      }).toList(),
      'questions': (json['questions'] as List? ?? []).map((q) {
        final m = Map<String, dynamic>.from(q as Map);
        m['imagePath'] = _normalizePath(m['imagePath'] as String?);
        m['imagePathVariants'] = (m['imagePathVariants'] as List?)
            ?.map((v) => _normalizePath(v as String?))
            .toList();
        final fc = m['flashcardConfig'] as Map?;
        if (fc != null) {
          m['flashcardConfig'] = mapFlashcardMediaPaths(
              Map<String, dynamic>.from(fc), _normalizePath);
        }
        return m;
      }).toList(),
    };
  }

}
