import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/services/review_log_service.dart' show ReviewLogEntry;

/// Why an encouraging message is shown during a session. The screen words it
/// (several variants each) through the localizations.
enum EncouragementKind {
  /// A combo milestone was reached.
  combo,

  /// A correct answer after a run of misses.
  comeback,

  /// Halfway through a long session.
  halfway,

  /// Another round number of answers in a long session.
  steady,

  /// Only one question left.
  oneMore,
}

/// What a card's SRS answer did to it, for the end-of-session highlights.
class CardTransition {
  /// A card studied for the first time and not answered Again.
  final bool newLearned;

  /// A learning or relearning card that moved into review.
  final bool promoted;

  /// The card's next review is [SessionTracker.restingLongThreshold] or more away.
  final bool restingLong;

  /// A card in review answered Again.
  final bool lapsed;

  const CardTransition({
    this.newLearned = false,
    this.promoted = false,
    this.restingLong = false,
    this.lapsed = false,
  });

  static const none = CardTransition();

  /// Compares a card before and after an answer. [before] is null for a card
  /// that had no stored data yet.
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

/// The in-session effects an answer earns, computed before it is recorded so
/// the screen can celebrate at once.
class AnswerFeedback {
  /// The combo after this answer (0 after a miss).
  final int combo;

  /// The combo this answer broke, 0 when it broke none.
  final int brokenCombo;

  /// A combo milestone big enough for the lightning strike.
  final bool lightning;

  /// An encouraging message to show, or null.
  final EncouragementKind? encouragement;

  /// Answers in the session, this one included.
  final int answered;

  const AnswerFeedback({
    required this.combo,
    this.answered = 0,
    this.brokenCombo = 0,
    this.lightning = false,
    this.encouragement,
  });
}

/// Counts what happens in one quiz or SRS session: the combo, answer times
/// and (in SRS) what answers did to cards. Owned by the session screen, which
/// records each answer once it is final and keeps copies for undo.
class SessionTracker {
  /// Session length in questions, for the halfway and one-more messages.
  final int total;

  /// Questions between two messages (combo milestones excepted).
  static const encouragementCooldown = 4;

  /// From this length on a session gets halfway and steady messages.
  static const longSession = 20;

  static const restingLongThreshold = Duration(days: 30);

  final DateTime startedAt;

  int combo = 0;
  int bestCombo = 0;
  int answered = 0;
  int correct = 0;

  /// Misses in a row right now.
  int missStreak = 0;

  /// Whether any answer this session came after two or more misses in a row
  /// and was correct.
  bool hadComeback = false;

  int newLearned = 0;
  int promoted = 0;
  int restingLong = 0;
  int lapsed = 0;

  final List<Duration> answerTimes = [];

  /// The answer count when the last message was shown.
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

  /// A snapshot for undo.
  SessionTracker copy() => SessionTracker._copy(this);

  /// Puts back a [copy] taken earlier.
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

  /// Combo milestones that earn a message.
  static bool isComboMilestone(int n) =>
      const {5, 10, 15, 20, 25, 30, 40, 50}.contains(n) || (n > 50 && n % 25 == 0);

  /// Combo milestones that earn the lightning strike: 10, then every 25.
  static bool isLightningMilestone(int n) => n == 10 || (n > 0 && n % 25 == 0);

  /// What answering the current question [correct]ly or not would earn,
  /// without recording it. [record] computes the same thing.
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

  /// Records a final answer and returns what it earned (as [preview] did).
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
