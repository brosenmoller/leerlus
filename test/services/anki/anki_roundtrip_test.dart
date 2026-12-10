import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leerlus/services/anki/anki_export.dart';
import 'package:leerlus/services/anki/anki_import.dart';
import 'package:leerlus/utils/image_storage.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

final _png = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10, 1, 2, 3]);
final _pngName = hashedImageName(_png, 'pic.png');

Map<String, dynamic> _question(String id, String type, Map config,
        {String text = 'Q', String? explanation, Map? occlusion}) =>
    {
      'id': id,
      'questionVariants': [text, 'variant'],
      'answerType': type,
      'imagePath': null,
      'imagePathVariants': null,
      'explanation': explanation,
      // ignore: use_null_aware_elements
      if (occlusion != null) 'occlusionConfig': occlusion,
      '${type == 'typed' ? 'typedAnswer' : type}Config': config,
    };

Map<String, dynamic> _content() => {
      'folders': [
        {'id': 'f1', 'parentFolderId': null, 'title': 'Lang', 'imagePath': null},
        {'id': 'f2', 'parentFolderId': 'f1', 'title': 'Dutch', 'imagePath': null},
        // Outside the export: its quiz's deck starts at the quiz.
      ],
      'quizzes': [
        {
          'id': 'z1',
          'folderId': 'f2',
          'title': 'Words',
          'questionIds': [
            'flash', 'both', 'typed', 'mc', 'set', 'sort', 'map', 'click',
            'occl',
          ],
        },
        {
          'id': 'z2',
          'folderId': 'missing-folder',
          'title': 'Loose',
          // 'flash' again: one note, in its first quiz's deck.
          'questionIds': ['flash', 'loose'],
        },
      ],
      'questions': [
        _question('flash', 'flashcard', {
          'frontText': 'huis',
          'backText': 'house',
          'backImagePath': _pngName,
        }, explanation: 'A **noun**.'),
        _question('both', 'flashcard',
            {'frontText': 'kat', 'backText': 'cat', 'randomizeSides': true}),
        _question('typed', 'typed', {
          'acceptedAnswers': ['dog', 'hound'],
        }, text: 'hond'),
        _question('mc', 'multipleChoice', {
          'options': ['red', 'blue'],
          'correctIndices': [1],
        }, text: 'Sky?'),
        _question('set', 'set', {
          'answers': ['a', 'b'],
        }),
        _question('sort', 'sorting', {
          'items': ['1', '2'],
        }),
        _question('map', 'mapRegion', {'regionId': 'x'}),
        _question('click', 'imageClick', {'correctAreas': []}),
        _question('occl', 'flashcard', {'frontText': 'x', 'backText': 'y'},
            occlusion: {'v': 2, 'perImage': {}}),
        _question('loose', 'flashcard', {'frontText': 'l', 'backText': 'm'}),
      ],
    };

