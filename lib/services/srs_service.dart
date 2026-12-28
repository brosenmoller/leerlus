import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:leerlus/models/answer_configs.dart' show ExternalConfig;
import 'package:leerlus/models/answer_type.dart';
import 'package:leerlus/models/fsrs_settings.dart';
import 'package:leerlus/models/map_border_mode.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/models/quiz_data.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/services/external_score_service.dart';
import 'package:leerlus/services/fsrs_scheduler.dart';
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/services/review_log_service.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/utils/hive_safe_open.dart';

/// What [SrsService.undo] needs to take back one answer.
class SrsUndo {
  final String questionId;

  /// A copy of the stored entry before the answer; null if there was none.
  final UserQuestionData? before;

  /// The review log entry the answer appended.
  final String logKey;

  const SrsUndo({
    required this.questionId,
    required this.before,
    required this.logKey,
  });
}

class SrsService {
  static final SrsService _instance = SrsService._internal();
  factory SrsService() => _instance;
  SrsService._internal();
  bool _initialized = false;

  static const String boxName = 'userQuestions';
  late Box<UserQuestionData> _userQuestionBox;

  final QuestionService _questionService = QuestionService();

  /// Bumped whenever a question's SRS enrollment changes, so widgets that show
  /// aggregate enrollment state (e.g. [FolderTile]) can refresh reactively
  /// rather than only on a fresh build.
  final ValueNotifier<int> enrollmentRevision = ValueNotifier<int>(0);

  /// Initialize Hive box
  Future<void> init() async {
    if (_initialized) { return; }
    _userQuestionBox = await openBoxSafely<UserQuestionData>(boxName);
    // Every answer is logged, so the logs open with the SRS data.
    await ReviewLogService().init();
    await ExternalScoreService().init();
    _initialized = true;
  }

  Box<UserQuestionData> get _box {
    if (!_initialized) throw Exception('SRSService not initialized');
    return _userQuestionBox;
  }

  /// Get UserQuestionData for a specific question
  UserQuestionData getUserData(QuestionData question) {
    UserQuestionData? userData = _box.get(question.id);
    if (userData == null) {
      final settings = SettingsService().srsSettings;
      userData = UserQuestionData(
        questionId: question.id,
        easeFactor: settings.initialEase,
      );
      // Intentionally NOT persisted. A default placeholder just means "no SRS
      // data yet"; persisting it (with spacedRepetitionEnabled:false and
      // lastReviewed:now) used to pollute the box with disabled entries whose
      // fresh timestamp could win a sync last-write-wins merge and wrongly
      // disable a question that was enrolled on another device. Callers that
      // actually change state (enroll/answer) persist explicitly.
    }
    return userData;
  }

  /// The stored entry for [questionId], or null when it has no SRS data yet.
  UserQuestionData? getStoredUserData(String questionId) => _box.get(questionId);

  /// Sets the User Data's spacedRepetitionEnabled for this question to 'enabled'
  Future<void> setQuestionSrs(QuestionData question, bool enabled) async {
    final userData = getUserData(question);
    userData.spacedRepetitionEnabled = enabled;
    userData.enrollmentChangedAt = DateTime.now();
    userData.queued = enabled && _shouldQueue(userData);
    await _box.put(question.id, userData);
    enrollmentRevision.value++;
  }

  /// A freshly enrolled card waits in the new-question queue when the limit is
  /// on and it has never been studied. Re-enrolling a studied card keeps it in
  /// rotation. An external quiz never waits: it is a reminder the user added
  /// on purpose, not a new fact to pace.
  bool _shouldQueue(UserQuestionData data) =>
      SettingsService().newCardLimitEnabled &&
      !data.hasProgress &&
      !_isExternal(data.questionId);

  bool _isExternal(String questionId) =>
      _questionService.getQuestion(questionId)?.answerType ==
      AnswerType.external;

