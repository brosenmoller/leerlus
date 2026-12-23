import 'package:flutter/material.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/quiz_data.dart';
import 'package:leerlus/models/answer_configs.dart' show ExternalConfig;
import 'package:leerlus/services/external_score_service.dart';
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/services/statistics_service.dart';
import 'package:leerlus/services/streak_service.dart';
import 'package:leerlus/screens/question_display/question_display_screen.dart';
import 'package:leerlus/services/map_cache.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/models/session_tracker.dart';
import 'package:leerlus/screens/quiz_completion_screen.dart';
import 'package:leerlus/utils/edit_question_from_session.dart';
import 'package:leerlus/widgets/effects/session_effects_layer.dart';
import 'package:leerlus/widgets/session_highlights_card.dart';

class QuizSessionScreen extends StatefulWidget {
  final QuizData? quizData;
  final List<QuestionData>? overrideQuestions;
  final String? sessionTitle;
  final bool shuffle;

  const QuizSessionScreen({
    super.key,
    this.quizData,
    this.overrideQuestions,
    this.sessionTitle,
    this.shuffle = true,
  }) : assert(quizData != null || overrideQuestions != null,
            'Provide either quizData or overrideQuestions');

  @override
  State<QuizSessionScreen> createState() =>
      _QuizSessionScreenState();
}

class _QuizSessionScreenState extends State<QuizSessionScreen> {
  final QuestionService service = QuestionService();

  late List<QuestionData> questions = [];
  int currentIndex = 0;
  int correctAnswers = 0;
  int totalQuestions = 0;
  int skipped = 0;

  /// Combo and answer times, for the effects and the end screen's highlights.
  late SessionTracker _tracker;
  final _effectsKey = GlobalKey<SessionEffectsLayerState>();

  /// How long the current question took, from its reveal.
  Duration? _answerTime;

  /// Bumped when the current question is edited, so its display screen is
  /// rebuilt fresh (unanswered) with the saved version.
  int _editRevision = 0;

  /// Opens the current question in the editor. After a save it is shown
  /// again, updated and unanswered; closing the editor changes nothing. An
  /// answer given before the edit has already counted in the daily
  /// statistics, so answering again counts it twice.
  Future<void> _editCurrent() async {
    final index = currentIndex;
    final updated = await editQuestionFromSession(
        context, questions[index].id,
        quizId: widget.quizData?.id);
    if (updated == null || !mounted || currentIndex != index) return;
    setState(() {
      questions[index] = updated;
      _editRevision++;
    });
  }

  @override
  void initState() {
    super.initState();
    // A map's zoom carries over within this session only.
    MapCache().forgetView();

    questions = widget.overrideQuestions != null
        ? List.of(widget.overrideQuestions!)
        : service.getQuestionsForQuiz(widget.quizData!.id);
    totalQuestions = questions.length;

    if (widget.shuffle) {
      questions.shuffle();
    }
    _tracker = SessionTracker(total: totalQuestions);
  }

  void _nextQuestion(bool wasCorrect, {bool wasSkipped = false}) async {
    if (wasSkipped) {
      skipped++;
    } else {
      _tracker.record(wasCorrect, time: _answerTime);
      if (wasCorrect) correctAnswers++;
    }

    if (currentIndex < questions.length - 1) {
      setState(() {
        currentIndex++;
      });
    } else {
      final streakEvent = await StreakService().recordActivity();
      await StatisticsService().recordSessionComplete(false);
      final answered = totalQuestions - skipped;
      if (answered > 0 && correctAnswers == answered) {
        await StatisticsService().recordPerfectSession();
      }
      final summary = await finishSessionSummary(_tracker);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => QuizCompletionScreen(
            quizName: widget.quizData?.title ?? widget.sessionTitle ?? '',
            correctAnswers: correctAnswers,
            totalQuestions: answered,
            quizData: widget.quizData,
            streakEvent: streakEvent,
            summary: summary,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (questions.isEmpty) {
      final l10n = AppLocalizations.of(context);
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(l10n.noQuestions)),
      );
    }

    final display = QuestionDisplayScreen(
      key: ValueKey((currentIndex, _editRevision)),
      question: questions[currentIndex],
      spacedRepetitionMode: false,
      questionNumber: currentIndex + 1,
      totalQuestions: totalQuestions,
      onEdit: _editCurrent,
      combo: _tracker.combo,
      onRevealed: (correct, elapsed) {
        _answerTime = elapsed;
        final feedback = _tracker.preview(correct);
        _effectsKey.currentState?.celebrate(feedback);
        return feedback;
      },
      onContinue: (wasCorrect, _) {
        _nextQuestion(wasCorrect);
      },
      onExternalScored: (correct, total) async {
        await ExternalScoreService().record(
            questionId: questions[currentIndex].id,
            correct: correct,
            total: total);
        _nextQuestion(ExternalConfig.passed(correct, total));
      },
      onSkip: () => _nextQuestion(false, wasSkipped: true),
    );
    return SessionEffectsLayer(key: _effectsKey, child: display);
  }
}
