import 'package:path/path.dart' as p;

import 'package:leerlus/services/anki/anki_html.dart';
import 'package:leerlus/services/anki/anki_import.dart';
import 'package:leerlus/services/anki/anki_template.dart';

/// The file headers of Anki's text format (`#key:value` lines at the top).
class AnkiTextHeaders {
  String? separator;
  bool? html;
  String? deck;
  String? notetype;

  /// 1-based column numbers.
  int? deckColumn;
  int? guidColumn;
  int? tagsColumn;
  int? notetypeColumn;
}

const _separatorNames = {
  'comma': ',',
  'semicolon': ';',
  'tab': '\t',
  'space': ' ',
  'pipe': '|',
  'colon': ':',
};

final _looksLikeHtml = RegExp(
    r'<(br|div|p|b|i|u|span|img|ul|ol|li|sub|sup|font|strong|em)\b[^>]*>|&(nbsp|amp|lt|gt|quot);',
    caseSensitive: false);
final _clozeTag = RegExp(r'\{\{c\d+::');

/// Imports a text file in Anki's format
/// (https://docs.ankiweb.net/importing/text-files.html): one note per row,
/// fields split by a separator (from `#separator:`, else guessed: tab, then
/// semicolon, then comma), `"..."` quoting with `""` escapes and quoted
/// newlines. Lines starting with `#` are headers or comments.
///
/// Column 1 is the question, column 2 the answer and column 3 (if any) the
/// explanation; deck, guid, tags and note type columns named in the headers
/// are taken out first. A question with `{{c1::...}}` deletions (or a note
/// type whose name says cloze) becomes one flashcard per deletion. Other rows
/// become flashcards, or typed questions when [typedAnswers] is set. The deck
/// (`#deck:` or the deck column, else [fileName]) becomes the quiz; `A::B`
/// nests it in folder `A`.
Map<String, dynamic> convertAnkiText(
  String content, {
  required String fileName,
  required bool typedAnswers,
  required String fallbackTitle,
}) {
  if (content.startsWith('﻿')) content = content.substring(1);
  final headers = AnkiTextHeaders();
  final body = _readHeaders(content, headers);
  final separator = headers.separator ?? _guessSeparator(body);
  final rows = parseDelimited(body, separator);

  final builder = AnkiContentBuilder(
    mediaDir: '',
    fallbackTitle: fallbackTitle,
    // A text file carries no media; references are dropped.
    mediaBytes: (_) => null,
  );
  final defaultDeck = _usableDeck(headers.deck) ?? p.basenameWithoutExtension(fileName);
  final special = {
    headers.deckColumn,
    headers.guidColumn,
    headers.tagsColumn,
    headers.notetypeColumn,
  }.whereType<int>().map((c) => c - 1).toSet();

  AnkiFace face(String field) => headers.html == true ||
          (headers.html == null && _looksLikeHtml.hasMatch(field))
      ? ankiHtmlToFace(field)
      : AnkiFace(field.trim(), const []);

  String? column(List<String> row, int? oneBased) =>
      oneBased == null || oneBased < 1 || oneBased > row.length
          ? null
          : row[oneBased - 1].trim();

  for (final row in rows) {
    if (row.every((f) => f.trim().isEmpty)) continue;
    final fields = [
      for (var i = 0; i < row.length; i++)
        if (!special.contains(i)) row[i],
    ];
    final question = fields.isNotEmpty ? fields[0] : '';
    final answer = fields.length > 1 ? fields[1] : '';
    final extra = fields.length > 2 ? face(fields[2]).text : null;
    final deck = _usableDeck(column(row, headers.deckColumn)) ?? defaultDeck;
    final guid = column(row, headers.guidColumn);
    final notetype = column(row, headers.notetypeColumn) ?? headers.notetype;

    final cloze = _clozeTag.hasMatch(question) ||
        (notetype?.toLowerCase().contains('cloze') ?? false);
    if (cloze) {
      final numbers = clozeNumbers(question);
      if (numbers.isEmpty) {
        builder.skipped++;
        continue;
      }
      for (final n in numbers) {
        final id = guid != null && guid.isNotEmpty
            ? ankiId('$guid:${n - 1}')
            : ankiId('text:$deck:$question:$n');
        final added = builder.addFlashcard(
          deck,
          id,
          face(renderCloze(question, n, question: true)),
          face(renderCloze(question, n, question: false)),
          // In Anki's cloze type the second field is "Back Extra".
          explanation: [
            face(answer).text,
            // ignore: use_null_aware_elements
            if (extra != null) extra,
          ].where((s) => s.isNotEmpty).join('\n\n'),
        );
        if (!added) builder.skipped++;
      }
      continue;
    }

    final id = guid != null && guid.isNotEmpty
        ? ankiId('$guid:0')
        : ankiId('text:$deck:$question');
    final front = face(question);
    final back = face(answer);
    final added = typedAnswers && back.text.isNotEmpty
        ? builder.addTyped(deck, id, front, back.text, explanation: extra)
        : builder.addFlashcard(deck, id, front, back, explanation: extra);
    if (!added) builder.skipped++;
  }
  return builder.build();
}

