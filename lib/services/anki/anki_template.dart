import 'dart:convert';

import 'package:leerlus/services/anki/anki_html.dart';

/// One side of a card rendered from its template, as HTML.
class AnkiRendered {
  final String html;

  /// The field named in a `{{type:Field}}` tag, if the side has one.
  final String? typeField;

  /// Whether that tag was `{{type:cloze:Field}}`.
  final bool typeCloze;

  const AnkiRendered(this.html, {this.typeField, this.typeCloze = false});
}

/// Marks where `{{FrontSide}}` went on the answer side, so the front is not
/// repeated on the back face.
const _frontMarker = '\u0000front\u0000';
final _answerDivider =
    RegExp(r'''<hr\s+id\s*=\s*["']?answer["']?\s*/?>''', caseSensitive: false);
final _tag = RegExp(r'\{\{(.+?)\}\}', dotAll: true);
final _clozeConditional = RegExp(r'^c(\d+)$');
final _furigana = RegExp(r' ?([^ >]+?)\[(.+?)\]');

/// Renders Anki card templates: `{{Field}}`, `{{#Field}}`/`{{^Field}}`
/// sections, `{{FrontSide}}` and the filters a plain-text card can use
/// (`text`, `type`, `cloze`, `cloze-only`, `hint`, `furigana`, `kana`, `kanji`,
/// `tts`). Unknown filters pass the value through; unknown fields are empty.
class AnkiCardRenderer {
  final Map<String, String> fields;

  /// The card's cloze number (card ord + 1) for cloze note types.
  final int? clozeOrd;

  AnkiCardRenderer(this.fields, {this.clozeOrd});

  AnkiRendered question(String qfmt) => _render(qfmt, question: true);

  /// The answer side with the front part removed: everything after
  /// `<hr id=answer>` when the template has it, else the template minus
  /// `{{FrontSide}}`.
  AnkiRendered answer(String afmt) {
    final rendered = _render(afmt, question: false);
    var html = rendered.html;
    final divider = _answerDivider.firstMatch(html);
    if (divider != null) html = html.substring(divider.end);
    html = html.replaceAll(_frontMarker, '');
    return AnkiRendered(html,
        typeField: rendered.typeField, typeCloze: rendered.typeCloze);
  }

  // ── Rendering ─────────────────────────────────────────────────────────

  String? _typeField;
  bool _typeCloze = false;

  AnkiRendered _render(String template, {required bool question}) {
    _typeField = null;
    _typeCloze = false;
    final nodes = _parseTemplate(template);
    final html = _renderNodes(nodes, question);
    return AnkiRendered(html, typeField: _typeField, typeCloze: _typeCloze);
  }

  String _renderNodes(List<_Node> nodes, bool question) {
    final out = StringBuffer();
    for (final node in nodes) {
      switch (node) {
        case _Text(:final text):
          out.write(text);
        case _Section(:final name, :final inverted, :final children):
          if (_nonEmpty(name) != inverted) {
            out.write(_renderNodes(children, question));
          }
        case _Field(:final spec):
          out.write(_renderField(spec, question));
      }
    }
    return out.toString();
  }

  String? _field(String name) {
    final exact = fields[name];
    if (exact != null) return exact;
    final lower = name.toLowerCase();
    for (final e in fields.entries) {
      if (e.key.toLowerCase() == lower) return e.value;
    }
    return null;
  }

  bool _nonEmpty(String name) {
    final value = _field(name);
    if (value == null) {
      final cloze = _clozeConditional.firstMatch(name);
      return cloze != null && int.parse(cloze.group(1)!) == clozeOrd;
    }
    return ankiHtmlToFace(value).isEmpty == false;
  }

  String _renderField(String spec, bool question) {
    final parts = spec.split(':');
    final name = parts.last.trim();
    final filters = [for (final f in parts.sublist(0, parts.length - 1)) f.trim()];

    if (name == 'FrontSide' && filters.isEmpty) {
      return question ? '' : _frontMarker;
    }
    if (filters.contains('type')) {
      _typeField = name;
      _typeCloze = filters.contains('cloze');
      return '';
    }
    var value = _field(name) ?? '';
    // Filters apply innermost (rightmost) first.
    for (final filter in filters.reversed) {
      value = _applyFilter(filter, value, question);
    }
    return value;
  }

  String _applyFilter(String filter, String value, bool question) {
    if (filter.startsWith('tts')) return '';
    switch (filter) {
      case 'text':
        return const HtmlEscape(HtmlEscapeMode.element)
            .convert(ankiHtmlToText(value));
      case 'cloze':
        return clozeOrd == null
            ? value
            : renderCloze(value, clozeOrd!, question: question);
      case 'cloze-only':
        return clozeOrd == null ? '' : clozeAnswers(value, clozeOrd!).join(', ');
      case 'hint':
        // A hint sits behind a "show hint" link in Anki; on a plain card it
        // would give the answer away, so it is left out.
        return '';
      case 'furigana':
        return value.replaceAllMapped(_furigana, (m) => '${m[1]}(${m[2]})');
      case 'kanji':
        return value.replaceAllMapped(_furigana, (m) => m[1]!);
      case 'kana':
        return value.replaceAllMapped(_furigana, (m) => m[2]!);
      default:
        return value;
    }
  }
}