  /// Enroll [questionId] in SRS iff its quiz already has SRS enabled (any other
  /// question in the quiz is enrolled). Call right after inserting a new question.
  /// A fresh card is due immediately (nextReview defaults to now).
  Future<void> enrollIfQuizEnabled(String quizId, String questionId) async {
    final quiz = _questionService.getQuiz(quizId);
    if (quiz == null) return;
    final quizEnabled = quiz.questionIds
        .where((id) => id != questionId)
        .any((id) => _box.get(id)?.spacedRepetitionEnabled ?? false);
    if (!quizEnabled) return;

    final data = _box.get(questionId) ??
        UserQuestionData(
          questionId: questionId,
          easeFactor: SettingsService().srsSettings.initialEase,
        );
    data.spacedRepetitionEnabled = true;
    data.enrollmentChangedAt = DateTime.now();
    data.queued = _shouldQueue(data);
    await _box.put(questionId, data);
    await releaseNewCards();
  }

  /// Back-fill: ensure every question in an SRS-enabled quiz is itself enrolled.
  /// A quiz counts as SRS-enabled if any of its questions is enrolled. Idempotent
  /// and cheap (in-memory reads; only writes questions that actually change), so it
  /// is safe to run on every startup. Returns the number of questions newly enrolled.
  Future<int> reconcileQuizEnrollment() async {
    int changed = 0;
    for (final quiz in _questionService.getAllQuizzes()) {
      final ids = quiz.questionIds;
      final quizEnabled =
          ids.any((id) => _box.get(id)?.spacedRepetitionEnabled ?? false);
      if (!quizEnabled) continue;
      for (final id in ids) {
        final data = _box.get(id);
        if (data != null && data.spacedRepetitionEnabled) continue;
        final entry = data ??
            UserQuestionData(
              questionId: id,
              easeFactor: SettingsService().srsSettings.initialEase,
            );
        entry.spacedRepetitionEnabled = true;
        entry.enrollmentChangedAt = DateTime.now();
        entry.queued = _shouldQueue(entry);
        await _box.put(id, entry);
        changed++;
      }
    }
    if (changed > 0) await releaseNewCards();
    return changed;
  }

  // ── New-question queue ────────────────────────────────────────────────────

  /// Enrolled cards still waiting in the new-question queue.
  int get queuedCount => _box.values
      .where((d) => d.spacedRepetitionEnabled && d.queued && !d.suspended)
      .length;

  /// Moves queued never-studied cards into rotation.
  ///
  /// - Limit off: releases the whole queue.
  /// - [manual]: releases the next batch of `limit` cards, ignoring the daily
  ///   budget and leaving it untouched.
  /// - Otherwise (the daily top-up): releases at most `limit` cards per day,
  ///   and only enough to bring the active never-studied pool back up to
  ///   `limit`, so unstudied new cards never pile up.
  ///
  /// Idempotent within a day, so it is safe to call on every screen visit.
  /// Returns the number of cards released.
  Future<int> releaseNewCards({bool manual = false}) async {
    final settings = SettingsService();
    final queue = _queueInOrder();
    if (queue.isEmpty) return 0;

    final int count;
    if (!settings.newCardLimitEnabled) {
      count = queue.length;
    } else {
      final limit = settings.srsNewCardLimit;
      if (manual) {
        count = limit;
      } else {
        final activeNew = _box.values
            .where((d) =>
                d.spacedRepetitionEnabled &&
                !d.queued &&
                !d.suspended &&
                !d.hasProgress &&
                !_isExternal(d.questionId))
            .length;
        final budget = limit - settings.newCardsReleasedToday;
        final room = limit - activeNew;
        count = budget < room ? budget : room;
      }
    }
    if (count <= 0) return 0;

    final now = DateTime.now();
    final released = queue.take(count).toList();
    for (final data in released) {
      data.queued = false;
      data.nextReview = now;
      await _box.put(data.questionId, data);
    }
    if (!manual && settings.newCardLimitEnabled) {
      await settings.addNewCardsReleasedToday(released.length);
    }
    enrollmentRevision.value++;
    return released.length;
  }

