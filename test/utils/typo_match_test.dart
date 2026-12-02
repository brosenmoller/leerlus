import 'package:flutter_test/flutter_test.dart';
import 'package:leerlus/models/answer_configs.dart';
import 'package:leerlus/utils/typo_match.dart';

/// Marked characters of a span list, e.g. `ha[r]tslag`.
String _show(List<DiffSpan> spans) => spans.join();

void main() {
  group('answerDistance', () {
    test('an extra character counts once, despite the shift after it', () {
      expect(answerDistance('hartsslag', 'hartslag'), 1);
      expect(answerDistance('xhartslag', 'hartslag'), 1);
    });

    test('missing, wrong and swapped characters each count once', () {
      expect(answerDistance('hartsag', 'hartslag'), 1);
      expect(answerDistance('hertslag', 'hartslag'), 1);
      expect(answerDistance('hrataslag', 'hartslag'), 2);
      expect(answerDistance('hatrslag', 'hartslag'), 1);
    });

    test('case, spaces and punctuation are not typos', () {
      expect(answerDistance('Hart-Slag!', 'hartslag'), 0);
    });
  });

  group('closestTypo', () {
    test('null for an exact match or when tolerance is exceeded', () {
      expect(closestTypo('Hartslag', ['hartslag'], 2), isNull);
      expect(closestTypo('hrtslg', ['hartslag'], 1), isNull);
      expect(closestTypo('hartsslag', ['hartslag'], 0), isNull);
      expect(closestTypo('', ['a'], 2), isNull);
    });

    test('at least one character must still be right', () {
      expect(closestTypo('xy', ['ab'], 2), isNull);
      expect(closestTypo('ax', ['ab'], 2), isNotNull);
    });

    test('picks the nearest form', () {
      final typo = closestTypo('nucleus', ['nucelus', 'nucleuss'], 2)!;
      expect(typo.distance, 1);
      expect(typo.answer, 'nucelus');
    });

    test('spans mark the differing characters on the original text', () {
      final typo = closestTypo('Hart sslag', ['Hartslag'], 2)!;
      expect(_show(typo.inputSpans), 'Hart [s]slag');
      expect(_show(typo.answerSpans), 'Hartslag');

      final missing = closestTypo('hartlag', ['hartslag'], 2)!;
      expect(_show(missing.answerSpans), 'hart[s]lag');

      final swapped = closestTypo('hatrslag', ['hartslag'], 2)!;
      expect(_show(swapped.inputSpans), 'ha[tr]slag');
      expect(_show(swapped.answerSpans), 'ha[rt]slag');
    });
  });

  group('SetConfig.grade', () {
    final config = SetConfig(answers: ['cat', 'car', 'heart']);

    test('a typo claims a free slot', () {
      final grade = config.grade(['cat', 'car', 'haert'], 2);
      expect(grade.allCorrect, isTrue);
      expect(grade.typoMatches.single.answer, 'heart');
      expect(grade.withoutTypos().allCorrect, isFalse);
      expect(grade.withoutTypos().missed, ['heart']);
    });

    test('exact matches claim before typos', () {
      final grade = config.grade(['caz', 'cat'], 1);
      expect(grade.matchAt(1), 'cat');
      expect(grade.matchAt(0), 'car');
    });

    test('a typo of a given answer does not steal another slot', () {
      final grade = config.grade(['cat', 'caat'], 2);
      expect(grade.matchAt(1), isNull);
      expect(grade.missed, ['car', 'heart']);
    });

    test('tolerance 0 is exact only', () {
      expect(config.grade(['cat', 'car', 'haert'], 0).allCorrect, isFalse);
    });
  });

  group('SortingConfig.typoAt', () {
    final config =
        SortingConfig(items: ['mitochondria', 'nucleus'], showPreFilled: false);

    test('a slip in the right position is a typo', () {
      expect(config.typoAt(0, 'mitochondira', 2), isNotNull);
    });

    test('another position\'s item is an ordering error, not a typo', () {
      final close = SortingConfig(items: ['abcd', 'abce'], showPreFilled: false);
      expect(close.typoAt(0, 'abce', 2), isNull);
      expect(close.typoAt(0, 'abcf', 2), isNotNull);
    });

    test('an exact match is not a typo', () {
      expect(config.typoAt(1, 'Nucleus', 2), isNull);
    });
  });
}
