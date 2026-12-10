import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'package:leerlus/models/answer_type.dart';
import 'package:leerlus/models/media_kind.dart';
import 'package:leerlus/services/anki/anki_html.dart';
import 'package:leerlus/services/lus_archive_service.dart';

/// Why a question is left out of an Anki export.
enum AnkiSkipReason { mapRegion, imageClick, external, occlusion, unknown }

/// The note types Leerlus writes. Their ids are fixed so a second export
/// reuses the note types the first one created in Anki.
enum AnkiExportModel {
  basic(1735600000101, 'Leerlus Basic'),
  bothDirections(1735600000102, 'Leerlus Basic (both directions)'),
  typed(1735600000103, 'Leerlus Typed');

  final int id;
  final String modelName;
  const AnkiExportModel(this.id, this.modelName);
}

class AnkiExportNote {
  /// The Leerlus question id, so importing into Anki again updates the note.
  final String guid;
  final AnkiExportModel model;

  /// Front, Back, Extra (HTML).
  final List<String> fields;
  final String deck;
  const AnkiExportNote(this.guid, this.model, this.fields, this.deck);
}

/// What an export will write, worked out before anything is saved so the user
/// can be told what is left out.
class AnkiExportPlan {
  final List<AnkiExportNote> notes;
  final Map<AnkiSkipReason, int> skipped;

  /// Stored media filenames the notes reference.
  final Set<String> media;
  const AnkiExportPlan(this.notes, this.skipped, this.media);

  int get skippedCount => skipped.values.fold(0, (a, b) => a + b);
}

/// Converts a content map (the `.lus` `content.json` shape, as
/// `AppDatabase.exportSelectionToJsonMap` returns it) into Anki notes.
///
/// Each quiz becomes a deck named by its folder path (`Folder::Sub::Quiz`). A
/// question in several quizzes becomes one note, in its first quiz's deck.
/// Only the first question variant and the main image are exported. Map, image
/// click and external questions, and any question with image occlusion, have
/// no Anki counterpart and are counted in [AnkiExportPlan.skipped].
AnkiExportPlan planAnkiExport(Map<String, dynamic> content) {
  final folders = {
    for (final f in (content['folders'] as List? ?? []).cast<Map>())
      f['id'] as String: f,
  };
  final questions = {
    for (final q in (content['questions'] as List? ?? []).cast<Map>())
      q['id'] as String: q,
  };

  String deckFor(Map quiz) {
    final parts = <String>[_deckPart(quiz['title'] as String? ?? '')];
    var folderId = quiz['folderId'] as String?;
    final seen = <String>{};
    while (folderId != null && seen.add(folderId)) {
      final folder = folders[folderId];
      if (folder == null) break; // outside the export: the deck starts here
      parts.insert(0, _deckPart(folder['title'] as String? ?? ''));
      folderId = folder['parentFolderId'] as String?;
    }
    return parts.join('::');
  }

  final notes = <AnkiExportNote>[];
  final skipped = <AnkiSkipReason, int>{};
  final media = <String>{};
  final done = <String>{};

  for (final quiz in (content['quizzes'] as List? ?? []).cast<Map>()) {
    final deck = deckFor(quiz);
    for (final qid in (quiz['questionIds'] as List? ?? []).cast<String>()) {
      final q = questions[qid];
      if (q == null || !done.add(qid)) continue;
      final result = _convert(q, media);
      switch (result) {
        case AnkiSkipReason reason:
          skipped[reason] = (skipped[reason] ?? 0) + 1;
        case (AnkiExportModel model, List<String> fields):
          notes.add(AnkiExportNote(qid, model, fields, deck));
      }
    }
  }
  return AnkiExportPlan(notes, skipped, media);
}

String _deckPart(String title) {
  final t = title.replaceAll('::', ':').trim();
  return t.isEmpty ? '-' : t;
}

