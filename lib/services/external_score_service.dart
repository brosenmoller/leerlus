import 'package:leerlus/services/origin_log.dart';

/// One round of an external quiz.
class ExternalScoreEntry extends OriginLogEntry {
  @override
  final String origin;
  @override
  final int seq;
  final String questionId;
  final DateTime playedAt;
  final int correct;
  final int total;

  const ExternalScoreEntry({
    required this.origin,
    required this.seq,
    required this.questionId,
    required this.playedAt,
    required this.correct,
    required this.total,
  });

  double get fraction => total <= 0 ? 0 : correct / total;

  @override
  Map<String, dynamic> toJson() => {
        'o': origin,
        'n': seq,
        'q': questionId,
        't': playedAt.toUtc().millisecondsSinceEpoch,
        'c': correct,
        'm': total,
      };

  static ExternalScoreEntry? tryParse(Map raw) {
    try {
      final correct = (raw['c'] as num).toInt();
      final total = (raw['m'] as num).toInt();
      if (total < 1 || correct < 0 || correct > total) return null;
      return ExternalScoreEntry(
        origin: raw['o'] as String,
        seq: (raw['n'] as num).toInt(),
        questionId: raw['q'] as String,
        playedAt: DateTime.fromMillisecondsSinceEpoch(
            (raw['t'] as num).toInt(),
            isUtc: true),
        correct: correct,
        total: total,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Scores of external quizzes. Separate from the review log, since a round
/// score is not one recall. See [OriginLog] for keying and sync.
class ExternalScoreService extends OriginLog<ExternalScoreEntry> {
  static final ExternalScoreService _instance =
      ExternalScoreService._internal();
  factory ExternalScoreService() => _instance;
  ExternalScoreService._internal() : super(boxName);

  static const String boxName = 'externalScores';

  @override
  ExternalScoreEntry? parse(Map raw) => ExternalScoreEntry.tryParse(raw);

  Future<void> record({
    required String questionId,
    required int correct,
    required int total,
    DateTime? playedAt,
  }) =>
      append((origin, seq) => ExternalScoreEntry(
            origin: origin,
            seq: seq,
            questionId: questionId,
            playedAt: (playedAt ?? DateTime.now()).toUtc(),
            correct: correct,
            total: total,
          ));

  /// Oldest first.
  List<ExternalScoreEntry> entriesFor(String questionId) =>
      entries.where((e) => e.questionId == questionId).toList()
        ..sort((a, b) => a.playedAt.compareTo(b.playedAt));
}