// ── Template parsing ───────────────────────────────────────────────────────

sealed class _Node {}

class _Text extends _Node {
  final String text;
  _Text(this.text);
}

class _Field extends _Node {
  final String spec;
  _Field(this.spec);
}

class _Section extends _Node {
  final String name;
  final bool inverted;
  final List<_Node> children = [];
  _Section(this.name, this.inverted);
}

List<_Node> _parseTemplate(String template) {
  final root = <_Node>[];
  final stack = <(_Section, List<_Node>)>[];
  var current = root;
  var last = 0;
  for (final m in _tag.allMatches(template)) {
    if (m.start > last) current.add(_Text(template.substring(last, m.start)));
    last = m.end;
    final inner = m.group(1)!.trim();
    if (inner.startsWith('#') || inner.startsWith('^')) {
      final section = _Section(inner.substring(1).trim(), inner[0] == '^');
      current.add(section);
      stack.add((section, current));
      current = section.children;
    } else if (inner.startsWith('/')) {
      // A stray closer is ignored, like Anki does with a broken template.
      if (stack.isNotEmpty) current = stack.removeLast().$2;
    } else if (inner.startsWith('!') || inner.startsWith('=')) {
      // Comments and delimiter changes.
    } else {
      current.add(_Field(inner));
    }
  }
  if (last < template.length) current.add(_Text(template.substring(last)));
  return root;
}

// ── Cloze ──────────────────────────────────────────────────────────────────

final _clozeOpen = RegExp(r'\{\{c(\d+)::');

sealed class _ClozeSeg {}

class _ClozeText extends _ClozeSeg {
  String text;
  _ClozeText(this.text);
}

class _Cloze extends _ClozeSeg {
  final int number;
  final List<_ClozeSeg> children = [];
  String? hint;
  _Cloze(this.number);
}

List<_ClozeSeg> _parseCloze(String text) {
  final root = <_ClozeSeg>[];
  final stack = <_Cloze>[];
  List<_ClozeSeg> current() => stack.isEmpty ? root : stack.last.children;
  void addText(String s) {
    final list = current();
    if (list.isNotEmpty && list.last is _ClozeText) {
      (list.last as _ClozeText).text += s;
    } else {
      list.add(_ClozeText(s));
    }
  }

  var i = 0;
  while (i < text.length) {
    final open = _clozeOpen.matchAsPrefix(text, i);
    if (open != null) {
      final cloze = _Cloze(int.parse(open.group(1)!));
      current().add(cloze);
      stack.add(cloze);
      i = open.end;
      continue;
    }
    if (stack.isNotEmpty && text.startsWith('}}', i)) {
      _splitHint(stack.removeLast());
      i += 2;
      continue;
    }
    addText(text[i]);
    i++;
  }
  // An unclosed deletion keeps its text.
  while (stack.isNotEmpty) {
    _splitHint(stack.removeLast());
  }
  return root;
}

/// Moves everything after the first `::` in a deletion's own text into its
/// hint.
void _splitHint(_Cloze cloze) {
  for (var k = 0; k < cloze.children.length; k++) {
    final seg = cloze.children[k];
    if (seg is! _ClozeText) continue;
    final at = seg.text.indexOf('::');
    if (at < 0) continue;
    final hint = StringBuffer(seg.text.substring(at + 2));
    for (final rest in cloze.children.sublist(k + 1)) {
      hint.write(_plain(rest));
    }
    cloze.hint = hint.toString();
    seg.text = seg.text.substring(0, at);
    cloze.children.removeRange(k + 1, cloze.children.length);
    return;
  }
}

String _plain(_ClozeSeg seg) => switch (seg) {
      _ClozeText(:final text) => text,
      _Cloze(:final children) => children.map(_plain).join(),
    };

/// Renders cloze [text] for deletion number [ord]: on the question side the
/// deletion shows as `[...]` (or `[hint]`), on the answer side as `[answer]`.
/// Other deletions show their text.
String renderCloze(String text, int ord, {required bool question}) {
  String render(List<_ClozeSeg> segs) {
    final out = StringBuffer();
    for (final seg in segs) {
      switch (seg) {
        case _ClozeText(:final text):
          out.write(text);
        case _Cloze(:final number, :final children, :final hint):
          if (number != ord) {
            out.write(render(children));
          } else if (question) {
            out.write('[${hint ?? '...'}]');
          } else {
            out.write('[${render(children)}]');
          }
      }
    }
    return out.toString();
  }

  return render(_parseCloze(text));
}

/// The text of every deletion numbered [ord], in order.
List<String> clozeAnswers(String text, int ord) {
  final result = <String>[];
  void visit(List<_ClozeSeg> segs) {
    for (final seg in segs) {
      if (seg is _Cloze) {
        if (seg.number == ord) {
          result.add(renderCloze(seg.children.map(_plain).join(), ord,
              question: false));
        } else {
          visit(seg.children);
        }
      }
    }
  }

  visit(_parseCloze(text));
  return result;
}

/// The deletion numbers used in [text], ascending.
List<int> clozeNumbers(String text) {
  final numbers = <int>{};
  for (final m in _clozeOpen.allMatches(text)) {
    numbers.add(int.parse(m.group(1)!));
  }
  return numbers.toList()..sort();
}
