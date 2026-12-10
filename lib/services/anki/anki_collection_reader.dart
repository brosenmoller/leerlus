import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'package:leerlus/services/lus_archive_service.dart';

/// Thrown when a file is not an Anki package Leerlus can read.
class AnkiFormatException implements Exception {
  final String message;
  const AnkiFormatException(this.message);
  @override
  String toString() => message;
}

class AnkiTemplate {
  final String name;
  final int ord;
  final String qfmt;
  final String afmt;
  const AnkiTemplate(this.name, this.ord, this.qfmt, this.afmt);
}

class AnkiNotetype {
  final int id;
  final String name;
  final bool isCloze;
  final List<String> fields;
  final List<AnkiTemplate> templates;
  const AnkiNotetype({
    required this.id,
    required this.name,
    required this.isCloze,
    required this.fields,
    required this.templates,
  });
}

class AnkiNote {
  final int id;
  final String guid;
  final int notetypeId;
  final List<String> fields;
  const AnkiNote(this.id, this.guid, this.notetypeId, this.fields);
}

class AnkiCard {
  final int noteId;
  final int deckId;
  final int ord;
  const AnkiCard(this.noteId, this.deckId, this.ord);
}

/// The parts of an Anki collection the importer needs, read out of an
/// `.apkg` or `.colpkg` (both are the same container: a ZIP with the SQLite
/// collection, a media manifest and numbered media files).
class AnkiCollection {
  final Map<int, AnkiNotetype> notetypes;

  /// Deck id → full name, levels joined with `::`.
  final Map<int, String> decks;
  final Map<int, AnkiNote> notes;

  /// In the order Anki stores them (card id, i.e. creation order).
  final List<AnkiCard> cards;
  final Archive _archive;

  /// Media filename → its ZIP entry name.
  final Map<String, String> _media;

  AnkiCollection._(
    this.notetypes,
    this.decks,
    this.notes,
    this.cards,
    this._archive,
    this._media,
  );

  bool hasMedia(String name) => _media.containsKey(name);

  /// The bytes of the media file Anki knows as [name], or null when the
  /// package does not carry it. Modern packages zstd-compress every file.
  Uint8List? mediaBytes(String name) {
    final entryName = _media[name];
    if (entryName == null) return null;
    final entry = _archive.findFile(entryName);
    if (entry == null) return null;
    final bytes = entry.content;
    return _isZstd(bytes) ? _unzstd(bytes) : bytes;
  }

  /// Reads the package [bytes]. [tempDir] holds the extracted SQLite file
  /// while it is read (sqlite3 needs a real file); it is deleted afterwards.
  static AnkiCollection read(Uint8List bytes, String tempDir) {
    final Archive archive;
    try {
      archive = decodeZip(bytes);
    } catch (_) {
      throw const AnkiFormatException('Not a valid Anki package');
    }

    // Modern exports also carry a dummy collection.anki2 that only says
    // "please update Anki", so the newest format present wins.
    Uint8List? dbBytes;
    final modern = archive.findFile('collection.anki21b');
    if (modern != null) {
      dbBytes = _unzstd(modern.content);
    } else {
      dbBytes = (archive.findFile('collection.anki21') ??
              archive.findFile('collection.anki2'))
          ?.content;
    }
    if (dbBytes == null) {
      throw const AnkiFormatException('The package holds no Anki collection');
    }

    final media = _readMediaManifest(archive.findFile('media')?.content);

    final dir = Directory(tempDir)..createSync(recursive: true);
    final dbFile = File(p.join(
        dir.path, 'anki_${DateTime.now().microsecondsSinceEpoch}.sqlite'));
    dbFile.writeAsBytesSync(dbBytes, flush: true);
    final db = sqlite3.open(dbFile.path, mode: OpenMode.readOnly);
    try {
      // Schema 18 declares its name columns `COLLATE unicase`, an Anki
      // extension; without it any statement touching them fails.
      db.createCollation(
        name: 'unicase',
        function: (a, b) =>
            (a ?? '').toLowerCase().compareTo((b ?? '').toLowerCase()),
      );
      final modernSchema = db
          .select("SELECT 1 FROM sqlite_master WHERE type = 'table' "
              "AND name = 'notetypes'")
          .isNotEmpty;
      final notetypes =
          modernSchema ? _notetypesV18(db) : _notetypesV11(db);
      final decks = modernSchema ? _decksV18(db) : _decksV11(db);

      final notes = <int, AnkiNote>{};
      for (final row in db.select('SELECT id, guid, mid, flds FROM notes')) {
        final id = row['id'] as int;
        notes[id] = AnkiNote(
          id,
          row['guid'] as String,
          row['mid'] as int,
          (row['flds'] as String).split('\x1f'),
        );
      }
      final cards = [
        for (final row
            in db.select('SELECT nid, did, ord FROM cards ORDER BY id'))
          AnkiCard(row['nid'] as int, row['did'] as int, row['ord'] as int),
      ];
      return AnkiCollection._(notetypes, decks, notes, cards, archive, media);
    } on SqliteException catch (e) {
      throw AnkiFormatException('Unreadable Anki collection: ${e.message}');
    } finally {
      db.dispose();
      try {
        dbFile.deleteSync();
      } catch (_) {}
    }
  }

