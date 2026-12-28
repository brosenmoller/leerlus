import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/services/review_log_service.dart' show ReviewLogEntry;

/// Why an encouraging message is shown.
enum EncouragementKind {
  combo,

  /// A correct answer after a run of misses.
  comeback,

  halfway,

  /// Another round number of answers in a long session.
  steady,

  oneMore,
}

/// What an SRS answer did to a card.
class CardTransition {
  /// First studied, and not answered Again.
  final bool newLearned;

  /// Moved from (re)learning into review.
  final bool promoted;

  /// Next review at least [SessionTracker.restingLongThreshold] away.
  final bool restingLong;

  /// Answered Again while in review.
  final bool lapsed;

  const CardTransition({
    this.newLearned = false,
    this.promoted = false,
    this.restingLong = false,
    this.lapsed = false,
  });

  static const none = CardTransition();

  /// [before] is null for a card without stored data.
  factory CardTransition.of(UserQuestionData? before, UserQuestionData after,
      SrsQuality quality, DateTime now) {
    final prior = before == null
        ? ReviewLogEntry.stateNew
        : ReviewLogEntry.priorStateOf(before);
    final state = ReviewLogEntry.priorStateOf(after);
    final again = quality == SrsQuality.again;
    final isNew = prior == ReviewLogEntry.stateNew;
    return CardTransition(
      newLearned: isNew && !again,
      promoted: !isNew &&
          (prior == ReviewLogEntry.stateLearning ||
              prior == ReviewLogEntry.stateRelearning) &&
          state == ReviewLogEntry.stateReview,
      restingLong: !again &&
          after.nextReview.difference(now) >= SessionTracker.restingLongThreshold,
      lapsed: prior == ReviewLogEntry.stateReview && again,
    );
  }
}

/// The effects an answer earns.
class AnswerFeedback {
  /// After this answer; 0 after a miss.
  final int combo;

  /// 0 when no combo broke.
  final int brokenCombo;

  final bool lightning;

  final EncouragementKind? encouragement;

  /// Including this one.
  final int answered;

  const AnswerFeedback({
    required this.combo,
    this.answered = 0,
    this.brokenCombo = 0,
    this.lightning = false,
    this.encouragement,
  });
}

/// Combo, answer times and card transitions of one session. The session screen
/// records final answers and keeps copies for undo.
class SessionTracker {
  /// In questions.
  final int total;

  /// Minimum answers between two messages, combo milestones excepted.
  static const encouragementCooldown = 4;

  /// Minimum length for halfway and steady messages.
  static const longSession = 20;

  static const restingLongThreshold = Duration(days: 30);

  final DateTime startedAt;

  int combo = 0;
  int bestCombo = 0;
  int answered = 0;
  int correct = 0;

  int missStreak = 0;

  /// Whether a correct answer followed two or more misses in a row.
  bool hadComeback = false;

  int newLearned = 0;
  int promoted = 0;
  int restingLong = 0;
  int lapsed = 0;

  final List<Duration> answerTimes = [];

  /// Answer count at the last message.
  int _lastEncouragementAt = -encouragementCooldown;

  SessionTracker({required this.total, DateTime? startedAt})
      : startedAt = startedAt ?? DateTime.now();

  SessionTracker._copy(SessionTracker o)
      : total = o.total,
        startedAt = o.startedAt,
        combo = o.combo,
        bestCombo = o.bestCombo,
        answered = o.answered,
        correct = o.correct,
        missStreak = o.missStreak,
        hadComeback = o.hadComeback,
        newLearned = o.newLearned,
        promoted = o.promoted,
        restingLong = o.restingLong,
        lapsed = o.lapsed,
        _lastEncouragementAt = o._lastEncouragementAt {
    answerTimes.addAll(o.answerTimes);
  }

  SessionTracker copy() => SessionTracker._copy(this);

  void restore(SessionTracker o) {
    combo = o.combo;
    bestCombo = o.bestCombo;
    answered = o.answered;
    correct = o.correct;
    missStreak = o.missStreak;
    hadComeback = o.hadComeback;
    newLearned = o.newLearned;
    promoted = o.promoted;
    restingLong = o.restingLong;
    lapsed = o.lapsed;
    _lastEncouragementAt = o._lastEncouragementAt;
    answerTimes
      ..clear()
      ..addAll(o.answerTimes);
  }

  static bool isComboMilestone(int n) =>
      const {5, 10, 15, 20, 25, 30, 40, 50}.contains(n) || (n > 50 && n % 25 == 0);

  static bool isLightningMilestone(int n) => n == 10 || (n > 0 && n % 25 == 0);

  /// What an answer would earn, without recording it.
  AnswerFeedback preview(bool correct) {
    final next = correct ? combo + 1 : 0;
    final number = answered + 1;
    EncouragementKind? kind;
    if (correct && isComboMilestone(next)) {
      kind = EncouragementKind.combo;
    } else if (number - _lastEncouragementAt >= encouragementCooldown) {
      if (correct && missStreak >= 2) {
        kind = EncouragementKind.comeback;
      } else if (total >= longSession && number == total ~/ 2) {
        kind = EncouragementKind.halfway;
      } else if (total >= 8 && number == total - 1) {
        kind = EncouragementKind.oneMore;
      } else if (total >= longSession && number % longSession == 0) {
        kind = EncouragementKind.steady;
      }
    }
    return AnswerFeedback(
      combo: next,
      answered: number,
      brokenCombo: correct ? 0 : combo,
      lightning: correct && isLightningMilestone(next),
      encouragement: kind,
    );
  }

  /// Records a final answer and returns what it earned.
  AnswerFeedback record(bool correct,
      {Duration? time, CardTransition transition = CardTransition.none}) {
    final feedback = preview(correct);
    answered++;
    if (feedback.encouragement != null) _lastEncouragementAt = answered;
    if (correct) {
      this.correct++;
      if (missStreak >= 2) hadComeback = true;
      missStreak = 0;
    } else {
      missStreak++;
    }
    combo = feedback.combo;
    if (combo > bestCombo) bestCombo = combo;
    if (time != null) answerTimes.add(time);
    if (transition.newLearned) newLearned++;
    if (transition.promoted) promoted++;
    if (transition.restingLong) restingLong++;
    if (transition.lapsed) lapsed++;
    return feedback;
  }
}
