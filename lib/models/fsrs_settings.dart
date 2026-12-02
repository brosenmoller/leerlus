import 'package:fsrs/fsrs.dart' as fsrs;

/// Which scheduler drives spaced repetition: SM-2
/// (`UserQuestionData.updateAfterAnswer`) or FSRS (`FsrsScheduler`).
enum SrsAlgorithm { sm2, fsrs }

/// The FSRS knobs.
class FsrsSettings {
  /// What "no limit" hands the package: its own default, 100 years.
  static const int noLimitDays = 36500;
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

  /// Longest interval a card can get, or null for no limit (the default, as
  /// in the reference implementations and Anki). Separate from SM-2's
  /// [SrsSettings.maxIntervalDays]: a cap makes FSRS review well-known cards
  /// at a higher recall than the desired retention, which wastes reviews.
  final int? maxIntervalDays;

  const FsrsSettings({
    this.desiredRetention = defaultDesiredRetention,
    this.learningStepsMinutes = defaultLearningStepsMinutes,
    this.relearningStepsMinutes = defaultRelearningStepsMinutes,
    this.parameters,
    this.maxIntervalDays,
  });

  /// The weights the scheduler actually uses.
  List<double> get effectiveParameters =>
      parameters ?? fsrs.defaultParameters;

  /// The maximum interval the scheduler actually uses.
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

  /// A copy with the maximum interval set to [days] (null for no limit),
  /// which [copyWith] cannot express.
  FsrsSettings withMaxInterval(int? days) => FsrsSettings(
        desiredRetention: desiredRetention,
        learningStepsMinutes: learningStepsMinutes,
        relearningStepsMinutes: relearningStepsMinutes,
        parameters: parameters,
        maxIntervalDays: days,
      );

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
