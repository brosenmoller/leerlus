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

class SrsUndo {
  final String questionId;

  /// The stored entry before the answer; null if there was none.
  final UserQuestionData? before;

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

  /// Bumped when any question's enrollment changes.
  final ValueNotifier<int> enrollmentRevision = ValueNotifier<int>(0);

  Future<void> init() async {
    if (_initialized) { return; }
    _userQuestionBox = await openBoxSafely<UserQuestionData>(boxName);
    await ReviewLogService().init();
    await ExternalScoreService().init();
    _initialized = true;
  }

  Box<UserQuestionData> get _box {
    if (!_initialized) throw Exception('SRSService not initialized');
    return _userQuestionBox;
  }

  UserQuestionData getUserData(QuestionData question) {
    UserQuestionData? userData = _box.get(question.id);
    if (userData == null) {
      final settings = SettingsService().srsSettings;
      userData = UserQuestionData(
        questionId: question.id,
        easeFactor: settings.initialEase,
      );
      // Not persisted: a placeholder with a fresh timestamp could win a sync
      // merge and disable a card enrolled on another device.
    }
    return userData;
  }

  /// Null when the question has no SRS data yet.
  UserQuestionData? getStoredUserData(String questionId) => _box.get(questionId);

  Future<void> setQuestionSrs(QuestionData question, bool enabled) async {
    final userData = getUserData(question);
    userData.spacedRepetitionEnabled = enabled;
    userData.enrollmentChangedAt = DateTime.now();
    userData.queued = enabled && _shouldQueue(userData);
    await _box.put(question.id, userData);
    enrollmentRevision.value++;
  }

  /// External quizzes and already studied cards never wait in the queue.
  bool _shouldQueue(UserQuestionData data) =>
      SettingsService().newCardLimitEnabled &&
      !data.hasProgress &&
      !_isExternal(data.questionId);

  bool _isExternal(String questionId) =>
      _questionService.getQuestion(questionId)?.answerType ==
      AnswerType.external;

  /// Enrolls a new question when its quiz has any enrolled question.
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

  /// Enrolls every question of a quiz that has any enrolled question.
  /// Idempotent. Returns the number newly enrolled.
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
  int get queuedCount => _box.values.where(_isWaiting).length;

  bool _isWaiting(UserQuestionData d) =>
      d.spacedRepetitionEnabled &&
      d.queued &&
      !d.suspended &&
      _questionExists(d);

  /// A sync can bring back the entry of a deleted question.
  bool _questionExists(UserQuestionData d) =>
      _questionService.getQuestion(d.questionId) != null;

  /// Moves queued never-studied cards into rotation and returns how many.
  ///
  /// - Limit off: releases the whole queue.
  /// - [manual]: releases `limit` cards, leaving the daily budget untouched.
  /// - Otherwise: at most `limit` per day, and never more than `limit` active
  /// never-studied cards.
  ///
  /// Idempotent within a day.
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
                _questionExists(d) &&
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

