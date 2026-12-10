import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:leerlus/models/answer_configs.dart';
import 'package:leerlus/models/answer_type.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/utils/media_paths.dart';

void main() {
  group('FlashcardConfig media variants', () {
    test('zero or one attachment serializes exactly as before', () {
      final none = FlashcardConfig.withMedia(frontText: 'a', backText: 'b');
      expect(none.toJson(), {'frontText': 'a', 'backText': 'b'});

      final one = FlashcardConfig.withMedia(
        frontText: 'a',
        frontMedia: ['x.png'],
        backMedia: ['y.mp3'],
      );
      expect(one.toJson(), {
        'frontText': 'a',
        'frontImagePath': 'x.png',
        'backImagePath': 'y.mp3',
      });
    });

    test('several attachments keep the first under the single key', () {
      final config = FlashcardConfig.withMedia(
        frontMedia: ['a.png', 'b.png', 'c.png'],
        backMedia: ['d.png'],
      );
      final json = config.toJson();
      expect(json['frontImagePath'], 'a.png');
      expect(json['frontMediaVariants'], ['a.png', 'b.png', 'c.png']);
      expect(json['backImagePath'], 'd.png');
      expect(json.containsKey('backMediaVariants'), isFalse);

      final back = FlashcardConfig.fromJson(json);
      expect(back.frontMedia, ['a.png', 'b.png', 'c.png']);
      expect(back.backMedia, ['d.png']);
    });

    test('old JSON without variant lists reads as before', () {
      final config = FlashcardConfig.fromJson(
          {'frontText': 'a', 'frontImagePath': 'x.png'});
      expect(config.frontMedia, ['x.png']);
      expect(config.backMedia, isEmpty);
      expect(config.frontMediaVariants, isNull);
    });

    test('a one-item variant list is dropped', () {
      final config = FlashcardConfig.fromJson({
        'frontImagePath': 'x.png',
        'frontMediaVariants': ['x.png'],
      });
      expect(config.frontMediaVariants, isNull);
      expect(config.toJson().containsKey('frontMediaVariants'), isFalse);
    });
  });

  group('flashcard media paths', () {
    final config = <String, dynamic>{
      'frontText': 'a',
      'frontImagePath': '/abs/a.png',
      'frontMediaVariants': ['/abs/a.png', '/abs/b.png'],
      'backImagePath': '/abs/c.mp3',
    };

    test('flashcardConfigMediaPaths lists every attachment once', () {
      expect(flashcardConfigMediaPaths(config),
          {'/abs/a.png', '/abs/b.png', '/abs/c.mp3'});
      expect(flashcardConfigMediaPaths(null), isEmpty);
    });

    test('basenameConfigImagePaths reduces and collects the variants', () {
      final collected = <String>{};
      final result =
          basenameConfigImagePaths(config, 'flashcard', collect: collected);
      expect(result['frontImagePath'], 'a.png');
      expect(result['frontMediaVariants'], ['a.png', 'b.png']);
      expect(result['backImagePath'], 'c.mp3');
      expect(result['frontText'], 'a');
      expect(collected, {'a.png', 'b.png', 'c.mp3'});
    });
  });

  group('QuestionData.pickMediaVariant', () {
    QuestionData question({String? imagePath, List<String> variants = const []}) =>
        QuestionData(
          id: 'q',
          questionVariants: const ['q'],
          answerType: AnswerType.sorting,
          imagePath: imagePath,
          imagePathVariants: variants,
        );

    test('falls back to imagePath, or null', () {
      expect(question().pickMediaVariant(), isNull);
      expect(question(imagePath: 'a.png').pickMediaVariant(), 'a.png');
    });

    test('picks among all variants', () {
      final q = question(imagePath: 'a.png', variants: ['a.png', 'b.png', 'c.png']);
      final random = Random(1);
      final seen = {for (var i = 0; i < 60; i++) q.pickMediaVariant(random)};
      expect(seen, {'a.png', 'b.png', 'c.png'});
    });
  });
}
