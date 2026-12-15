import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/services/origin_log.dart';

/// One SRS answer. Kept forever: it is what the FSRS optimizer trains on and
/// what the retention statistics are computed from.
class ReviewLogEntry extends OriginLogEntry {
  /// The device that recorded it, and its sequence number there. Together
  /// they are the entry's identity.
  @override
  final String origin;
  @override
  final int seq;
  final String questionId;
  final DateTime reviewedAt;
  final SrsQuality quality;

  /// The card's state before this answer (`fsrs.State` numbering, plus 0 for
  /// a card that was never studied). The optimizer only trains on cards whose
  /// history starts at 0.
  final int priorState;

  /// The scheduler that handled the answer (`SrsAlgorithm.name`).
  final String algorithm;

  const ReviewLogEntry({
    required this.origin,
    required this.seq,
    required this.questionId,
    required this.reviewedAt,
    required this.quality,
    required this.priorState,
    required this.algorithm,
  });

  static const int stateNew = 0;
  static const int stateLearning = 1;
  static const int stateReview = 2;
  static const int stateRelearning = 3;

  /// The state of [d] before an answer, for either scheduler.
  static int priorStateOf(UserQuestionData d) {
    if (d.fsrsState != null) return d.fsrsState!;
    if (!d.hasProgress) return stateNew;
    if (d.streak > 0) return stateReview;
    return d.intervalSeconds >= 24 * 3600 ? stateRelearning : stateLearning;
  }

  @override
  Map<String, dynamic> toJson() => {
        'o': origin,
        'n': seq,
        'q': questionId,
        't': reviewedAt.toUtc().millisecondsSinceEpoch,
        'r': quality.index + 1,
        's': priorState,
        'a': algorithm,
      };

  /// Null for an entry that does not parse, so one bad row from a peer cannot
  /// abort a sync.
  static ReviewLogEntry? tryParse(Map raw) {
    try {
      final rating = (raw['r'] as num).toInt();
      if (rating < 1 || rating > 4) return null;
      return ReviewLogEntry(
        origin: raw['o'] as String,
        seq: (raw['n'] as num).toInt(),
        questionId: raw['q'] as String,
        reviewedAt: DateTime.fromMillisecondsSinceEpoch(
            (raw['t'] as num).toInt(),
            isUtc: true),
        quality: SrsQuality.values[rating - 1],
        priorState: (raw['s'] as num?)?.toInt() ?? stateNew,
        algorithm: raw['a'] as String? ?? 'sm2',
      );
    } catch (_) {
      return null;
    }
  }
}

/// Append-only log of every SRS answer, in the Hive box [boxName]. See
/// [OriginLog] for the keying and sync scheme.
class ReviewLogService extends OriginLog<ReviewLogEntry> {
  static final ReviewLogService _instance = ReviewLogService._internal();
  factory ReviewLogService() => _instance;
  ReviewLogService._internal() : super(boxName);

  static const String boxName = 'reviewLogs';

  @override
  ReviewLogEntry? parse(Map raw) => ReviewLogEntry.tryParse(raw);

  /// Records an answer to [questionId]. [priorState] is the card's state
  /// before the answer ([ReviewLogEntry.priorStateOf]).
  Future<ReviewLogEntry> record({
    required String questionId,
    required SrsQuality quality,
    required int priorState,
    required String algorithm,
    DateTime? reviewedAt,
  }) =>
      append((origin, seq) => ReviewLogEntry(
            origin: origin,
            seq: seq,
            questionId: questionId,
            reviewedAt: (reviewedAt ?? DateTime.now()).toUtc(),
            quality: quality,
            priorState: priorState,
            algorithm: algorithm,
          ));

  /// The log as CSV for `tool/fsrs_optimize.py`, oldest first.
  String toCsv() {
    final rows = entries.toList()
      ..sort((a, b) => a.reviewedAt.compareTo(b.reviewedAt));
    final buf = StringBuffer(
        'question_id,reviewed_at_ms,rating,prior_state,algorithm\n');
    for (final e in rows) {
      buf.writeln('${e.questionId},${e.reviewedAt.millisecondsSinceEpoch},'
          '${e.quality.index + 1},${e.priorState},${e.algorithm}');
    }
    return buf.toString();
  }
}