  /// Oldest enrollment first; ties keep the quiz's question order.
  List<UserQuestionData> _queueInOrder() {
    final queue = _box.values.where(_isWaiting).toList();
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

  Future<void> updateUserData(UserQuestionData userData) async {
    await _box.put(userData.questionId, userData);
    enrollmentRevision.value++;
  }

  FsrsScheduler get fsrsScheduler =>
      FsrsScheduler(SettingsService().fsrsSettings);

  /// Schedules [data] in place with the selected algorithm. Has no other side
  /// effects, so the SRS buttons run it on a copy as a preview.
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

  static bool showsMapBorders(UserQuestionData? data, MapBorderMode mode) =>
      switch (mode) {
        MapBorderMode.always => true,
        MapBorderMode.never => false,
        MapBorderMode.mixed => (data?.mapStage ?? 0) == 0,
      };

  /// Updates a map card's border stage, after scheduling [quality].
  ///
  /// Mixed: a card in review moves from stage 0 (borders) to 1 (none) and
  /// restarts its schedule; [maxMisses] Again answers in a row move it back.
  /// Always: the stage is left alone.
  /// Never: moves to stage 1 without a restart.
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

  /// Schedules and logs an answer.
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

  /// Restores the card and removes the review log entry. Statistics counters
  /// stay: they only grow, and sync merges them by maximum.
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

  /// A suspended card is never due and keeps its schedule.
  Future<void> setSuspended(String questionId, bool value) =>
      setSuspendedAll([questionId], value);

  /// Batch version of [setSuspended], with a single write and notification.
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

  /// Most recently suspended first.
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

  /// Most lapses first. Empty when leech detection is off.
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

  static bool isLeech(UserQuestionData data) {
    final threshold = SettingsService().leechThreshold;
    return threshold > 0 && data.lapses >= threshold;
  }

  /// Leaves the schedule alone, so a sync merge can bring the count back from a
  /// peer whose schedule wins.
  Future<void> resetLapses(String questionId) => resetLapsesAll([questionId]);

  /// Batch version of [resetLapses]. Returns the counts it cleared.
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

  /// Adds to the current counts, keeping lapses made since the reset.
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

  /// Cards due on each of the next [days] calendar days, today first. Overdue
  /// cards count as today; queued and suspended cards are left out, external
  /// quizzes are included.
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

  /// Includes queued and suspended cards.
  int enrolledCount() => _box.values
      .where((d) =>
          d.spacedRepetitionEnabled &&
          _questionService.getQuestion(d.questionId) != null)
      .length;

  /// Again would otherwise bring a whole round back within minutes.
  static const Duration externalMinInterval = Duration(days: 1);

  /// Target passed to [ExternalConfig.gradeFor].
  double get externalGradeTarget {
    final settings = SettingsService();
    return switch (settings.srsAlgorithm) {
      SrsAlgorithm.sm2 => ExternalConfig.defaultTarget,
      SrsAlgorithm.fsrs => settings.fsrsSettings.desiredRetention,
    };
  }

  /// Schedules an external quiz and records its score. Not in the review log: a
  /// round score is not one recall, and would distort the optimizer and
  /// retention.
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

  List<QuestionData> getDueQuestions(List<QuestionData> allQuestions) {
    return allQuestions
        .where((question) => getUserData(question).isDue)
        .toList();
  }

  /// The [limit] questions with the earliest [nextReview], or all of them when
  /// [limit] <= 0. The session shuffles the presentation order.
  List<QuestionData> takeMostOverdue(List<QuestionData> questions, int limit) {
    final sorted = [...questions]..sort(
        (a, b) => getUserData(a).nextReview.compareTo(getUserData(b).nextReview));
    if (limit <= 0 || limit >= sorted.length) return sorted;
    return sorted.sublist(0, limit);
  }

  List<QuestionData> getQuestionsForQuiz({String? quizId, QuizData? quiz}) {
    QuizData? q = quiz ?? (quizId != null ? _questionService.getQuiz(quizId) : null);
    if (q == null) return [];

    return q.questionIds
        .map((id) => _questionService.getQuestion(id))
        .whereType<QuestionData>()
        .toList();
  }

  List<UserQuestionData> getAllUserData() {
    return _box.values.toList();
  }

  /// Leaves out external quizzes, whose schedule does not follow single
  /// recalls, and entries whose question no longer exists.
  List<UserQuestionData> getRecallUserData() =>
      _box.values.where((d) {
        final question = _questionService.getQuestion(d.questionId);
        return question != null && question.answerType != AnswerType.external;
      }).toList();

  Future<void> deleteUserData(String questionId) async {
    await _box.delete(questionId);
  }

  Future<void> resetAll() async {
    await _box.clear();
  }

  /// Merges an entry from sync. Returns whether the stored entry changed.
  ///
  /// The schedule comes from the reviewed side over a never-reviewed one, else
  /// from the most recent review. Enrollment and suspension are last-write-wins
  /// by their own timestamps.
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

  /// Returns [existing] itself when [incoming] adds nothing.
  UserQuestionData _mergeSrs(
      UserQuestionData existing, UserQuestionData incoming) {
    bool hasProgress(UserQuestionData d) => d.hasProgress;
    final incomingNewer = incoming.lastReviewed.isAfter(existing.lastReviewed);

    final bool scheduleFromIncoming;
    if (hasProgress(incoming) != hasProgress(existing)) {
      scheduleFromIncoming = hasProgress(incoming);
    } else {
      scheduleFromIncoming = incomingNewer;
    }

    // Disabling does not advance lastReviewed, so enrollment has its own
    // timestamp. A side with one beats a side without; with neither,
    // lastReviewed decides.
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

    // Same rules as enrollment.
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
      return existing;
    }

    return UserQuestionData(
      questionId: existing.questionId,
      streak: schedule.streak,
      easeFactor: schedule.easeFactor,
      intervalSeconds: schedule.intervalSeconds,
      lastReviewed: schedule.lastReviewed,
      nextReview: schedule.nextReview,
      // These fields belong to the winning schedule. An older build sends no
      // FSRS state; it is then converted from the SM-2 fields at the next
      // review.
      stability: schedule.stability,
      difficulty: schedule.difficulty,
      fsrsState: schedule.fsrsState,
      fsrsStep: schedule.fsrsStep,
      mapStage: schedule.mapStage,
      mapStageMisses: schedule.mapStageMisses,
      lapses: schedule.lapses,
      suspended: suspended,
      suspendedChangedAt: suspendedChangedAt,
      spacedRepetitionEnabled: enabled,
      enrollmentChangedAt: enrollmentChangedAt,
      queued: queued,
    );
  }

  /// Mirrors [entries] exactly (hard sync). Writes before deleting, so an
  /// interruption never leaves the box empty.
  Future<void> replaceAllFromSync(Iterable<UserQuestionData> entries) async {
    final next = {for (final e in entries) e.questionId: e};
    await _box.putAll(next);
    await _box.deleteAll(
        _box.keys.where((k) => !next.containsKey(k)).toList());
  }
}