/// One question as (model, [front, back, extra]) or the reason it is skipped.
Object _convert(Map q, Set<String> media) {
  final type = answerTypeFromName(q['answerType'] as String? ?? '');
  if (type == null) return AnkiSkipReason.unknown;
  // Checked before any media is collected: a map question's image is its
  // .lmap file, which must not end up in the package.
  switch (type) {
    case AnswerType.mapRegion:
      return AnkiSkipReason.mapRegion;
    case AnswerType.imageClick:
      return AnkiSkipReason.imageClick;
    case AnswerType.external:
      return AnkiSkipReason.external;
    default:
      break;
  }
  if (q['occlusionConfig'] != null) return AnkiSkipReason.occlusion;
  final config = Map<String, dynamic>.from(q[type.configJsonKey] as Map? ?? {});

  final variants = (q['questionVariants'] as List?)?.cast<String>() ?? [];
  final questionText = variants.isEmpty ? '' : variants.first;
  final explanation = q['explanation'] as String?;
  final extra = explanation == null || explanation.trim().isEmpty
      ? ''
      : md.markdownToHtml(explanation.trim());

  String face(String? text, String? mediaName) {
    final parts = <String>[];
    if (text != null && text.trim().isNotEmpty) {
      parts.add(textToAnkiHtml(text.trim()));
    }
    if (mediaName != null && mediaName.isNotEmpty) {
      final name = p.basename(mediaName);
      media.add(name);
      parts.add(mediaKindOf(name).isImage
          ? '<img src="${_attr(name)}">'
          : '[sound:$name]');
    }
    return parts.join('<br>');
  }

  String list(List<String> items, {required bool ordered}) {
    final tag = ordered ? 'ol' : 'ul';
    return '<$tag>${items.map((i) => '<li>${textToAnkiHtml(i)}</li>').join()}</$tag>';
  }

  final imagePath = q['imagePath'] as String?;
  final front = face(questionText, imagePath);

  switch (type) {
    case AnswerType.mapRegion:
    case AnswerType.imageClick:
    case AnswerType.external:
      return AnkiSkipReason.unknown; // handled above
    case AnswerType.flashcard:
      final c = config;
      return (
        c['randomizeSides'] == true
            ? AnkiExportModel.bothDirections
            : AnkiExportModel.basic,
        [
          face(c['frontText'] as String?, c['frontImagePath'] as String?),
          face(c['backText'] as String?, c['backImagePath'] as String?),
          extra,
        ],
      );
    case AnswerType.typed:
      final answers =
          (config['acceptedAnswers'] as List? ?? []).cast<String>();
      if (answers.isEmpty) return AnkiSkipReason.unknown;
      final also = answers.length > 1
          ? '<p>${textToAnkiHtml(answers.sublist(1).join(', '))}</p>'
          : '';
      return (
        AnkiExportModel.typed,
        [front, textToAnkiHtml(answers.first), also + extra],
      );
    case AnswerType.multipleChoice:
      final options = (config['options'] as List? ?? []).cast<String>();
      final correct = config['correctIndices'] is List
          ? (config['correctIndices'] as List).cast<int>()
          : [config['correctIndex'] as int? ?? 0];
      String letter(int i) => i < 26 ? String.fromCharCode(65 + i) : '${i + 1}';
      final lines = [
        for (var i = 0; i < options.length; i++)
          '${letter(i)}. ${textToAnkiHtml(options[i])}',
      ];
      final answer = [
        for (final i in correct)
          if (i >= 0 && i < options.length)
            '${letter(i)}. ${textToAnkiHtml(options[i])}',
      ];
      return (
        AnkiExportModel.basic,
        [
          [front, lines.join('<br>')].where((s) => s.isNotEmpty).join('<br><br>'),
          answer.join('<br>'),
          extra,
        ],
      );
    case AnswerType.set:
      final answers = (config['answers'] as List? ?? []).cast<String>();
      return (
        AnkiExportModel.basic,
        [front, list(answers, ordered: false), extra],
      );
    case AnswerType.sorting:
      final items = (config['items'] as List? ?? []).cast<String>();
      return (
        AnkiExportModel.basic,
        [front, list(items, ordered: true), extra],
      );
  }
}

String _attr(String s) =>
    const HtmlEscape(HtmlEscapeMode.attribute).convert(s);

// ── Package writing ──────────────────────────────────────────────────────

