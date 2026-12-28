import 'package:flutter/material.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/fsrs_settings.dart' show SrsAlgorithm;
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/models/session_tracker.dart';
import 'package:leerlus/models/user_question_data.dart' show SrsQuality;
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/services/srs_service.dart';
import 'package:leerlus/services/statistics_service.dart';
import 'package:leerlus/services/streak_service.dart';
import 'package:leerlus/screens/question_display/question_display_screen.dart';
import 'package:leerlus/services/map_cache.dart';
import 'package:leerlus/screens/srs_completion_screen.dart';
import 'package:leerlus/utils/edit_question_from_session.dart';
import 'package:leerlus/utils/question_scramble.dart';
import 'package:leerlus/widgets/effects/session_effects_layer.dart';
import 'package:leerlus/widgets/session_highlights_card.dart';

/// One undoable step of a session: an answer ([answer] set) or a suspend.
class _UndoStep {
  /// The card's position in the session, where undo goes back to.
  final int index;
  final String questionId;
  final SrsUndo? answer;

  /// Whether the answer raised the session's correct count.
  final bool countedCorrect;

  /// Whether the answer put the card in the lapse carry-over set.
  final bool addedAgain;

  /// The session's combo and counts before this step.
  final SessionTracker tracker;

  const _UndoStep({
    required this.index,
    required this.questionId,
    required this.tracker,
    this.answer,
    this.countedCorrect = false,
    this.addedAgain = false,
  });
}

class SrsSessionScreen extends StatefulWidget {
  final List<QuestionData> questions;
  final String sessionTitle;

  /// The full due set [questions] was drawn from, so the completion screen can
  /// offer another batch from the same scope after a capped quick session.
  /// Null means [questions] was already the whole scope.
  final List<QuestionData>? scopePool;

  const SrsSessionScreen({
    super.key,
    required this.questions,
    required this.sessionTitle,
    this.scopePool,
  });

  @override
  State<SrsSessionScreen> createState() => _SrsSessionScreenState();
}

class _SrsSessionScreenState extends State<SrsSessionScreen> {
  final SrsService _srsService = SrsService();

  late final List<QuestionData> _questions;
  int currentIndex = 0;
  int correctAnswers = 0;

  /// Combo, answer times and card transitions, for the effects and the end
  /// screen's highlights.
  late final SessionTracker _tracker;
  final _effectsKey = GlobalKey<SessionEffectsLayerState>();

  /// How long the current question took, from its reveal.
  Duration? _answerTime;

  /// Questions answered "Again" this session. They are force-carried into the
  /// continue pool: a lapsed card is only due again after a short relearn step
  /// (1 to 10 minutes), so when the session ends quickly `getDueQuestions`
  /// would otherwise leave it out. SM-2 only: FSRS's relearning steps are part
  /// of its model, so under FSRS a lapse comes back when its step is due.
  final Set<String> _againIds = {};

  /// Questions skipped this session (an external quiz this platform cannot
  /// open). Left ungraded and still due, but not offered again right away.
  final Set<String> _skippedIds = {};

  /// The index of the question whose answer is being handled. Grading awaits
  /// Hive writes before advancing, so a quick double tap (or a second key
  /// press) on a grade or continue button would otherwise grade the same
  /// question twice: two quality counts, two review log entries and a
  /// schedule computed from an already updated card.
  int _handledIndex = -1;

  /// Claims the current question for one answer. False if it already has one,
  /// or while an undo is running.
  bool _claimAnswer() {
    if (_busy || _handledIndex == currentIndex) return false;
    _handledIndex = currentIndex;
    return true;
  }

  /// Answers and suspends of this session, newest last, for undo. Skips are
  /// not steps: undo passes over them and they are offered again. An external
  /// quiz score cannot be undone, so it clears the stack.
  final List<_UndoStep> _undoStack = [];

  /// True while an answer, a suspend or an undo writes to Hive, so the two
  /// can never interleave.
  bool _busy = false;

  /// True once the last card is done. Wrapping up can take seconds (Android
  /// reschedules the daily reminders one by one), and until the end screen
  /// opens the finished card must not stay up looking answerable.
  bool _finishing = false;

