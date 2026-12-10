import 'package:flutter_test/flutter_test.dart';
import 'package:leerlus/services/anki/anki_html.dart';
import 'package:leerlus/services/anki/anki_template.dart';

void main() {
  group('ankiHtmlToFace', () {
    test('line breaks come from br and blocks, whitespace collapses', () {
      final face = ankiHtmlToFace(
          'Hello   <b>world</b><br>second<div>third</div><div>fourth</div>');
      expect(face.text, 'Hello world\nsecond\nthird\nfourth');
    });

    test('entities decode and nbsp becomes a space', () {
      expect(ankiHtmlToText('a&nbsp;&amp;&nbsp;b &lt;c&gt;'), 'a & b <c>');
    });

    test('collects images and sounds in order', () {
      final face = ankiHtmlToFace(
          '[sound:one.mp3]<img src="pic.jpg">Text [sound:two.ogg]');
      expect(face.text, 'Text');
      expect(face.media, ['one.mp3', 'pic.jpg', 'two.ogg']);
    });

    test('drops scripts, styles and ruby readings', () {
      expect(
        ankiHtmlToText('<style>.a{}</style>x<script>y()</script>'
            '<ruby>漢<rt>かん</rt></ruby>'),
        'x漢',
      );
    });

    test('lists get bullets and blank lines are capped', () {
      expect(ankiHtmlToText('<ul><li>a</li><li>b</li></ul>x<br><br><br>y'),
          '• a\n• b\nx\n\ny');
    });

    test('textToAnkiHtml escapes and keeps newlines', () {
      expect(textToAnkiHtml('a < b\nc & d'), 'a &lt; b<br>c &amp; d');
    });
  });

  group('AnkiCardRenderer', () {
    const basicBack = '{{FrontSide}}\n\n<hr id=answer>\n\n{{Back}}';

    test('renders fields and drops the front from the answer', () {
      final r = AnkiCardRenderer({'Front': 'Q', 'Back': 'A'});
      expect(r.question('{{Front}}').html, 'Q');
      expect(r.answer(basicBack).html.trim(), 'A');
    });

    test('answer without a divider leaves out FrontSide', () {
      final r = AnkiCardRenderer({'Front': 'Q', 'Back': 'A'});
      expect(r.answer('{{FrontSide}} {{Back}}').html.trim(), 'A');
    });

    test('sections show on a non-empty field, inverted on an empty one', () {
      final r = AnkiCardRenderer({'A': 'x', 'B': ' <br> '});
      expect(r.question('{{#A}}a{{/A}}{{#B}}b{{/B}}{{^B}}nob{{/B}}').html,
          'anob');
    });

    test('unknown fields render empty, lookup ignores case', () {
      final r = AnkiCardRenderer({'Front': 'Q'});
      expect(r.question('{{front}}|{{Missing}}').html, 'Q|');
    });

    test('type: records the field and renders nothing', () {
      final r = AnkiCardRenderer({'Front': 'Q', 'Back': 'A'});
      final q = r.question('{{Front}}<br>{{type:Back}}');
      expect(q.html, 'Q<br>');
      expect(q.typeField, 'Back');
      expect(q.typeCloze, isFalse);
    });

    test('hint and tts are left out, text strips html', () {
      final r = AnkiCardRenderer({'F': '<b>x</b>'});
      expect(r.question('{{hint:F}}{{tts en_US:F}}{{text:F}}').html, 'x');
    });

    test('furigana filters', () {
      final r = AnkiCardRenderer({'F': '漢字[かんじ]'});
      expect(r.question('{{kanji:F}}').html, '漢字');
      expect(r.question('{{kana:F}}').html, 'かんじ');
      expect(r.question('{{furigana:F}}').html, '漢字(かんじ)');
    });
  });

  group('cloze', () {
    const text = 'The {{c1::capital::city}} of {{c2::France}} is {{c1::Paris}}.';

    test('question hides the active deletion, with its hint', () {
      expect(renderCloze(text, 1, question: true),
          'The [city] of France is [...].');
      expect(renderCloze(text, 2, question: true),
          'The capital of [...] is Paris.');
    });

    test('answer brackets the active deletion', () {
      expect(renderCloze(text, 2, question: false),
          'The capital of [France] is Paris.');
    });

    test('answers and numbers', () {
      expect(clozeAnswers(text, 1), ['capital', 'Paris']);
      expect(clozeNumbers(text), [1, 2]);
    });

    test('nested deletions', () {
      const nested = '{{c1::a {{c2::b}} c}}';
      expect(renderCloze(nested, 1, question: true), '[...]');
      expect(renderCloze(nested, 2, question: true), 'a [...] c');
      expect(renderCloze(nested, 1, question: false), '[a b c]');
    });

    test('cloze filter uses the card number', () {
      final r = AnkiCardRenderer({'Text': text}, clozeOrd: 2);
      expect(r.question('{{cloze:Text}}').html,
          'The capital of [...] is Paris.');
      expect(r.answer('{{cloze:Text}}').html,
          'The capital of [France] is Paris.');
    });
  });
}