/// Builds the `.apkg` bytes for [plan]: a legacy (schema 11)
/// `collection.anki2`, which every Anki version and AnkiDroid/AnkiMobile can
/// import, plus the `media` manifest and numbered media files. [media] holds
/// the bytes of the files in [AnkiExportPlan.media] that exist. Synchronous so
/// it can run in a background isolate; [tempDir] holds the SQLite file while it
/// is built.
Uint8List buildApkg(
  List<AnkiExportNote> notes,
  Map<String, Uint8List> media,
  String tempDir, {
  DateTime? now,
}) {
  final time = now ?? DateTime.now();
  final nowMs = time.millisecondsSinceEpoch;
  final nowS = nowMs ~/ 1000;

  final dir = Directory(tempDir)..createSync(recursive: true);
  final dbFile = File(p.join(dir.path, 'apkg_$nowMs.anki2'));
  if (dbFile.existsSync()) dbFile.deleteSync();
  final db = sqlite3.open(dbFile.path);
  try {
    db.execute(_schema);

    // Every level of every deck, so the hierarchy exists however the
    // importing Anki version treats missing parents.
    final deckNames = <String>{};
    for (final n in notes) {
      final parts = n.deck.split('::');
      for (var i = 1; i <= parts.length; i++) {
        deckNames.add(parts.sublist(0, i).join('::'));
      }
    }
    final deckIds = {for (final name in deckNames) name: _deckId(name)};
    final decks = <String, dynamic>{
      '1': _deckJson(1, 'Default', nowS),
      for (final e in deckIds.entries) '${e.value}': _deckJson(e.value, e.key, nowS),
    };
    final models = {
      for (final m in AnkiExportModel.values) '${m.id}': _modelJson(m, nowS),
    };

    db.execute(
      'INSERT INTO col VALUES (1, ?, ?, ?, 11, 0, 0, 0, ?, ?, ?, ?, ?)',
      [
        nowS,
        nowMs,
        nowMs,
        jsonEncode(_conf),
        jsonEncode(models),
        jsonEncode(decks),
        jsonEncode(_dconf(nowS)),
        '{}',
      ],
    );

    final insertNote = db.prepare(
        'INSERT INTO notes VALUES (?, ?, ?, ?, -1, \'\', ?, ?, ?, 0, \'\')');
    final insertCard = db.prepare('INSERT INTO cards VALUES '
        '(?, ?, ?, ?, ?, -1, 0, 0, ?, 0, 0, 0, 0, 0, 0, 0, 0, \'\')');
    var noteId = nowMs;
    var cardId = nowMs;
    var due = 1;
    db.execute('BEGIN');
    for (final n in notes) {
      noteId++;
      final sortField = ankiHtmlToText(n.fields.first);
      final csum = int.parse(
          sha1.convert(utf8.encode(sortField)).toString().substring(0, 8),
          radix: 16);
      insertNote.execute(
          [noteId, n.guid, n.model.id, nowS, n.fields.join('\x1f'), sortField, csum]);
      final did = deckIds[n.deck]!;
      final cardCount = n.model == AnkiExportModel.bothDirections ? 2 : 1;
      for (var ord = 0; ord < cardCount; ord++) {
        cardId++;
        insertCard.execute([cardId, noteId, did, ord, nowS, due]);
      }
      due++;
    }
    db.execute('COMMIT');
    insertNote.dispose();
    insertCard.dispose();
  } finally {
    db.dispose();
  }

  final entries = <String, Uint8List>{
    'collection.anki2': dbFile.readAsBytesSync(),
  };
  try {
    dbFile.deleteSync();
  } catch (_) {}
  final manifest = <String, String>{};
  var index = 0;
  for (final e in media.entries) {
    entries['$index'] = e.value;
    manifest['$index'] = e.key;
    index++;
  }
  entries['media'] = Uint8List.fromList(utf8.encode(jsonEncode(manifest)));
  return encodeZip(entries);
}

/// A stable positive id per deck name, so re-exporting lands in the same deck.
int _deckId(String name) {
  final digest = md5.convert(utf8.encode(name)).bytes;
  var v = 0;
  for (var i = 0; i < 6; i++) {
    v = (v << 8) | digest[i];
  }
  return 1000000000000 + v % 900000000000;
}

Map<String, dynamic> _deckJson(int id, String name, int mod) => {
      'id': id,
      'name': name,
      'mod': mod,
      'usn': -1,
      'desc': '',
      'dyn': 0,
      'conf': 1,
      'collapsed': false,
      'browserCollapsed': false,
      'extendNew': 10,
      'extendRev': 50,
      'newToday': [0, 0],
      'revToday': [0, 0],
      'lrnToday': [0, 0],
      'timeToday': [0, 0],
    };

const _css = '.card { font-family: arial; font-size: 20px; text-align: center;'
    ' color: black; background-color: white; }\n'
    '.extra { font-size: 16px; margin-top: 1em; opacity: 0.8; }';
const _extra = '{{#Extra}}<div class="extra">{{Extra}}</div>{{/Extra}}';