  /// Queued cards, oldest enrollment first. Ties (a whole quiz enrolled at
  /// once) keep the quiz's own question order.
  List<UserQuestionData> _queueInOrder() {
    final queue = _box.values
        .where((d) => d.spacedRepetitionEnabled && d.queued && !d.suspended)
        .toList();
    if (queue.isEmpty) return queue;

    final position = <String, int>{};
    for (final quiz in _questionService.getAllQuizzes()) {
      for (final id in quiz.questionIds) {
        position.putIfAbsent(id, () => position.length);
      }
    }
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    queue.sort((a, b) {
      final byTime = (a.enrollmentChangedAt ?? epoch)
          .compareTo(b.enrollmentChangedAt ?? epoch);
      if (byTime != 0) return byTime;
      return (position[a.questionId] ?? position.length)
          .compareTo(position[b.questionId] ?? position.length);
    });
    return queue;
  }

  /// Puts the Updated User Data into Hive
  Future<void> updateUserData(UserQuestionData userData) async {
    await _box.put(userData.questionId, userData);
    enrollmentRevision.value++;
  }

  /// The FSRS scheduler for the current settings.
  FsrsScheduler get fsrsScheduler =>
      FsrsScheduler(SettingsService().fsrsSettings);

  /// Schedules [data] in place after an answer of [quality], with whichever
  /// algorithm is selected. Pure apart from mutating [data], so the SRS
  /// buttons run it on a copy to preview each grade.
  void applyAnswer(UserQuestionData data, SrsQuality quality) {
    final settings = SettingsService();
    switch (settings.srsAlgorithm) {
      case SrsAlgorithm.sm2:
        data.updateAfterAnswer(quality, settings.srsSettings);
      case SrsAlgorithm.fsrs:
        fsrsScheduler.answer(data, quality);
    }
    if (_isMapRegion(data.questionId)) {
      applyMapStage(data, quality, settings.srsSettings.initialEase,
          mode: settings.mapBorderMode, maxMisses: settings.mapBorderMisses);
    }
  }

  /// Whether an SRS map card with [data] shows its borders under [mode].
  static bool showsMapBorders(UserQuestionData? data, MapBorderMode mode) =>
      switch (mode) {
        MapBorderMode.always => true,
        MapBorderMode.never => false,
        MapBorderMode.mixed => (data?.mapStage ?? 0) == 0,
      };

  /// The border stage of a map card, applied after scheduling [quality].
  ///
  /// In [MapBorderMode.mixed]: with borders (stage 0), the card moves to
  /// stage 1 as soon as it is in review (graduated, or already mature from
  /// before stages existed), and its schedule starts over: learning it
  /// without borders is a new task. Without borders, [maxMisses] Again
  /// answers in a row send it back to stage 0, keeping the schedule the
  /// answer gave it.
  ///
  /// In [MapBorderMode.always] the stage is left alone, so switching back to
  /// mixed promotes the card as mixed would have. In [MapBorderMode.never]
  /// the card is learned without borders, so it moves to stage 1 without a
  /// restart: switching back to mixed must not start it over.
  @visibleForTesting
  static void applyMapStage(
      UserQuestionData data, SrsQuality quality, double initialEase,
      {MapBorderMode mode = MapBorderMode.mixed, int maxMisses = 2}) {
    switch (mode) {
      case MapBorderMode.always:
        return;
      case MapBorderMode.never:
        data.mapStage = 1;
        data.mapStageMisses = 0;
        return;
      case MapBorderMode.mixed:
        break;
    }
    if (data.mapStage == 0) {
      final inReview =
          data.hasFsrsState ? data.fsrsState == 2 : data.streak > 0;
      if (inReview) {
        data.mapStage = 1;
        data.mapStageMisses = 0;
        data.restartSchedule(initialEase, now: data.lastReviewed);
      }
      return;
    }
    if (quality == SrsQuality.again) {
      data.mapStageMisses++;
      if (data.mapStageMisses >= maxMisses) {
        data.mapStage = 0;
        data.mapStageMisses = 0;
      }
    } else {
      data.mapStageMisses = 0;
    }
  }

