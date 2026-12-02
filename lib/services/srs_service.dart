import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:leerlus/models/fsrs_settings.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/models/quiz_data.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/services/fsrs_scheduler.dart';
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/services/review_log_service.dart';
import 'package:leerlus/services/settings_service.dart';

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
    try {
      _userQuestionBox = await Hive.openBox<UserQuestionData>(boxName);
    } catch (_) {
      await Hive.deleteBoxFromDisk(boxName);
      _userQuestionBox = await Hive.openBox<UserQuestionData>(boxName);
    }
    // Every answer is logged, so the log opens with the SRS data.
    await ReviewLogService().init();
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
  /// rotation.
  bool _shouldQueue(UserQuestionData data) =>
      SettingsService().newCardLimitEnabled && !data.hasProgress;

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
      .where((d) => d.spacedRepetitionEnabled && d.queued)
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
                d.spacedRepetitionEnabled && !d.queued && !d.hasProgress)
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
        .where((d) => d.spacedRepetitionEnabled && d.queued)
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
  FsrsScheduler get fsrsScheduler {
    final settings = SettingsService();
    return FsrsScheduler(settings.fsrsSettings,
        maxIntervalDays: settings.srsSettings.maxIntervalDays);
  }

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
  }

  /// Update user data after answering a question, and log the answer.
  Future<void> updateAfterAnswer(QuestionData question, SrsQuality quality) async {
    final userData = getUserData(question);
    final priorState = ReviewLogEntry.priorStateOf(userData);
    applyAnswer(userData, quality);
    await _box.put(question.id, userData);
    await ReviewLogService().record(
      questionId: question.id,
      quality: quality,
      priorState: priorState,
      algorithm: SettingsService().srsAlgorithm.name,
    );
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

  /// Return all due questions across all categories/quizzes
  List<QuestionData> getAllDueQuestions() {
    final allQuestions = _questionService.getAllQuestions();
    return getDueQuestions(allQuestions);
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

  /// Remove SRS data for a deleted question.
  Future<void> deleteUserData(String questionId) async {
    await _box.delete(questionId);
  }

  /// Reset all user SRS data
  Future<void> resetAll() async {
    await _box.clear();
  }

  /// The box file on disk, for [SrsBackup].
  String get boxPath => _box.path!;

  /// Writes pending changes to disk, so a copy of [boxPath] is complete.
  Future<void> flush() => _box.flush();

  /// Replaces the whole box with the Hive file at [sourcePath] (a backup made
  /// from [boxPath]) and reopens it.
  Future<void> restoreBoxFile(String sourcePath) async {
    final path = boxPath;
    await _userQuestionBox.close();
    _initialized = false;
    await File(sourcePath).copy(path);
    await init();
    enrollmentRevision.value++;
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

    if (!scheduleFromIncoming &&
        enabled == existing.spacedRepetitionEnabled &&
        queued == existing.queued) {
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
      spacedRepetitionEnabled: enabled,
      enrollmentChangedAt: enrollmentChangedAt,
      queued: queued,
    );
  }

  /// Replaces all SRS data with [entries] exactly (hard sync overwrite).
  /// Unlike [upsertUserData] this drops any local entries not present in
  /// [entries], so this device mirrors the initiator.
  Future<void> replaceAllFromSync(Iterable<UserQuestionData> entries) async {
    await _box.clear();
    for (final e in entries) {
      await _box.put(e.questionId, e);
    }
  }

  /// Get next due question in a quiz
  QuestionData? getNextDueQuestionInQuiz(String quizId) {
    final quiz = _questionService.getQuiz(quizId);
    if (quiz == null) return null;

    // Get all questions in this quiz
    final quizQuestions = quiz.questionIds
        .map((id) => _questionService.getQuestion(id))
        .whereType<QuestionData>()
        .toList();

    // Filter due questions
    final dueQuestions = getDueQuestions(quizQuestions);

    if (dueQuestions.isEmpty) return null;

    dueQuestions.shuffle();
    return dueQuestions.first;
  }
}