void main() {
  late Directory temp;
  late String mediaDir;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('anki_test');
    mediaDir = p.join(temp.path, 'media');
    Directory(mediaDir).createSync();
  });
  tearDown(() => temp.deleteSync(recursive: true));

  Map<String, dynamic> import(Uint8List bytes) => convertAnkiPackage(bytes,
      tempDir: temp.path, mediaDir: mediaDir, fallbackTitle: 'Flashcard');

  Map byId(Map<String, dynamic> content, String id) =>
      (content['questions'] as List).cast<Map>().firstWhere((q) => q['id'] == id);

  test('plan converts what Anki can hold and counts the rest', () {
    final plan = planAnkiExport(_content());
    expect(plan.skipped, {
      AnkiSkipReason.mapRegion: 1,
      AnkiSkipReason.imageClick: 1,
      AnkiSkipReason.occlusion: 1,
    });
    expect(plan.notes.map((n) => n.guid),
        ['flash', 'both', 'typed', 'mc', 'set', 'sort', 'loose']);
    expect(plan.notes.first.deck, 'Lang::Dutch::Words');
    expect(plan.notes.last.deck, 'Loose');
    expect(plan.media, {_pngName});

    final mc = plan.notes.firstWhere((n) => n.guid == 'mc');
    expect(mc.fields[0], 'Sky?<br><br>A. red<br>B. blue');
    expect(mc.fields[1], 'B. blue');
    final sort = plan.notes.firstWhere((n) => n.guid == 'sort');
    expect(sort.fields[1], '<ol><li>1</li><li>2</li></ol>');
  });

  test('an exported .apkg imports back', () {
    final plan = planAnkiExport(_content());
    final bytes = buildApkg(plan.notes, {_pngName: _png}, temp.path);
    final content = import(bytes);

    expect(content['skipped'], 0);
    final folders = (content['folders'] as List).cast<Map>();
    expect(folders.map((f) => f['title']).toSet(), {'Lang', 'Dutch'});
    final quizzes = (content['quizzes'] as List).cast<Map>();
    expect(quizzes.map((q) => q['title']).toSet(), {'Words', 'Loose'});
    expect(quizzes.any((q) => q['title'] == 'Default'), isFalse);

    final flash = byId(content, ankiId('flash:0'));
    expect(flash['answerType'], 'flashcard');
    expect(flash['flashcardConfig']['frontText'], 'huis');
    expect(flash['flashcardConfig']['backText'], startsWith('house'));
    expect(flash['flashcardConfig']['backText'], contains('A noun.'));
    expect(flash['flashcardConfig']['backImagePath'], _pngName);
    expect(File(p.join(mediaDir, _pngName)).readAsBytesSync(), _png);

    // Both directions: two cards, the second asking the back.
    final reverse = byId(content, ankiId('both:1'));
    expect(reverse['flashcardConfig']['frontText'], 'cat');
    expect(reverse['flashcardConfig']['backText'], 'kat');

    final typed = byId(content, ankiId('typed:0'));
    expect(typed['answerType'], 'typed');
    expect(typed['questionVariants'], ['hond']);
    expect(typed['typedAnswerConfig'], {
      'acceptedAnswers': ['dog'],
    });
    expect(typed['explanation'], 'hound');
  });

  test('a modern (schema 18, zstd) package imports', () {
    final bytes = _modernPackage();
    final content = import(bytes);
    expect(content['skipped'], 0);
    final quiz = (content['quizzes'] as List).cast<Map>().single;
    expect(quiz['title'], 'Child');
    expect((content['folders'] as List).cast<Map>().single['title'], 'Parent');

    final card = byId(content, ankiId('guid1:0'));
    expect(card['flashcardConfig']['frontText'], 'front');
    expect(card['flashcardConfig']['backText'], 'back');
    expect(card['flashcardConfig']['frontImagePath'],
        hashedImageName(_png, 'img.png'));

    final cloze = byId(content, ankiId('guid2:1'));
    expect(cloze['flashcardConfig']['frontText'], 'a [...]');
    expect(cloze['flashcardConfig']['backText'], 'a [b]');
  });

  test('a file that is not a package fails clearly', () {
    expect(() => import(Uint8List.fromList(utf8.encode('nope'))),
        throwsA(isA<Object>()));
  });
}

// ── A hand-built Anki 2.1.50+ package ────────────────────────────────────

List<int> _varint(int v) {
  final out = <int>[];
  while (v >= 0x80) {
    out.add((v & 0x7f) | 0x80);
    v >>= 7;
  }
  out.add(v);
  return out;
}

List<int> _len(int field, List<int> bytes) =>
    [..._varint((field << 3) | 2), ..._varint(bytes.length), ...bytes];
List<int> _str(int field, String s) => _len(field, utf8.encode(s));
List<int> _int(int field, int v) => [..._varint(field << 3), ..._varint(v)];

