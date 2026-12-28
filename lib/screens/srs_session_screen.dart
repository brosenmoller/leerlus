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

/// An answer ([answer] set) or a suspend.
class _UndoStep {
  /// Position in the session to return to.
  final int index;
  final String questionId;
  final SrsUndo? answer;

  /// Whether the answer raised the correct count.
  final bool countedCorrect;

  /// Whether the answer added the card to [_SrsSessionScreenState._againIds].
  final bool addedAgain;

  /// A copy from before this step.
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

  /// The due set [questions] was drawn from, used to offer another batch. Null
  /// means [questions] is the whole scope.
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

  late final SessionTracker _tracker;
  final _effectsKey = GlobalKey<SessionEffectsLayerState>();

  /// From showing the question to its answer.
  Duration? _answerTime;

  /// Answered Again this session. Carried into the continue pool, since a
  /// lapsed card is not due again for some minutes. SM-2 only: under FSRS a
  /// lapse comes back when its relearning step is due.
  final Set<String> _againIds = {};

  /// Skipped this session: still due, but not offered again right away.
  final Set<String> _skippedIds = {};

  /// Index of the question being handled. Grading awaits Hive writes before
  /// advancing, so a double tap would otherwise grade the question twice.
  int _handledIndex = -1;

  /// False when the question is already handled or an undo is running.
  bool _claimAnswer() {
    if (_busy || _handledIndex == currentIndex) return false;
    _handledIndex = currentIndex;
    return true;
  }

  /// Newest last. Skips are not steps, and an external score clears the stack.
  final List<_UndoStep> _undoStack = [];

  /// Keeps an answer, suspend and undo from interleaving their Hive writes.
  bool _busy = false;

  /// Wrapping up can take seconds (Android reschedules the reminders one by
  /// one), during which the finished card must not look answerable.
  bool _finishing = false;

  /// Restores the newest step's card and shows it again, unanswered.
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
      // Cards skipped after this one come round again.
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

  /// Part of the display's key, so an edited question is shown again fresh.
  int _editRevision = 0;

  /// After a save the question is shown again, unanswered. An answer given
  /// before the edit stays in the statistics, but only one grade is applied.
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
    // Advances first, so a failing snackbar cannot leave the session stuck.
    _nextQuestion(false, skipped: true);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      // A snackbar with an action persists by default.
      persist: false,
      content: Text(l10n.srsCardSuspended),
      action: SnackBarAction(
        label: l10n.undo,
        onPressed: () {
          // A full undo while the suspend is the newest step of a running
          // session, otherwise just an unsuspend.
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
    // A map's zoom carries over within one session only.
    MapCache().forgetView();
    // Random order that keeps chained flashcards apart.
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

      // Lapses first, then whatever is still due. Read back through the cache,
      // so edited cards continue in their saved form.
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
        // The snackbar would cover the continue button.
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
            // Nothing was scheduled, and going back past this answer would
            // count it twice.
            _undoStack.clear();
          }
        } finally {
          _busy = false;
        }
        // A newer answer replaces the suspend this snackbar would undo.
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
          // A score cannot be undone, and going back past it would record it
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
