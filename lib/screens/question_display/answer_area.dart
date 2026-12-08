import 'package:flutter/material.dart';
import 'package:leerlus/models/answer_state.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/models/answer_type.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/widgets/multiple_choice_widget.dart';
import 'package:leerlus/widgets/typed_answer_widget.dart';
import 'package:leerlus/widgets/image_click_widget.dart';
import 'package:leerlus/widgets/flashcard_widget.dart';
import 'package:leerlus/widgets/sorting_widget.dart';
import 'package:leerlus/widgets/set_widget.dart';
import 'package:leerlus/widgets/external_quiz_widget.dart';
import 'package:leerlus/widgets/map_region_widget.dart';

class AnswerArea extends StatelessWidget {
  final QuestionData question;
  final bool locked;
  final AnswerState answerState;
  final Function(bool) onAnswered;
  final bool spacedRepetitionMode;
  final Function(SrsQuality)? onFlashcardSrsAnswered;
  final VoidCallback? onFlashcardFlipped;

  /// External quizzes report a score instead of right/wrong.
  final void Function(int correct, int total)? onExternalScored;
  final VoidCallback? onSkip;
  final double? externalGradeTarget;

  /// Map questions: whether region borders show before answering, or null
  /// for the map's own practice toggle.
  final bool? mapShowBorders;

  const AnswerArea({
    super.key,
    required this.question,
    required this.locked,
    required this.answerState,
    required this.onAnswered,
    this.spacedRepetitionMode = false,
    this.onFlashcardSrsAnswered,
    this.onFlashcardFlipped,
    this.onExternalScored,
    this.onSkip,
    this.externalGradeTarget,
    this.mapShowBorders,
  });

  @override
  Widget build(BuildContext context) {
    switch (question.answerType) {
      case AnswerType.multipleChoice:
        return MultipleChoiceWidget(
          question: question,
          locked: locked,
          answerState: answerState,
          onAnswered: onAnswered,
        );
      case AnswerType.typed:
        return TypedAnswerWidget(
          question: question,
          locked: locked,
          answerState: answerState,
          onAnswered: onAnswered,
        );
      case AnswerType.imageClick:
        return ImageClickWidget(
          question: question,
          locked: locked,
          answerState: answerState,
          onAnswered: onAnswered,
        );
      case AnswerType.flashcard:
        return FlashcardWidget(
          question: question,
          locked: locked,
          onAnswered: onAnswered,
          onSrsAnswered: onFlashcardSrsAnswered,
          onFirstFlip: onFlashcardFlipped,
          spacedRepetitionMode: spacedRepetitionMode,
        );
      case AnswerType.sorting:
        return SortingWidget(
          question: question,
          locked: locked,
          answerState: answerState,
          onAnswered: onAnswered,
        );
      case AnswerType.set:
        return SetWidget(
          question: question,
          locked: locked,
          answerState: answerState,
          onAnswered: onAnswered,
        );
      case AnswerType.external:
        return ExternalQuizWidget(
          question: question,
          locked: locked,
          onScored: onExternalScored ?? (correct, total) {},
          onSkip: onSkip,
          gradeTarget: externalGradeTarget,
        );
      case AnswerType.mapRegion:
        return MapRegionWidget(
          question: question,
          locked: locked,
          answerState: answerState,
          onAnswered: onAnswered,
          showBorders: mapShowBorders,
        );
    }
  }
}