  /// Takes back the newest step: the card returns to its earlier state and is
  /// shown again, unanswered.
  Future<void> _undo() async {
    if (_busy || _finishing || _undoStack.isEmpty) return;
    _busy = true;
    try {
      final step = _undoStack.removeLast();
      final answer = step.answer;
      if (answer != null) {
        await _srsService.undo(answer);
      } else {
        await _srsService.setSuspended(step.questionId, false);
      }
      if (step.countedCorrect) correctAnswers--;
      _tracker.restore(step.tracker);
      if (step.addedAgain) _againIds.remove(step.questionId);
      // Cards skipped after this one come round again, so they are no longer
      // skipped.
      for (var i = step.index; i < _questions.length; i++) {
        _skippedIds.remove(_questions[i].id);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      setState(() {
        currentIndex = step.index;
        _handledIndex = -1;
      });
    } finally {
      _busy = false;
    }
  }

  void _hideSnackBar() {
    if (mounted) ScaffoldMessenger.of(context).hideCurrentSnackBar();
  }

  /// Bumped when the current question is edited, so its display screen is
  /// rebuilt fresh (unanswered) with the saved version.
  int _editRevision = 0;

  /// Opens the current question in the editor. After a save it is shown
  /// again, updated and unanswered; closing the editor changes nothing. Any
  /// grade is still applied once, but an answer given before the edit has
  /// already counted in the daily statistics, so answering again counts twice.
  Future<void> _editCurrent() async {
    final index = currentIndex;
    final updated =
        await editQuestionFromSession(context, _questions[index].id);
    if (updated == null || !mounted || currentIndex != index) return;
    setState(() {
      _questions[index] = updated;
      _editRevision++;
    });
  }

  Future<void> _suspendCurrent() async {
    if (!_claimAnswer()) return;
    final question = _questions[currentIndex];
    _busy = true;
    final _UndoStep step;
    try {
      await _srsService.setSuspended(question.id, true);
      step = _UndoStep(
          index: currentIndex,
          questionId: question.id,
          tracker: _tracker.copy());
      _undoStack.add(step);
      _skippedIds.add(question.id);
    } finally {
      _busy = false;
    }
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Move on before showing the message, so a problem there can never leave
    // the session stuck on a card that is already handled.
    _nextQuestion(false, skipped: true);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      // A snackbar with an action persists by default; the app-bar undo
      // covers the suspend after it times out.
      persist: false,
      content: Text(l10n.srsCardSuspended),
      action: SnackBarAction(
        label: l10n.undo,
        onPressed: () {
          // Still in the session with this suspend the newest step: a full
          // undo, which also brings the card back. Otherwise (the session
          // ended) just unsuspend it.
          if (mounted &&
              !_finishing &&
              _undoStack.isNotEmpty &&
              _undoStack.last == step) {
            _undo();
          } else {
            _srsService.setSuspended(question.id, false);
          }
        },
      ),
    ));
  }

  @override
  void initState() {
    super.initState();
    // A map's zoom carries over within this session only.
    MapCache().forgetView();
    // Present the questions in a random order each session, while keeping
    // chained flashcards (one card's answer being the next card's prompt)
    // from landing back-to-back.
    _questions = scrambleQuestions(widget.questions);
    _tracker = SessionTracker(total: _questions.length);
  }

  void _nextQuestion(bool wasCorrect, {bool skipped = false}) async {
    if (wasCorrect && !skipped) correctAnswers++;

    if (currentIndex < _questions.length - 1) {
      if (mounted) setState(() => currentIndex++);
    } else {
      if (mounted) setState(() => _finishing = true);
      final streakEvent = await StreakService().recordActivity();
      await StatisticsService().recordSessionComplete(true);
      final answered = _questions.length - _skippedIds.length;
      if (answered > 0 && correctAnswers == answered) {
        await StatisticsService().recordPerfectSession();
      }
      final summary = await finishSessionSummary(_tracker);
      if (!mounted) return;

      // Lapses first, then whatever else in this scope is still due. Ordering
      // here is only for the pool — takeMostOverdue re-sorts by nextReview.
      // Read back through the cache so a card edited this session continues
      // in its saved form, not the copy this session was started with.
      final pool = [
        for (final q in widget.scopePool ?? widget.questions)
          QuestionService().getQuestion(q.id) ?? q,
      ];
      final lapsed =
          _questions.where((q) => _againIds.contains(q.id)).toList();
      final stillDue = _srsService
          .getDueQuestions(pool)
          .where((q) => !_againIds.contains(q.id) && !_skippedIds.contains(q.id));

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => SrsCompletionScreen(
            completedQuizTitle: widget.sessionTitle,
            reviewedCount: answered,
            streakEvent: streakEvent,
            continuePool: [...lapsed, ...stillDue],
            continueScope: pool,
            summary: summary,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_questions.isEmpty) {
      final l10n = AppLocalizations.of(context);
      return Scaffold(
        appBar: AppBar(title: Text(widget.sessionTitle)),
        body: Center(child: Text(l10n.srsNoQuestionsDue)),
      );
    }

    if (_finishing) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final question = _questions[currentIndex];

    final display = QuestionDisplayScreen(
      key: ValueKey((currentIndex, _editRevision)),
      question: question,
      spacedRepetitionMode: true,
      questionNumber: currentIndex + 1,
      totalQuestions: _questions.length,
      onUndo: _undoStack.isEmpty ? null : _undo,
      onSuspend: _suspendCurrent,
      onEdit: _editCurrent,
      combo: _tracker.combo,
      onRevealed: (correct, elapsed) {
        _answerTime = elapsed;
        // The suspend snackbar would cover the continue button.
        _hideSnackBar();
        final feedback = _tracker.preview(correct);
        _effectsKey.currentState?.celebrate(feedback);
        return feedback;
      },
      onContinue: (wasCorrect, quality) async {
        if (!_claimAnswer()) return;
        final effective =
            quality ?? (wasCorrect ? null : SrsQuality.again);
        _busy = true;
        try {
          final before = _tracker.copy();
          if (effective != null) {
            final addedAgain = effective == SrsQuality.again &&
                SettingsService().srsAlgorithm == SrsAlgorithm.sm2 &&
                _againIds.add(question.id);
            await StatisticsService().recordSrsQuality(effective);
            final answer =
                await _srsService.updateAfterAnswer(question, effective);
            final after = _srsService.getStoredUserData(question.id);
            _tracker.record(wasCorrect,
                time: _answerTime,
                transition: after == null
                    ? CardTransition.none
                    : CardTransition.of(
                        answer.before, after, effective, DateTime.now()));
            _undoStack.add(_UndoStep(
              index: currentIndex,
              questionId: question.id,
              tracker: before,
              answer: answer,
              countedCorrect: wasCorrect,
              addedAgain: addedAgain,
            ));
          } else {
            _tracker.record(wasCorrect, time: _answerTime);
            // Nothing was scheduled, so there is nothing to take back, and
            // jumping back past it would count it twice.
            _undoStack.clear();
          }
        } finally {
          _busy = false;
        }
        // A newer answer replaces the suspend its snackbar would undo.
        _hideSnackBar();
        _nextQuestion(wasCorrect);
      },
      onExternalScored: (correct, total) async {
        if (!_claimAnswer()) return;
        _busy = true;
        try {
          final quality = await _srsService.updateAfterExternalAnswer(
              question, correct, total);
          await StatisticsService().recordSrsQuality(quality);
          _tracker.record(quality != SrsQuality.again, time: _answerTime);
          // A round score is not undoable; going back past it would score it
          // twice.
          _undoStack.clear();
          _nextQuestion(quality != SrsQuality.again);
        } finally {
          _busy = false;
        }
      },
      onSkip: () {
        if (!_claimAnswer()) return;
        _skippedIds.add(question.id);
        _nextQuestion(false, skipped: true);
      },
    );
    return SessionEffectsLayer(key: _effectsKey, child: display);
  }
}
