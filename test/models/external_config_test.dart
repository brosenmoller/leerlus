import 'package:flutter_test/flutter_test.dart';
import 'package:leerlus/models/answer_configs.dart';
import 'package:leerlus/models/user_question_data.dart';

/// Tests for [ExternalConfig]: its JSON form, which platforms it can be
/// practised on, and how a round's score maps to an SRS grade.
void main() {
  group('gradeFor', () {
    SrsQuality grade(int correct, int total, double target) =>
        ExternalConfig.gradeFor(correct, total, target);

    test('at a 0.95 target: 95 / 85 / 75, boundaries inclusive', () {
      expect(grade(100, 100, 0.95), SrsQuality.easy);
      expect(grade(95, 100, 0.95), SrsQuality.easy);
      expect(grade(94, 100, 0.95), SrsQuality.good);
      expect(grade(85, 100, 0.95), SrsQuality.good);
      expect(grade(84, 100, 0.95), SrsQuality.hard);
      expect(grade(75, 100, 0.95), SrsQuality.hard);
      expect(grade(74, 100, 0.95), SrsQuality.again);
      expect(grade(0, 100, 0.95), SrsQuality.again);
    });

    test('follows a 0.90 target: 90 / 80 / 70', () {
      expect(grade(90, 100, 0.9), SrsQuality.easy);
      expect(grade(89, 100, 0.9), SrsQuality.good);
      // 0.9 - 0.1 is 0.7999... in floating point; 80% must still be good.
      expect(grade(80, 100, 0.9), SrsQuality.good);
      expect(grade(79, 100, 0.9), SrsQuality.hard);
      expect(grade(70, 100, 0.9), SrsQuality.hard);
      expect(grade(69, 100, 0.9), SrsQuality.again);
    });

    test('a typical score', () {
      expect(grade(38, 45, 0.95), SrsQuality.hard); // 84.4%
      expect(grade(38, 45, 0.9), SrsQuality.good);
    });

    test('a zero total is again, not a crash', () {
      expect(grade(0, 0, 0.9), SrsQuality.again);
    });

    test('passed is anything above again at the default target', () {
      expect(ExternalConfig.passed(75, 100), isTrue);
      expect(ExternalConfig.passed(74, 100), isFalse);
    });
  });

  group('platforms', () {
    test('a website works everywhere', () {
      final c = ExternalConfig(url: 'https://example.org');
      for (final p in ExternalConfig.allPlatforms) {
        expect(c.compatibleWith(p), isTrue, reason: p);
      }
    });

    test('an app only works where it is available', () {
      final c = ExternalConfig(appInstructions: 'ECG app', appPlatforms: {'android'});
      expect(c.compatibleWith('android'), isTrue);
      expect(c.compatibleWith('windows'), isFalse);
      expect(c.appAvailableOn('ios'), isFalse);
    });

    test('blank fields count as absent', () {
      final c = ExternalConfig(url: '  ', appInstructions: ' ');
      expect(c.websiteAvailable, isFalse);
      expect(c.hasApp, isFalse);
      expect(c.compatibleWith('android'), isFalse);
    });
  });

  group('json', () {
    test('round trips', () {
      final c = ExternalConfig.fromJson(ExternalConfig(
        url: 'https://example.org',
        appInstructions: 'Do level 3',
        appPlatforms: {'ios', 'windows'},
        itemCount: 45,
      ).toJson());
      expect(c.url, 'https://example.org');
      expect(c.appInstructions, 'Do level 3');
      expect(c.appPlatforms, {'ios', 'windows'});
      expect(c.itemCount, 45);
    });

    test('missing fields take the defaults', () {
      final c = ExternalConfig.fromJson(const {});
      expect(c.url, isNull);
      expect(c.appInstructions, isNull);
      expect(c.appPlatforms, ExternalConfig.defaultAppPlatforms);
      expect(c.itemCount, 10);
    });
  });
}