  // ── Schema 11 (collection.anki2 / .anki21): JSON in the col row ─────────

  static Map<int, AnkiNotetype> _notetypesV11(Database db) {
    final row = db.select('SELECT models FROM col').first;
    final models = jsonDecode(row['models'] as String) as Map<String, dynamic>;
    final result = <int, AnkiNotetype>{};
    for (final m in models.values) {
      final model = m as Map<String, dynamic>;
      final flds = [...(model['flds'] as List).cast<Map<String, dynamic>>()]
        ..sort((a, b) => (a['ord'] as int).compareTo(b['ord'] as int));
      final tmpls = [...(model['tmpls'] as List).cast<Map<String, dynamic>>()]
        ..sort((a, b) => (a['ord'] as int).compareTo(b['ord'] as int));
      final id = _asInt(model['id']);
      result[id] = AnkiNotetype(
        id: id,
        name: model['name'] as String? ?? '',
        isCloze: model['type'] == 1,
        fields: [for (final f in flds) f['name'] as String],
        templates: [
          for (final t in tmpls)
            AnkiTemplate(t['name'] as String? ?? '', t['ord'] as int,
                t['qfmt'] as String? ?? '', t['afmt'] as String? ?? ''),
        ],
      );
    }
    return result;
  }

  static Map<int, String> _decksV11(Database db) {
    final row = db.select('SELECT decks FROM col').first;
    final decks = jsonDecode(row['decks'] as String) as Map<String, dynamic>;
    return {
      for (final d in decks.values)
        _asInt((d as Map)['id']): d['name'] as String,
    };
  }

  // ── Schema 18 (collection.anki21b): tables with protobuf configs ────────

  static Map<int, AnkiNotetype> _notetypesV18(Database db) {
    final fields = <int, List<String>>{};
    for (final row in db.select('SELECT ntid, ord, name FROM fields')) {
      final list = fields.putIfAbsent(row['ntid'] as int, () => []);
      final ord = row['ord'] as int;
      while (list.length <= ord) {
        list.add('');
      }
      list[ord] = row['name'] as String;
    }
    final templates = <int, List<AnkiTemplate>>{};
    for (final row
        in db.select('SELECT ntid, ord, name, config FROM templates')) {
      // CardTemplate.Config: q_format = 1, a_format = 2.
      final config = _Proto.parse(row['config'] as Uint8List);
      templates.putIfAbsent(row['ntid'] as int, () => []).add(AnkiTemplate(
            row['name'] as String,
            row['ord'] as int,
            config.string(1),
            config.string(2),
          ));
    }
    final result = <int, AnkiNotetype>{};
    for (final row in db.select('SELECT id, name, config FROM notetypes')) {
      final id = row['id'] as int;
      // Notetype.Config: kind = 1 (0 normal, 1 cloze).
      final config = _Proto.parse(row['config'] as Uint8List);
      result[id] = AnkiNotetype(
        id: id,
        name: row['name'] as String,
        isCloze: config.integer(1) == 1,
        fields: fields[id] ?? const [],
        templates: (templates[id] ?? [])
          ..sort((a, b) => a.ord.compareTo(b.ord)),
      );
    }
    return result;
  }