Uint8List _modernPackage() {
  final dir = Directory.systemTemp.createTempSync('anki21b');
  final path = p.join(dir.path, 'c.db');
  final db = sqlite3.open(path);
  db.createCollation(
      name: 'unicase',
      function: (a, b) => (a ?? '').toLowerCase().compareTo((b ?? '').toLowerCase()));
  db.execute('''
    CREATE TABLE notetypes (id integer primary key, name text COLLATE unicase,
      mtime_secs integer, usn integer, config blob);
    CREATE TABLE fields (ntid integer, ord integer, name text COLLATE unicase,
      config blob);
    CREATE TABLE templates (ntid integer, ord integer, name text COLLATE unicase,
      mtime_secs integer, usn integer, config blob);
    CREATE TABLE decks (id integer primary key, name text COLLATE unicase,
      mtime_secs integer, usn integer, common blob, kind blob);
    CREATE TABLE notes (id integer primary key, guid text, mid integer,
      mod integer, usn integer, tags text, flds text, sfld text, csum integer,
      flags integer, data text);
    CREATE TABLE cards (id integer primary key, nid integer, did integer,
      ord integer, mod integer, usn integer, type integer, queue integer,
      due integer, ivl integer, factor integer, reps integer, lapses integer,
      left integer, odue integer, odid integer, flags integer, data text);
  ''');
  final none = Uint8List(0);
  db.execute("INSERT INTO notetypes VALUES (10, 'Basic', 0, 0, ?)",
      [Uint8List.fromList(_int(1, 0))]);
  db.execute("INSERT INTO notetypes VALUES (11, 'Cloze', 0, 0, ?)",
      [Uint8List.fromList(_int(1, 1))]);
  for (final (nt, ord, name) in [
    (10, 0, 'Front'),
    (10, 1, 'Back'),
    (11, 0, 'Text'),
  ]) {
    db.execute('INSERT INTO fields VALUES (?, ?, ?, ?)', [nt, ord, name, none]);
  }
  db.execute("INSERT INTO templates VALUES (10, 0, 'Card 1', 0, 0, ?)", [
    Uint8List.fromList([
      ..._str(1, '{{Front}}'),
      ..._str(2, '{{FrontSide}}<hr id=answer>{{Back}}'),
    ]),
  ]);
  db.execute("INSERT INTO templates VALUES (11, 0, 'Cloze', 0, 0, ?)", [
    Uint8List.fromList([
      ..._str(1, '{{cloze:Text}}'),
      ..._str(2, '{{cloze:Text}}'),
    ]),
  ]);
  db.execute("INSERT INTO decks VALUES (1, 'Default', 0, 0, ?, ?)", [none, none]);
  db.execute('INSERT INTO decks VALUES (5, ?, 0, 0, ?, ?)',
      ['Parent\x1fChild', none, none]);
  db.execute("INSERT INTO notes VALUES (1, 'guid1', 10, 0, 0, '', ?, '', 0, 0, '')",
      ['front<img src="img.png">\x1fback']);
  db.execute("INSERT INTO notes VALUES (2, 'guid2', 11, 0, 0, '', ?, '', 0, 0, '')",
      ['a {{c2::b}}']);
  db.execute("INSERT INTO cards VALUES (1, 1, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '')");
  db.execute("INSERT INTO cards VALUES (2, 2, 5, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '')");
  db.dispose();

  final zstd = ZstdEncoder();
  final manifest = _len(1, _str(1, 'img.png'));
  final archive = Archive()
    // The dummy legacy collection modern exports carry, which must be ignored.
    ..addFile(ArchiveFile.bytes('collection.anki2', [1, 2, 3]))
    ..addFile(ArchiveFile.bytes(
        'collection.anki21b', zstd.encodeBytes(File(path).readAsBytesSync())))
    ..addFile(ArchiveFile.bytes('media', zstd.encodeBytes(manifest)))
    ..addFile(ArchiveFile.bytes('0', zstd.encodeBytes(_png)));
  final bytes = ZipEncoder().encodeBytes(archive);
  dir.deleteSync(recursive: true);
  return bytes;
}
