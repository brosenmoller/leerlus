import 'package:leerlus/models/answer_type.dart' show AnswerType;
import 'package:leerlus/models/question_data.dart';

/// A shuffled copy of [questions] in which a flashcard's back is never followed
/// by a card with that same text on its front, where avoidable.
List<QuestionData> scrambleQuestions(List<QuestionData> questions) {
  final pool = List<QuestionData>.of(questions)..shuffle();
  final n = pool.length;
  if (n < 2) return pool;

  String? frontKey(QuestionData q) {
    if (q.answerType != AnswerType.flashcard) return null;
    final t = q.flashcardConfig?.frontText?.trim().toLowerCase();
    return (t == null || t.isEmpty) ? null : t;
  }

  String? backKey(QuestionData q) {
    if (q.answerType != AnswerType.flashcard) return null;
    final t = q.flashcardConfig?.backText?.trim().toLowerCase();
    return (t == null || t.isEmpty) ? null : t;
  }

  // [0, start) is placed. Consuming an element swaps it to `start`, so removal
  // is O(1) and the order stays random.
  final result = <QuestionData>[];
  String? prevBack;
  for (int start = 0; start < n; start++) {
    int pick = start;
    if (prevBack != null) {
      // Falls back to `start` when every remaining card conflicts.
      for (int k = start; k < n; k++) {
        if (frontKey(pool[k]) != prevBack) {
          pick = k;
          break;
        }
      }
    }
    final chosen = pool[pick];
    pool[pick] = pool[start];
    pool[start] = chosen;
    result.add(chosen);
    prevBack = backKey(chosen);
  }
  return result;
}
