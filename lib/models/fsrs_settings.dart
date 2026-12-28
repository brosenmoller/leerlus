import 'package:fsrs/fsrs.dart' as fsrs;

/// SM-2 is `UserQuestionData.updateAfterAnswer`, FSRS is `FsrsScheduler`.
enum SrsAlgorithm { sm2, fsrs }

class FsrsSettings {
  /// The package's own default, 100 years.
  static const int noLimitDays = 36500;
  static const double defaultDesiredRetention = 0.9;
  static const double minDesiredRetention = 0.7;
  static const double maxDesiredRetention = 0.97;
  static const List<int> defaultLearningStepsMinutes = [1, 10];
  static const List<int> defaultRelearningStepsMinutes = [10];

  /// Target recall probability when a card comes due. Higher means more
  /// reviews.
  final double desiredRetention;

  /// Steps before a new card graduates.
  final List<int> learningStepsMinutes;

  /// Steps before a lapsed card returns to review.
  final List<int> relearningStepsMinutes;

  /// The 21 FSRS-6 weights from `tool/fsrs_optimize.py`. Null = package
  /// defaults.
  final List<double>? parameters;

  /// Null = no limit (default). Separate from SM-2's maximum: a cap makes FSRS
  /// review mature cards above the desired retention.
  final int? maxIntervalDays;

  const FsrsSettings({
    this.desiredRetention = defaultDesiredRetention,
    this.learningStepsMinutes = defaultLearningStepsMinutes,
    this.relearningStepsMinutes = defaultRelearningStepsMinutes,
    this.parameters,
    this.maxIntervalDays,
  });

  List<double> get effectiveParameters =>
      parameters ?? fsrs.defaultParameters;

  int get effectiveMaxIntervalDays => maxIntervalDays ?? noLimitDays;

  FsrsSettings copyWith({
    double? desiredRetention,
    List<int>? learningStepsMinutes,
    List<int>? relearningStepsMinutes,
  }) {
    return FsrsSettings(
      desiredRetention: desiredRetention ?? this.desiredRetention,
      learningStepsMinutes: learningStepsMinutes ?? this.learningStepsMinutes,
      relearningStepsMinutes:
          relearningStepsMinutes ?? this.relearningStepsMinutes,
      parameters: parameters,
      maxIntervalDays: maxIntervalDays,
    );
  }

  /// Unlike [copyWith], can set null (no limit).
  FsrsSettings withMaxInterval(int? days) => FsrsSettings(
        desiredRetention: desiredRetention,
        learningStepsMinutes: learningStepsMinutes,
        relearningStepsMinutes: relearningStepsMinutes,
        parameters: parameters,
        maxIntervalDays: days,
      );

  /// Parses "1, 10" into minutes. Null when an entry is not a positive whole
  /// number; an empty string gives an empty list.
  static List<int>? parseSteps(String text) {
    final parts = text
        .split(RegExp(r'[,\s]+'))
        .where((s) => s.isNotEmpty)
        .toList();
    final out = <int>[];
    for (final part in parts) {
      final v = int.tryParse(part);
      if (v == null || v <= 0) return null;
      out.add(v);
    }
    return out;
  }

  static String formatSteps(List<int> steps) => steps.join(', ');

  /// Parses 21 comma or space separated numbers. Null when the count or a bound
  /// is wrong.
  static List<double>? parseParameters(String text) {
    final parts = text
        .replaceAll(RegExp(r'[\[\]]'), ' ')
        .split(RegExp(r'[,\s]+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.length != fsrs.defaultParameters.length) return null;
    final out = <double>[];
    for (var i = 0; i < parts.length; i++) {
      final v = double.tryParse(parts[i]);
      if (v == null ||
          v < fsrs.lowerBoundsParameters[i] ||
          v > fsrs.upperBoundsParameters[i]) {
        return null;
      }
      out.add(v);
    }
    return out;
  }

  static String formatParameters(List<double> w) =>
      w.map((v) => v.toStringAsFixed(4)).join(', ');
}
