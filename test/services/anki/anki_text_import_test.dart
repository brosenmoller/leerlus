import 'package:flutter_test/flutter_test.dart';
import 'package:leerlus/services/anki/anki_import.dart';
import 'package:leerlus/services/anki/anki_text_import.dart';

Map<String, dynamic> convert(String content,
        {bool typed = false, String fileName = 'Words.txt'}) =>
    convertAnkiText(content,
        fileName: fileName, typedAnswers: typed, fallbackTitle: 'Flashcard');

List<Map> questions(Map<String, dynamic> c) =>
    (c['questions'] as List).cast<Map>();

void main() {
  group('parseDelimited', () {
    test('quotes hold separators, newlines and doubled quotes', () {
      expect(
        parseDelimited('a,"b, c","say ""hi""\nthere"\nd,e\n', ','),
        [
          ['a', 'b, c', 'say "hi"\nthere'],
          ['d', 'e'],
        ],
      );
    });

    test('CRLF and comment rows', () {
      expect(parseDelimited('#note\r\na\tb\r\n#x\r\nc\td', '\t'), [
        ['a', 'b'],
        ['c', 'd'],
      ]);
    });
  });

  test('guesses the separator and makes flashcards in a quiz named after the file',
      () {
    final c = convert('hond;dog\nkat;cat\n');
    final q = questions(c);
    expect(q, hasLength(2));
    expect(q.first['answerType'], 'flashcard');
    expect(q.first['flashcardConfig'],
        {'frontText': 'hond', 'backText': 'dog'});
    final quizzes = (c['quizzes'] as List).cast<Map>();
    expect(quizzes.single['title'], 'Words');
    expect(quizzes.single['questionIds'], hasLength(2));
  });

  test('headers set separator, html, deck and the guid column', () {
    final c = convert('#separator:Pipe\n#html:true\n#deck:Lang::Dutch\n'
        '#guid column:1\n'
        'g1|<b>huis</b>|house<br>home|extra info\n');
    final q = questions(c).single;
    expect(q['id'], ankiId('g1:0'));
    expect(q['flashcardConfig']['frontText'], 'huis');
    expect(q['flashcardConfig']['backText'], 'house\nhome');
    expect(q['explanation'], 'extra info');
    final folders = (c['folders'] as List).cast<Map>();
    expect(folders.single['title'], 'Lang');
    final quiz = (c['quizzes'] as List).cast<Map>().single;
    expect(quiz['title'], 'Dutch');
    expect(quiz['folderId'], folders.single['id']);
  });

  test('deck column sorts rows into quizzes', () {
    final c = convert('#separator:Tab\n#deck column:3\n'
        'a\tb\tOne\nc\td\tTwo\ne\tf\tOne\n');
    final quizzes = (c['quizzes'] as List).cast<Map>();
    expect({for (final q in quizzes) q['title']: (q['questionIds'] as List).length},
        {'One': 2, 'Two': 1});
  });

  test('typed answers on request', () {
    final q = questions(convert('vraag\tantwoord', typed: true)).single;
    expect(q['answerType'], 'typed');
    expect(q['typedAnswerConfig'], {
      'acceptedAnswers': ['antwoord'],
    });
  });

  test('cloze rows become one flashcard per deletion', () {
    final q = questions(
        convert('{{c1::Paris}} is in {{c2::France}}\tBack extra\n'));
    expect(q, hasLength(2));
    expect(q[0]['flashcardConfig']['frontText'], '[...] is in France');
    expect(q[0]['flashcardConfig']['backText'], '[Paris] is in France');
    expect(q[0]['explanation'], 'Back extra');
    expect(q[1]['flashcardConfig']['frontText'], 'Paris is in [...]');
  });

  test('rows without an answer are skipped and counted', () {
    final c = convert('only a question\nq\ta\n');
    expect(questions(c), hasLength(1));
    expect(c['skipped'], 1);
  });

  test('ids are stable, so a re-import finds the same questions', () {
    expect(questions(convert('a\tb')).single['id'],
        questions(convert('a\tb')).single['id']);
  });
}