/// A deck name from a header or column; an all-digit value is a deck id from
/// someone's collection, which means nothing here.
String? _usableDeck(String? deck) {
  final d = deck?.trim();
  if (d == null || d.isEmpty || RegExp(r'^\d+$').hasMatch(d)) return null;
  return d;
}

/// Consumes the `#` lines at the top of [content] into [headers] and returns
/// the rest. Comment lines further down are dropped by [parseDelimited].
String _readHeaders(String content, AnkiTextHeaders headers) {
  var offset = 0;
  while (offset < content.length && content.startsWith('#', offset)) {
    var end = content.indexOf('\n', offset);
    if (end < 0) end = content.length;
    final line = content.substring(offset + 1, end).replaceAll('\r', '');
    offset = end + 1;
    final colon = line.indexOf(':');
    if (colon < 0) continue;
    final key = line.substring(0, colon).trim().toLowerCase();
    final value = line.substring(colon + 1);
    switch (key) {
      case 'separator':
        final v = value.trim();
        headers.separator = _separatorNames[v.toLowerCase()] ??
            (value.isNotEmpty ? value.substring(0, 1) : null);
      case 'html':
        headers.html = value.trim().toLowerCase() == 'true';
      case 'deck':
        headers.deck = value.trim();
      case 'notetype':
        headers.notetype = value.trim();
      case 'deck column':
        headers.deckColumn = int.tryParse(value.trim());
      case 'guid column':
        headers.guidColumn = int.tryParse(value.trim());
      case 'tags column':
        headers.tagsColumn = int.tryParse(value.trim());
      case 'notetype column':
        headers.notetypeColumn = int.tryParse(value.trim());
    }
  }
  return offset >= content.length ? '' : content.substring(offset);
}

String _guessSeparator(String body) {
  final firstLine = body
      .split('\n')
      .firstWhere((l) => l.trim().isNotEmpty && !l.startsWith('#'),
          orElse: () => '');
  for (final candidate in const ['\t', ';', ',']) {
    if (firstLine.contains(candidate)) return candidate;
  }
  return '\t';
}

/// Splits [text] into rows of fields. A field that starts with `"` runs to
/// the closing quote (`""` is a literal quote) and may hold separators and
/// newlines. Rows starting with `#` are comments.
List<List<String>> parseDelimited(String text, String separator) {
  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var i = 0;
  var atFieldStart = true;
  var atRowStart = true;

  void endField() {
    row.add(field.toString());
    field.clear();
    atFieldStart = true;
  }

  void endRow() {
    endField();
    rows.add(row);
    row = <String>[];
    atRowStart = true;
  }

  while (i < text.length) {
    final ch = text[i];
    if (atRowStart && ch == '#') {
      final end = text.indexOf('\n', i);
      i = end < 0 ? text.length : end + 1;
      continue;
    }
    atRowStart = false;
    if (atFieldStart && ch == '"') {
      i++;
      while (i < text.length) {
        if (text[i] == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            field.write('"');
            i += 2;
            continue;
          }
          i++;
          break;
        }
        field.write(text[i]);
        i++;
      }
      atFieldStart = false;
      continue;
    }
    atFieldStart = false;
    if (text.startsWith(separator, i)) {
      endField();
      i += separator.length;
      continue;
    }
    if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') {
      i++;
      continue;
    }
    if (ch == '\n' || ch == '\r') {
      endRow();
      i++;
      continue;
    }
    field.write(ch);
    i++;
  }
  if (!atRowStart) endRow();
  return rows;
}
