import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/services/fsrs_scheduler.dart';
import 'package:leerlus/services/review_log_service.dart';

/// The statistics screen's "Memory" card. Derived locally from the SRS data
/// and the review log, so nothing here needs syncing of its own.
class MemoryStats {
  /// Share of answers to review-state cards in the last 30 days that were not
  /// Again: the retention actually achieved. Null without such answers.
  final double? trueRetention;
  final int reviewCount;

  /// Mean predicted recall probability of the studied, enrolled cards right
  /// now (SM-2 cards are converted on the fly). Null without studied cards.
  final double? averageRetrievability;

  /// Enrolled cards due within 7 days, overdue ones included.
  final int dueNextWeek;

  const MemoryStats({
    required this.trueRetention,
    required this.reviewCount,
    required this.averageRetrievability,
    required this.dueNextWeek,
  });

  static MemoryStats compute({
    required Iterable<UserQuestionData> cards,
    required Iterable<ReviewLogEntry> logs,
    required FsrsScheduler scheduler,
    DateTime? now,
  }) {
    final at = now ?? DateTime.now();
    final since = at.subtract(const Duration(days: 30));
    var reviews = 0, passed = 0;
    for (final e in logs) {
      if (e.priorState != ReviewLogEntry.stateReview) continue;
      if (e.reviewedAt.isBefore(since)) continue;
      reviews++;
      if (e.quality != SrsQuality.again) passed++;
    }

    final weekEnd = at.add(const Duration(days: 7));
    var due = 0, rCount = 0;
    var rSum = 0.0;
    for (final d in cards) {
      if (!d.spacedRepetitionEnabled || d.queued) continue;
      if (d.nextReview.isBefore(weekEnd)) due++;
      final r = scheduler.retrievability(d, now: at);
      if (r != null) {
        rSum += r;
        rCount++;
      }
    }

    return MemoryStats(
      trueRetention: reviews == 0 ? null : passed / reviews,
      reviewCount: reviews,
      averageRetrievability: rCount == 0 ? null : rSum / rCount,
      dueNextWeek: due,
    );
  }
}
