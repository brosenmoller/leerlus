import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/answer_configs.dart';
import 'package:leerlus/models/answer_type.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/widgets/flashcard_widget.dart';

void main() {
  const front = 'What is the capital of France';
  const back = 'Paris';

  Future<void> pumpCard(WidgetTester tester) {
    return tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FlashcardWidget(
            question: QuestionData(
              id: 'q1',
              questionVariants: const [front],
              answerType: AnswerType.flashcard,
              flashcardConfig: FlashcardConfig(frontText: front, backText: back),
            ),
            locked: false,
            onAnswered: (_) {},
            spacedRepetitionMode: false,
          ),
        ),
      ),
    );
  }

  Future<void> mouseDragAcross(WidgetTester tester, Finder text) async {
    final rect = tester.getRect(text);
    final gesture = await tester.startGesture(
      rect.centerLeft + const Offset(2, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    await gesture.moveTo(rect.centerRight - const Offset(2, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets('tapping the card text still flips it', (tester) async {
    await pumpCard(tester);
    await tester.tap(find.text(front));
    await tester.pumpAndSettle();
    expect(find.text(back), findsOneWidget);
    expect(find.text(front), findsNothing);
  });

  testWidgets('a mouse drag selects the text instead of flipping',
      (tester) async {
    await pumpCard(tester);
    await mouseDragAcross(tester, find.text(front));
    expect(find.text(front), findsOneWidget);
    expect(find.text(back), findsNothing);

    // The next tap only clears the selection; the one after flips.
    await tester.tapAt(tester.getCenter(find.text(front)),
        kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(find.text(front), findsOneWidget);

    await tester.tapAt(tester.getCenter(find.text(front)),
        kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(find.text(back), findsOneWidget);
  });
}