  bool _isMapRegion(String questionId) =>
      _questionService.getQuestion(questionId)?.answerType ==
      AnswerType.mapRegion;

  /// Update user data after answering a question, and log the answer.
  /// Returns what [undo] needs to take the answer back.
  Future<SrsUndo> updateAfterAnswer(
      QuestionData question, SrsQuality quality) async {
    final before = _box.get(question.id)?.copy();
    final userData = getUserData(question);
    final priorState = ReviewLogEntry.priorStateOf(userData);
    applyAnswer(userData, quality);
    if (quality == SrsQuality.again &&
        priorState == ReviewLogEntry.stateReview) {
      userData.lapses++;
    }
    await _box.put(question.id, userData);
    final entry = await ReviewLogService().record(
      questionId: question.id,
      quality: quality,
      priorState: priorState,
      algorithm: SettingsService().srsAlgorithm.name,
    );
    return SrsUndo(questionId: question.id, before: before, logKey: entry.key);
  }

  /// Takes back an answer recorded by [updateAfterAnswer]: the card returns
  /// to exactly its earlier state (or has no SRS data again, if it had none)
  /// and the answer leaves the review log. Statistics counters are not
  /// reverted: they only grow, and sync merges them by maximum.
  Future<void> undo(SrsUndo step) async {
    final before = step.before;
    if (before == null) {
      await _box.delete(step.questionId);
    } else {
      await _box.put(step.questionId, before.copy());
    }
    await ReviewLogService().removeOwn(step.logKey);
    enrollmentRevision.value++;
  }

  // ── Suspend and leeches ───────────────────────────────────────────────────

  /// Suspends or unsuspends [questionId]. A suspended card is never due and
  /// keeps its schedule, so unsuspending makes it due on its old date.
  Future<void> setSuspended(String questionId, bool value) =>
      setSuspendedAll([questionId], value);

  /// [setSuspended] for several cards in one write and one notification.
  Future<void> setSuspendedAll(Iterable<String> questionIds, bool value) async {
    final now = DateTime.now();
    final changed = <String, UserQuestionData>{};
    for (final id in questionIds) {
      final data = _box.get(id) ??
          UserQuestionData(
            questionId: id,
            easeFactor: SettingsService().srsSettings.initialEase,
          );
      data.suspended = value;
      data.suspendedChangedAt = now;
      changed[id] = data;
    }
    if (changed.isEmpty) return;
    await _box.putAll(changed);
    enrollmentRevision.value++;
  }

  /// Enrolled, suspended cards whose question still exists, most recently
  /// suspended first.
  List<UserQuestionData> suspendedCards() {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    return _box.values
        .where((d) =>
            d.spacedRepetitionEnabled &&
            d.suspended &&
            _questionService.getQuestion(d.questionId) != null)
        .toList()
      ..sort((a, b) => (b.suspendedChangedAt ?? epoch)
          .compareTo(a.suspendedChangedAt ?? epoch));
  }

  /// Enrolled cards with at least [SettingsService.leechThreshold] lapses,
  /// most lapses first. Empty when leech detection is off.
  List<UserQuestionData> leeches() {
    final threshold = SettingsService().leechThreshold;
    if (threshold <= 0) return [];
    return _box.values
        .where((d) =>
            d.spacedRepetitionEnabled &&
            d.lapses >= threshold &&
            _questionService.getQuestion(d.questionId) != null)
        .toList()
      ..sort((a, b) => b.lapses.compareTo(a.lapses));
  }

  /// Whether [data] counts as a leech under the current threshold.
  static bool isLeech(UserQuestionData data) {
    final threshold = SettingsService().leechThreshold;
    return threshold > 0 && data.lapses >= threshold;
  }

  /// Clears the lapse count, e.g. after the card was rewritten. Does not touch
  /// the schedule or [UserQuestionData.lastReviewed], so a sync merge can
  /// bring the old count back from a peer whose schedule wins.
  Future<void> resetLapses(String questionId) => resetLapsesAll([questionId]);