Map<String, dynamic> _modelJson(AnkiExportModel m, int mod) {
  final templates = switch (m) {
    AnkiExportModel.basic => [
        ('Card 1', '{{Front}}', '{{FrontSide}}\n\n<hr id=answer>\n\n{{Back}}$_extra'),
      ],
    AnkiExportModel.bothDirections => [
        ('Card 1', '{{Front}}', '{{FrontSide}}\n\n<hr id=answer>\n\n{{Back}}$_extra'),
        ('Card 2', '{{Back}}', '{{FrontSide}}\n\n<hr id=answer>\n\n{{Front}}$_extra'),
      ],
    AnkiExportModel.typed => [
        (
          'Card 1',
          '{{Front}}\n\n{{type:Back}}',
          '{{Front}}\n\n<hr id=answer>\n\n{{type:Back}}$_extra',
        ),
      ],
  };
  const fieldNames = ['Front', 'Back', 'Extra'];
  return {
    'id': m.id,
    'name': m.modelName,
    'type': 0,
    'mod': mod,
    'usn': -1,
    'sortf': 0,
    'did': 1,
    'tmpls': [
      for (var i = 0; i < templates.length; i++)
        {
          'name': templates[i].$1,
          'ord': i,
          'qfmt': templates[i].$2,
          'afmt': templates[i].$3,
          'did': null,
          'bqfmt': '',
          'bafmt': '',
        },
    ],
    'flds': [
      for (var i = 0; i < fieldNames.length; i++)
        {
          'name': fieldNames[i],
          'ord': i,
          'sticky': false,
          'rtl': false,
          'font': 'Arial',
          'size': 20,
          'media': [],
        },
    ],
    'css': _css,
    'latexPre': '\\documentclass[12pt]{article}\n\\special{papersize=3in,5in}\n'
        '\\usepackage[utf8]{inputenc}\n\\usepackage{amssymb,amsmath}\n'
        '\\pagestyle{empty}\n\\setlength{\\parindent}{0in}\n\\begin{document}\n',
    'latexPost': '\\end{document}',
    'tags': [],
    'vers': [],
    // Which field each template needs (read by Anki 2.0 and older clients).
    'req': [
      [0, 'any', [0]],
      if (m == AnkiExportModel.bothDirections) [1, 'any', [1]],
    ],
  };
}

const _conf = {
  'activeDecks': [1],
  'curDeck': 1,
  'newSpread': 0,
  'collapseTime': 1200,
  'timeLim': 0,
  'estTimes': true,
  'dueCounts': true,
  'curModel': null,
  'nextPos': 1,
  'sortType': 'noteFld',
  'sortBackwards': false,
  'addToCur': true,
};

Map<String, dynamic> _dconf(int mod) => {
      '1': {
        'id': 1,
        'name': 'Default',
        'mod': mod,
        'usn': 0,
        'maxTaken': 60,
        'autoplay': true,
        'timer': 0,
        'replayq': true,
        'dyn': false,
        'new': {
          'delays': [1, 10],
          'ints': [1, 4, 7],
          'initialFactor': 2500,
          'separate': true,
          'order': 1,
          'perDay': 20,
          'bury': true,
        },
        'lapse': {
          'delays': [10],
          'mult': 0,
          'minInt': 1,
          'leechFails': 8,
          'leechAction': 0,
        },
        'rev': {
          'perDay': 200,
          'ease4': 1.3,
          'fuzz': 0.05,
          'minSpace': 1,
          'ivlFct': 1,
          'maxIvl': 36500,
          'bury': true,
        },
      },
    };

const _schema = '''
CREATE TABLE col (
  id integer primary key, crt integer not null, mod integer not null,
  scm integer not null, ver integer not null, dty integer not null,
  usn integer not null, ls integer not null, conf text not null,
  models text not null, decks text not null, dconf text not null,
  tags text not null
);
CREATE TABLE notes (
  id integer primary key, guid text not null, mid integer not null,
  mod integer not null, usn integer not null, tags text not null,
  flds text not null, sfld integer not null, csum integer not null,
  flags integer not null, data text not null
);
CREATE TABLE cards (
  id integer primary key, nid integer not null, did integer not null,
  ord integer not null, mod integer not null, usn integer not null,
  type integer not null, queue integer not null, due integer not null,
  ivl integer not null, factor integer not null, reps integer not null,
  lapses integer not null, left integer not null, odue integer not null,
  odid integer not null, flags integer not null, data text not null
);
CREATE TABLE revlog (
  id integer primary key, cid integer not null, usn integer not null,
  ease integer not null, ivl integer not null, lastIvl integer not null,
  factor integer not null, time integer not null, type integer not null
);
CREATE TABLE graves (
  usn integer not null, oid integer not null, type integer not null
);
CREATE INDEX ix_notes_usn ON notes (usn);
CREATE INDEX ix_cards_usn ON cards (usn);
CREATE INDEX ix_revlog_usn ON revlog (usn);
CREATE INDEX ix_cards_nid ON cards (nid);
CREATE INDEX ix_cards_sched ON cards (did, queue, due);
CREATE INDEX ix_revlog_cid ON revlog (cid);
CREATE INDEX ix_notes_csum ON notes (csum);
''';
