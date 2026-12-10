import 'dart:convert';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

/// A card face reduced to what Leerlus shows: plain text plus the media it
/// references, in order of appearance.
class AnkiFace {
  final String text;
  final List<String> media;
  const AnkiFace(this.text, this.media);

  bool get isEmpty => text.isEmpty && media.isEmpty;
}

final _soundRef = RegExp(r'\[sound:([^\]]+)\]');

const _blockTags = {
  'address', 'article', 'aside', 'blockquote', 'dd', 'div', 'dl', 'dt',
  'figcaption', 'figure', 'footer', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6',
  'header', 'hr', 'li', 'main', 'nav', 'ol', 'p', 'pre', 'section', 'table',
  'tr', 'ul',
};

const _skippedTags = {
  'script', 'style', 'head', 'title', 'template', 'rt', 'rp', 'input',
  'button', 'select', 'textarea', 'svg', 'math', 'object', 'iframe',
};

/// Converts Anki field or card HTML to plain text (Leerlus question text and
/// flashcard faces are not rich text), collecting `<img src>` and
/// `[sound:...]` references as [AnkiFace.media]. Line breaks come from `<br>`
/// and block elements; other whitespace collapses the way a browser does.
AnkiFace ankiHtmlToFace(String html) {
  final media = <String>[];
  final out = _TextBuilder();
  final fragment = html_parser.parseFragment(html);

  void walk(dom.Node node) {
    if (node is dom.Text) {
      final text = node.data.replaceAllMapped(_soundRef, (m) {
        media.add(m.group(1)!.trim());
        return ' ';
      });
      out.inline(text);
      return;
    }
    if (node is! dom.Element) {
      for (final child in node.nodes) {
        walk(child);
      }
      return;
    }
    final tag = node.localName?.toLowerCase() ?? '';
    if (_skippedTags.contains(tag)) return;
    if (tag == 'br') {
      out.lineBreak();
      return;
    }
    if (tag == 'img') {
      final src = node.attributes['src']?.trim();
      if (src != null && src.isNotEmpty && !src.startsWith('data:')) {
        media.add(src);
      }
      return;
    }
    final block = _blockTags.contains(tag);
    if (block) out.blockBoundary();
    if (tag == 'li') out.inline('• ');
    if (tag == 'td' || tag == 'th') out.inline(' ');
    for (final child in node.nodes) {
      walk(child);
    }
    if (tag == 'td' || tag == 'th') out.inline(' ');
    if (block) out.blockBoundary();
  }

  walk(fragment);
  return AnkiFace(out.build(), media);
}

/// Plain text of [html], dropping media.
String ankiHtmlToText(String html) => ankiHtmlToFace(html).text;

/// Accumulates text with browser-like whitespace: runs of spaces collapse,
/// block boundaries become one line break and blank lines are capped at one.
class _TextBuilder {
  final _lines = <String>[''];
  bool _pendingSpace = false;

  void inline(String text) {
    for (final rune in text.replaceAll(' ', ' ').runes) {
      final ch = String.fromCharCode(rune);
      if (ch == ' ' || ch == '\n' || ch == '\t' || ch == '\r') {
        _pendingSpace = true;
        continue;
      }
      if (_pendingSpace && _lines.last.isNotEmpty) _lines.last += ' ';
      _pendingSpace = false;
      _lines.last += ch;
    }
  }

  void lineBreak() {
    _pendingSpace = false;
    _lines.add('');
  }

  void blockBoundary() {
    _pendingSpace = false;
    if (_lines.last.isNotEmpty) _lines.add('');
  }

  String build() {
    final result = <String>[];
    for (final line in _lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty && (result.isEmpty || result.last.isEmpty)) {
        continue;
      }
      result.add(trimmed);
    }
    while (result.isNotEmpty && result.last.isEmpty) {
      result.removeLast();
    }
    return result.join('\n');
  }
}

/// Escapes [text] for an Anki field and turns its newlines into `<br>`.
String textToAnkiHtml(String text) => const HtmlEscape(HtmlEscapeMode.element)
    .convert(text)
    .replaceAll('\r\n', '\n')
    .replaceAll('\n', '<br>');