  /// [resetLapses] for several cards in one write and one notification.
  /// Returns the counts it cleared, for [restoreLapses]; cards that had none
  /// are left out.
  Future<Map<String, int>> resetLapsesAll(Iterable<String> questionIds) async {
    final cleared = <String, int>{};
    final changed = <String, UserQuestionData>{};
    for (final id in questionIds) {
      final data = _box.get(id);
      if (data == null || data.lapses == 0) continue;
      cleared[id] = data.lapses;
      data.lapses = 0;
      changed[id] = data;
    }
    if (changed.isEmpty) return cleared;
    await _box.putAll(changed);
    enrollmentRevision.value++;
    return cleared;
  }

  /// Takes back a [resetLapsesAll]. Adds to the current count, so a lapse
  /// made since the reset is kept.
  Future<void> restoreLapses(Map<String, int> counts) async {
    final changed = <String, UserQuestionData>{};
    counts.forEach((id, count) {
      final data = _box.get(id);
      if (data == null) return;
      data.lapses += count;
      changed[id] = data;
    });
    if (changed.isEmpty) return;
    await _box.putAll(changed);
    enrollmentRevision.value++;
  }

  // ── Forecast ──────────────────────────────────────────────────────────────

  /// Cards coming due on each of the next [days] calendar days, today first.
  /// Overdue cards count for today. Only enrolled cards in rotation (not
  /// queued, not suspended) whose question still exists are counted.
  List<int> dueForecast(int days, {DateTime? now}) {
    final counts = List<int>.filled(days, 0);
    if (days <= 0) return counts;
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    for (final d in _box.values) {
      if (!d.spacedRepetitionEnabled || d.queued || d.suspended) continue;
      if (_questionService.getQuestion(d.questionId) == null) continue;
      final next = d.nextReview.toLocal();
      final day = DateTime(next.year, next.month, next.day);
      // Calendar days, not 24-hour spans, so DST changes do not shift a day.
      final offset = DateTime.utc(day.year, day.month, day.day)
          .difference(DateTime.utc(today.year, today.month, today.day))
          .inDays;
      if (offset >= days) continue;
      counts[offset < 0 ? 0 : offset]++;
    }
    return counts;
  }

  /// Enrolled questions that still exist, queued and suspended ones included.
  int enrolledCount() => _box.values
      .where((d) =>
          d.spacedRepetitionEnabled &&
          _questionService.getQuestion(d.questionId) != null)
      .length;

  /// Shortest wait after grading an external quiz. Again would otherwise
  /// come back in minutes, which makes no sense for a whole round.
  static const Duration externalMinInterval = Duration(days: 1);

  /// The share of a round that counts as well remembered when grading an
  /// external quiz ([ExternalConfig.gradeFor]): FSRS's desired retention, or
  /// [ExternalConfig.defaultTarget] under SM-2.
  double get externalGradeTarget {
    final settings = SettingsService();
    return switch (settings.srsAlgorithm) {
      SrsAlgorithm.sm2 => ExternalConfig.defaultTarget,
      SrsAlgorithm.fsrs => settings.fsrsSettings.desiredRetention,
    };
  }

  /// Schedules an external quiz after a round scored [correct] out of
  /// [total], and records the score. Deliberately not in the review log: a
  /// whole-quiz score is not one recall, and must not reach the optimizer or
  /// the retention statistics.
  Future<SrsQuality> updateAfterExternalAnswer(
      QuestionData question, int correct, int total) async {
    final quality =
        ExternalConfig.gradeFor(correct, total, externalGradeTarget);
    final userData = getUserData(question);
    applyAnswer(userData, quality);
    final earliest = DateTime.now().add(externalMinInterval);
    if (userData.nextReview.isBefore(earliest)) {
      userData.nextReview = earliest;
    }
    await _box.put(question.id, userData);
    await ExternalScoreService()
        .record(questionId: question.id, correct: correct, total: total);
    return quality;
  }

