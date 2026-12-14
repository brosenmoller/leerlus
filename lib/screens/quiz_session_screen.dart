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
import 'package:leerlus/screens/quiz_completion_screen.dart';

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
  }

  void _nextQuestion(bool wasCorrect, {bool wasSkipped = false}) async {
    if (wasSkipped) {
      skipped++;
    } else if (wasCorrect) {
      correctAnswers++;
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

    return QuestionDisplayScreen(
      key: ValueKey(currentIndex),
      question: questions[currentIndex],
      spacedRepetitionMode: false,
      questionNumber: currentIndex + 1,
      totalQuestions: totalQuestions,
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
  }
}
