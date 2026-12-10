import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import 'package:leerlus/models/answer_type.dart';
import 'package:leerlus/services/anki/anki_collection_reader.dart';
import 'package:leerlus/services/anki/anki_html.dart';
import 'package:leerlus/services/anki/anki_template.dart';
import 'package:leerlus/utils/image_storage.dart';

/// Ids derived from Anki's own (note guid + card ord, deck name) so importing
/// the same deck again finds the same records: skipped by default, updated in
/// place with "update existing", and the SRS history keyed by question id
/// survives either way.
String ankiId(String key) => const Uuid().v5(Namespace.url.value, 'anki:$key');

/// Converts an `.apkg` / `.colpkg` into a content map in the `.lus`
/// `content.json` shape, copying the media it uses into [mediaDir]. Runs
/// inside a background isolate (synchronous I/O only). [fallbackTitle] names a
/// flashcard whose front has no text, as the editor does.
///
/// The result carries `skipped`: cards that could not be converted (image
/// occlusion, a note type or template that is missing, an empty front).
Map<String, dynamic> convertAnkiPackage(
  Uint8List bytes, {
  required String tempDir,
  required String mediaDir,
  required String fallbackTitle,
}) {
  final collection = AnkiCollection.read(bytes, tempDir);
  final builder = AnkiContentBuilder(
    mediaDir: mediaDir,
    fallbackTitle: fallbackTitle,
    mediaBytes: (name) {
      final direct = collection.mediaBytes(name);
      if (direct != null) return MapEntry(name, direct);
      // Older Anki versions percent-encoded the src attribute.
      try {
        final decoded = Uri.decodeFull(name);
        final bytes = collection.mediaBytes(decoded);
        return bytes == null ? null : MapEntry(decoded, bytes);
      } catch (_) {
        return null;
      }
    },
  );

  for (final card in collection.cards) {
    final note = collection.notes[card.noteId];
    final notetype = note == null ? null : collection.notetypes[note.notetypeId];
    if (note == null || notetype == null || notetype.templates.isEmpty) {
      builder.skipped++;
      continue;
    }
    if (notetype.templates.any((t) =>
        t.qfmt.contains('image-occlusion:') ||
        t.afmt.contains('image-occlusion:'))) {
      builder.skipped++;
      continue;
    }

    final AnkiTemplate template;
    int? clozeOrd;
    if (notetype.isCloze) {
      template = notetype.templates.first;
      clozeOrd = card.ord + 1;
    } else {
      final match = notetype.templates.where((t) => t.ord == card.ord);
      if (match.isEmpty) {
        builder.skipped++;
        continue;
      }
      template = match.first;
    }

    final fields = <String, String>{
      for (var i = 0; i < notetype.fields.length; i++)
        notetype.fields[i]: i < note.fields.length ? note.fields[i] : '',
    };
    final renderer = AnkiCardRenderer(fields, clozeOrd: clozeOrd);
    final question = renderer.question(template.qfmt);
    final answer = renderer.answer(template.afmt);
    final front = ankiHtmlToFace(question.html);
    final back = ankiHtmlToFace(answer.html);
    final deck = collection.decks[card.deckId] ?? 'Anki';
    final id = ankiId('${note.guid}:${card.ord}');

    final typeField = question.typeField;
    String? typed;
    if (typeField != null) {
      final raw = fields[typeField] ?? '';
      typed = question.typeCloze
          ? clozeAnswers(raw, clozeOrd ?? 1).map(ankiHtmlToText).join(', ')
          : ankiHtmlToText(raw);
    }

    final added = typed != null && typed.isNotEmpty
        ? builder.addTyped(deck, id, front, typed, explanation: back.text)
        : builder.addFlashcard(deck, id, front, back);
    if (!added) builder.skipped++;
  }

  return builder.build();
}

/// Collects converted questions per deck and lays the decks out as folders and
/// quizzes. Shared by the package and text file importers.
class AnkiContentBuilder {
  final String mediaDir;
  final String fallbackTitle;

  /// Bytes of a referenced media file with the name it was found under, or
  /// null when the source does not carry it.
  final MapEntry<String, Uint8List>? Function(String name) mediaBytes;

  int skipped = 0;

  final _questions = <Map<String, dynamic>>[];
  final _questionIds = <String>{};

  /// Deck path → question ids, in insertion order.
  final _decks = <String, List<String>>{};

  /// Source media name → stored filename (null: not available).
  final _stored = <String, String?>{};

  AnkiContentBuilder({
    required this.mediaDir,
    required this.fallbackTitle,
    required this.mediaBytes,
  });