  /// Return all questions due for review from a given list
  List<QuestionData> getDueQuestions(List<QuestionData> allQuestions) {
    return allQuestions
        .where((question) => getUserData(question).isDue)
        .toList();
  }

  /// The [limit] most-overdue questions from [questions] — soonest [nextReview]
  /// first. Returns a copy of everything when [limit] is <= 0 (unlimited) or
  /// >= the list length.
  ///
  /// Deliberately does not shuffle: [SrsSessionScreen] runs the result through
  /// `scrambleQuestions`, which also keeps chained flashcards apart. Sort here,
  /// slice, and let the session randomise presentation order.
  List<QuestionData> takeMostOverdue(List<QuestionData> questions, int limit) {
    final sorted = [...questions]..sort(
        (a, b) => getUserData(a).nextReview.compareTo(getUserData(b).nextReview));
    if (limit <= 0 || limit >= sorted.length) return sorted;
    return sorted.sublist(0, limit);
  }

  /// Get all questions in a specific quiz
  List<QuestionData> getQuestionsForQuiz({String? quizId, QuizData? quiz}) {
    QuizData? q = quiz ?? (quizId != null ? _questionService.getQuiz(quizId) : null);
    if (q == null) return [];

    return q.questionIds
        .map((id) => _questionService.getQuestion(id))
        .whereType<QuestionData>()
        .toList();
  }

  /// Return all UserQuestionData
  List<UserQuestionData> getAllUserData() {
    return _box.values.toList();
  }

  /// All UserQuestionData except external quizzes, whose schedule follows a
  /// whole round's score rather than a single recall. For memory statistics.
  List<UserQuestionData> getRecallUserData() =>
      _box.values.where((d) => !_isExternal(d.questionId)).toList();

  /// Remove SRS data for a deleted question.
  Future<void> deleteUserData(String questionId) async {
    await _box.delete(questionId);
  }

  /// Reset all user SRS data
  Future<void> resetAll() async {
    await _box.clear();
  }

  /// Upsert SRS data from sync, merging it against any local entry.
  ///
  /// Resolves the two orthogonal concerns separately:
  ///  - **Review progress** (streak / ease / interval / schedule / FSRS
  ///    state): an entry that has actually been reviewed always wins over a
  ///    never-reviewed one; if both
  ///    (or neither) carry progress, the more recently reviewed wins. This stops a
  ///    freshly-enrolled placeholder (lastReviewed = enrollment time, streak 0,
  ///    interval 0) from clobbering a peer's real review history just because its
  ///    enrollment timestamp happens to be newer.
  ///  - **Enrollment** (spacedRepetitionEnabled): plain last-write-wins by
  ///    lastReviewed, preserving the previous enable/disable sync behaviour.
  /// Returns true when the stored entry was created or actually changed, false
  /// when the incoming entry brought nothing new (used by sync to report only
  /// real changes).
  Future<bool> upsertUserData(UserQuestionData incoming) async {
    final existing = _box.get(incoming.questionId);
    if (existing == null) {
      await _box.put(incoming.questionId, incoming);
      return true;
    }
    final merged = _mergeSrs(existing, incoming);
    if (!identical(merged, existing)) {
      await _box.put(incoming.questionId, merged);
      return true;
    }
    return false;
  }

