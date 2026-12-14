import 'package:flutter/material.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/fsrs_settings.dart' show SrsAlgorithm;
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/models/user_question_data.dart' show SrsQuality;
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/services/srs_service.dart';
import 'package:leerlus/services/statistics_service.dart';
import 'package:leerlus/services/streak_service.dart';
import 'package:leerlus/screens/question_display/question_display_screen.dart';
import 'package:leerlus/services/map_cache.dart';
import 'package:leerlus/screens/srs_completion_screen.dart';
import 'package:leerlus/utils/question_scramble.dart';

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

  /// Claims the current question for one answer. False if it already has one.
  bool _claimAnswer() {
    if (_handledIndex == currentIndex) return false;
    _handledIndex = currentIndex;
    return true;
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
  }

  void _nextQuestion(bool wasCorrect, {bool skipped = false}) async {
    if (wasCorrect && !skipped) correctAnswers++;

    if (currentIndex < _questions.length - 1) {
      setState(() => currentIndex++);
    } else {
      final streakEvent = await StreakService().recordActivity();
      await StatisticsService().recordSessionComplete(true);
      final answered = _questions.length - _skippedIds.length;
      if (answered > 0 && correctAnswers == answered) {
        await StatisticsService().recordPerfectSession();
      }
      if (!mounted) return;

      // Lapses first, then whatever else in this scope is still due. Ordering
      // here is only for the pool — takeMostOverdue re-sorts by nextReview.
      final pool = widget.scopePool ?? widget.questions;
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

    final question = _questions[currentIndex];

    return QuestionDisplayScreen(
      key: ValueKey(currentIndex),
      question: question,
      spacedRepetitionMode: true,
      questionNumber: currentIndex + 1,
      totalQuestions: _questions.length,
      onContinue: (wasCorrect, quality) async {
        if (!_claimAnswer()) return;
        final effective =
            quality ?? (wasCorrect ? null : SrsQuality.again);
        if (effective != null) {
          if (effective == SrsQuality.again &&
              SettingsService().srsAlgorithm == SrsAlgorithm.sm2) {
            _againIds.add(question.id);
          }
          await StatisticsService().recordSrsQuality(effective);
          await _srsService.updateAfterAnswer(question, effective);
        }
        _nextQuestion(wasCorrect);
      },
      onExternalScored: (correct, total) async {
        if (!_claimAnswer()) return;
        final quality = await _srsService.updateAfterExternalAnswer(
            question, correct, total);
        await StatisticsService().recordSrsQuality(quality);
        _nextQuestion(quality != SrsQuality.again);
      },
      onSkip: () {
        if (!_claimAnswer()) return;
        _skippedIds.add(question.id);
        _nextQuestion(false, skipped: true);
      },
    );
  }
}
