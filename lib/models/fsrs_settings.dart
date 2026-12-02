import 'package:fsrs/fsrs.dart' as fsrs;

/// Which scheduler drives spaced repetition. See CLAUDE.md "SRS scheduling".
enum SrsAlgorithm { sm2, fsrs }

/// The FSRS knobs. The maximum interval is shared with SM-2
/// ([SrsSettings.maxIntervalDays]) and passed in separately.
class FsrsSettings {
  static const double defaultDesiredRetention = 0.9;
  static const double minDesiredRetention = 0.7;
  static const double maxDesiredRetention = 0.97;
  static const List<int> defaultLearningStepsMinutes = [1, 10];
  static const List<int> defaultRelearningStepsMinutes = [10];

  /// Target probability of recalling a card when it comes due. Higher means
  /// shorter intervals and more reviews.
  final double desiredRetention;

  /// Short steps a new card goes through before it graduates.
  final List<int> learningStepsMinutes;

  /// Short steps a lapsed card goes through before it returns to review.
  final List<int> relearningStepsMinutes;

  /// The 21 FSRS-6 model weights, or null for the package defaults. Set from
  /// the output of the optimizer (`tool/fsrs_optimize.py`).
  final List<double>? parameters;

  const FsrsSettings({
    this.desiredRetention = defaultDesiredRetention,
    this.learningStepsMinutes = defaultLearningStepsMinutes,
    this.relearningStepsMinutes = defaultRelearningStepsMinutes,
    this.parameters,
  });

  /// The weights the scheduler actually uses.
  List<double> get effectiveParameters =>
      parameters ?? fsrs.defaultParameters;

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
    );
  }

  /// Parses "1, 10" into minutes. Returns null when any entry is not a
  /// positive whole number. An empty string is a valid empty list.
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

  /// Parses 21 comma or space separated numbers within the bounds the
  /// scheduler accepts. Returns null otherwise.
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