  /// Returns the merged entry, or [existing] unchanged when [incoming] adds
  /// nothing. See [upsertUserData] for the resolution rules.
  UserQuestionData _mergeSrs(
      UserQuestionData existing, UserQuestionData incoming) {
    bool hasProgress(UserQuestionData d) => d.hasProgress;
    final incomingNewer = incoming.lastReviewed.isAfter(existing.lastReviewed);

    final bool scheduleFromIncoming;
    if (hasProgress(incoming) != hasProgress(existing)) {
      scheduleFromIncoming = hasProgress(incoming); // the reviewed entry wins
    } else {
      scheduleFromIncoming = incomingNewer; // tie/both → last-write-wins
    }

    // Enrollment is resolved by its own timestamp so a disable (which never
    // advances lastReviewed) still propagates. When only one side carries the
    // timestamp, that side wins (an explicit toggle beats a legacy write); when
    // neither does, fall back to lastReviewed last-write-wins.
    final DateTime? existingEnroll = existing.enrollmentChangedAt;
    final DateTime? incomingEnroll = incoming.enrollmentChangedAt;
    final bool enrollFromIncoming;
    if (incomingEnroll == null && existingEnroll == null) {
      enrollFromIncoming = incomingNewer;
    } else if (incomingEnroll == null) {
      enrollFromIncoming = false;
    } else if (existingEnroll == null) {
      enrollFromIncoming = true;
    } else {
      enrollFromIncoming = incomingEnroll.isAfter(existingEnroll);
    }
    final bool enabled = enrollFromIncoming
        ? incoming.spacedRepetitionEnabled
        : existing.spacedRepetitionEnabled;
    final DateTime? enrollmentChangedAt =
        enrollFromIncoming ? incomingEnroll : existingEnroll;

    final schedule = scheduleFromIncoming ? incoming : existing;

    // A release on either device wins, and a studied card is never queued.
    final bool queued =
        existing.queued && incoming.queued && !hasProgress(schedule);

    // Suspension: last-write-wins by its own timestamp, with the same rules
    // as enrollment above.
    final DateTime? existingSusp = existing.suspendedChangedAt;
    final DateTime? incomingSusp = incoming.suspendedChangedAt;
    final bool suspFromIncoming;
    if (incomingSusp == null && existingSusp == null) {
      suspFromIncoming = incomingNewer;
    } else if (incomingSusp == null) {
      suspFromIncoming = false;
    } else if (existingSusp == null) {
      suspFromIncoming = true;
    } else {
      suspFromIncoming = incomingSusp.isAfter(existingSusp);
    }
    final bool suspended =
        suspFromIncoming ? incoming.suspended : existing.suspended;
    final DateTime? suspendedChangedAt =
        suspFromIncoming ? incomingSusp : existingSusp;

    if (!scheduleFromIncoming &&
        enabled == existing.spacedRepetitionEnabled &&
        queued == existing.queued &&
        suspended == existing.suspended &&
        suspendedChangedAt == existingSusp) {
      return existing; // nothing the incoming entry brings changes our copy
    }

    return UserQuestionData(
      questionId: existing.questionId,
      streak: schedule.streak,
      easeFactor: schedule.easeFactor,
      intervalSeconds: schedule.intervalSeconds,
      lastReviewed: schedule.lastReviewed,
      nextReview: schedule.nextReview,
      // The FSRS state belongs to the schedule it was computed with. An entry
      // from an older build carries none, which converts again from its SM-2
      // fields on the next FSRS review.
      stability: schedule.stability,
      difficulty: schedule.difficulty,
      fsrsState: schedule.fsrsState,
      fsrsStep: schedule.fsrsStep,
      // The border stage of a map card belongs to its schedule too.
      mapStage: schedule.mapStage,
      mapStageMisses: schedule.mapStageMisses,
      // Lapses are counted by the answers that built this schedule.
      lapses: schedule.lapses,
      suspended: suspended,
      suspendedChangedAt: suspendedChangedAt,
      spacedRepetitionEnabled: enabled,
      enrollmentChangedAt: enrollmentChangedAt,
      queued: queued,
    );
  }

  /// Replaces all SRS data with [entries] exactly (hard sync overwrite).
  /// Unlike [upsertUserData] this drops any local entries not present in
  /// [entries], so this device mirrors the initiator.
  /// Writes the new entries before removing the old ones, so an interruption
  /// can never leave the box empty.
  Future<void> replaceAllFromSync(Iterable<UserQuestionData> entries) async {
    final next = {for (final e in entries) e.questionId: e};
    await _box.putAll(next);
    await _box.deleteAll(
        _box.keys.where((k) => !next.containsKey(k)).toList());
  }
}