  /// Adds a flashcard; returns false when there is nothing to ask.
  bool addFlashcard(String deck, String id, AnkiFace front, AnkiFace back,
      {String? explanation}) {
    final frontMedia = _firstMedia(front.media);
    final backMedia = _firstMedia(back.media);
    if (front.text.isEmpty && frontMedia == null) return false;
    if (back.text.isEmpty && backMedia == null) return false;
    final title = front.text.isNotEmpty
        ? front.text
        : back.text.isNotEmpty
            ? back.text
            : fallbackTitle;
    return _add(deck, {
      'id': id,
      'questionVariants': [title],
      'answerType': AnswerType.flashcard.name,
      'imagePath': null,
      'imagePathVariants': null,
      'explanation': _nonEmpty(explanation),
      AnswerType.flashcard.configJsonKey: {
        if (front.text.isNotEmpty) 'frontText': front.text,
        // ignore: use_null_aware_elements
        if (frontMedia != null) 'frontImagePath': frontMedia,
        if (back.text.isNotEmpty) 'backText': back.text,
        // ignore: use_null_aware_elements
        if (backMedia != null) 'backImagePath': backMedia,
      },
    });
  }

  /// Adds a typed-answer question; returns false when there is nothing to ask.
  bool addTyped(String deck, String id, AnkiFace question, String answer,
      {String? explanation}) {
    final media = _firstMedia(question.media);
    if (question.text.isEmpty && media == null) return false;
    return _add(deck, {
      'id': id,
      'questionVariants': [question.text],
      'answerType': AnswerType.typed.name,
      'imagePath': media,
      'imagePathVariants': media == null ? null : [media],
      'explanation': _nonEmpty(explanation),
      AnswerType.typed.configJsonKey: {
        'acceptedAnswers': [answer],
      },
    });
  }

  bool _add(String deck, Map<String, dynamic> question) {
    if (!_questionIds.add(question['id'] as String)) return false;
    _questions.add(question);
    _decks.putIfAbsent(_normalizeDeck(deck), () => []).add(question['id']);
    return true;
  }

  static String? _nonEmpty(String? s) =>
      s == null || s.trim().isEmpty ? null : s.trim();

  static String _normalizeDeck(String deck) {
    final parts = deck
        .split('::')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.isEmpty ? 'Anki' : parts.join('::');
  }

  /// Stores the first media file the source carries and returns its stored
  /// name. Leerlus shows one attachment per face, so the rest are dropped.
  String? _firstMedia(List<String> refs) {
    for (final ref in refs) {
      final stored = _stored.putIfAbsent(ref, () => _store(ref));
      if (stored != null) return stored;
    }
    return null;
  }

  String? _store(String ref) {
    final found = mediaBytes(ref);
    if (found == null) return null;
    final name = hashedImageName(found.value, p.basename(found.key));
    final file = File(p.join(mediaDir, name));
    if (!file.existsSync()) file.writeAsBytesSync(found.value);
    return name;
  }

  /// The content map: a deck with subdecks becomes a folder (its own cards a
  /// quiz of the same name inside it), any other deck a quiz.
  Map<String, dynamic> build() {
    final folderPaths = <String>{};
    for (final deck in _decks.keys) {
      final parts = deck.split('::');
      for (var i = 1; i < parts.length; i++) {
        folderPaths.add(parts.sublist(0, i).join('::'));
      }
    }
    String? parentOf(String path) {
      final at = path.lastIndexOf('::');
      return at < 0 ? null : path.substring(0, at);
    }

    String lastPart(String path) => path.split('::').last;

    final folders = [
      for (final path in folderPaths)
        {
          'id': ankiId('folder:$path'),
          'parentFolderId':
              parentOf(path) == null ? null : ankiId('folder:${parentOf(path)}'),
          'title': lastPart(path),
          'imagePath': null,
        },
    ];
    final quizzes = [
      for (final MapEntry(key: path, value: ids) in _decks.entries)
        {
          'id': ankiId('quiz:$path'),
          // A deck that also has subdecks keeps its own cards inside its folder.
          'folderId': folderPaths.contains(path)
              ? ankiId('folder:$path')
              : parentOf(path) == null
                  ? null
                  : ankiId('folder:${parentOf(path)}'),
          'title': lastPart(path),
          'imagePath': null,
          'languageCode': null,
          'questionIds': ids,
        },
    ];
    return {
      'folders': folders,
      'quizzes': quizzes,
      'questions': _questions,
      'skipped': skipped,
    };
  }
}
