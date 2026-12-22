import 'package:flutter/material.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/models/quiz_data.dart';
import 'package:leerlus/screens/manage_content_screens/edit_question_screen.dart';
import 'package:leerlus/services/question_service.dart';

/// The quiz [questionId] belongs to (the first, if it is in several).
QuizData? quizOfQuestion(String questionId) {
  for (final quiz in QuestionService().getAllQuizzes()) {
    if (quiz.questionIds.contains(questionId)) return quiz;
  }
  return null;
}

/// Opens [questionId] in the editor from a study session and returns the
/// updated question once it is saved, or null when the editor was closed
/// without saving (or the question could not be found). [quizId] is the quiz
/// the session is studying; without it the question's first quiz is used,
/// which only matters for "Save & add reversed copy".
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

  // The editor already refreshed after its write; this keeps the cache
  // certain to match before the session reads the question back.
  await QuestionService().refresh();
  return QuestionService().getQuestion(questionId);
}