  static Map<int, String> _decksV18(Database db) => {
        for (final row in db.select('SELECT id, name FROM decks'))
          row['id'] as int:
              (row['name'] as String).replaceAll('\x1f', '::'),
      };

  // ── Media manifest ──────────────────────────────────────────────────────

  /// Legacy packages map ZIP entry → filename as JSON (`{"0": "a.jpg"}`).
  /// Modern ones store a zstd protobuf `MediaEntries` whose list index is the
  /// ZIP entry name (unless an entry carries `legacy_zip_filename`, 255).
  static Map<String, String> _readMediaManifest(Uint8List? bytes) {
    if (bytes == null || bytes.isEmpty) return {};
    if (!_isZstd(bytes)) {
      try {
        final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
        return {for (final e in json.entries) e.value as String: e.key};
      } catch (_) {
        return {};
      }
    }
    final manifest = _Proto.parse(_unzstd(bytes));
    final result = <String, String>{};
    var index = 0;
    for (final raw in manifest.all(1)) {
      if (raw is! Uint8List) continue;
      final entry = _Proto.parse(raw);
      final legacy = entry.integerOrNull(255);
      result[entry.string(1)] = '${legacy ?? index}';
      index++;
    }
    return result;
  }
}

int _asInt(Object? v) => v is int ? v : int.parse(v.toString());

bool _isZstd(List<int> b) =>
    b.length >= 4 && b[0] == 0x28 && b[1] == 0xB5 && b[2] == 0x2F &&
    b[3] == 0xFD;

Uint8List _unzstd(List<int> bytes) {
  try {
    return ZstdDecoder().decodeBytes(bytes, throwOnError: true);
  } catch (e) {
    throw AnkiFormatException('Could not decompress the Anki package: $e');
  }
}

/// Just enough protobuf to read Anki's config blobs: varints and
/// length-delimited fields, keyed by field number. Fixed-width fields are
/// skipped.
class _Proto {
  final Map<int, List<Object>> _fields;
  _Proto._(this._fields);

  static _Proto parse(Uint8List b) {
    final fields = <int, List<Object>>{};
    var i = 0;
    int varint() {
      var result = 0;
      var shift = 0;
      while (i < b.length) {
        final byte = b[i++];
        result |= (byte & 0x7f) << shift;
        if (byte & 0x80 == 0) break;
        shift += 7;
      }
      return result;
    }

    while (i < b.length) {
      final key = varint();
      final field = key >> 3;
      switch (key & 7) {
        case 0:
          fields.putIfAbsent(field, () => []).add(varint());
        case 1:
          i += 8;
        case 2:
          final len = varint();
          final end = (i + len).clamp(0, b.length);
          fields.putIfAbsent(field, () => []).add(
              Uint8List.sublistView(b, i, end));
          i = end;
        case 5:
          i += 4;
        default:
          return _Proto._(fields); // groups or garbage: stop reading
      }
    }
    return _Proto._(fields);
  }

  List<Object> all(int field) => _fields[field] ?? const [];

  String string(int field) {
    final v = _fields[field]?.first;
    return v is Uint8List ? utf8.decode(v, allowMalformed: true) : '';
  }

  int? integerOrNull(int field) {
    final v = _fields[field]?.first;
    return v is int ? v : null;
  }

  int integer(int field) => integerOrNull(field) ?? 0;
}
