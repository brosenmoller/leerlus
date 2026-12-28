import 'package:flutter/material.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/models/quiz_data.dart';
import 'package:leerlus/screens/manage_content_screens/edit_question_screen.dart';
import 'package:leerlus/services/question_service.dart';

/// The first quiz [questionId] belongs to.
QuizData? quizOfQuestion(String questionId) {
  for (final quiz in QuestionService().getAllQuizzes()) {
    if (quiz.questionIds.contains(questionId)) return quiz;
  }
  return null;
}

/// Opens [questionId] in the editor. Returns the updated question after a save,
/// else null. [quizId] is where a reversed copy is added; defaults to the
/// question's first quiz.
Future<QuestionData?> editQuestionFromSession(
  BuildContext context,
  String questionId, {
  String? quizId,
}) async {
  final db = AppDatabase.instance;
  final resolvedQuizId = quizId ?? quizOfQuestion(questionId)?.id;
  final row = await db.getQuestionById(questionId);
  if (resolvedQuizId == null || row == null || !context.mounted) return null;

  final result = await Navigator.push<Map<String, dynamic>>(
    context,
    MaterialPageRoute(
      builder: (_) => EditQuestionScreen(
        quizId: resolvedQuizId,
        db: db,
        question: row,
      ),
    ),
  );
  if (result == null) return null;

  // Ensures the cache matches the save before it is read back.
  await QuestionService().refresh();
  return QuestionService().getQuestion(questionId);
}
