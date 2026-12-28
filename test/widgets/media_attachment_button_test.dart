import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/widgets/media_attachment_button.dart';
import 'package:leerlus/widgets/media_preview.dart';

void main() {
  // Absolute, so no content folder is needed. The files need not exist.
  const paths = ['/nowhere/first.png', '/nowhere/second.png'];

  Future<void> previewAndClose(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: MediaAttachmentButton(
            attachments: paths,
            onAttach: (_, _) async {},
            onRemove: (_) {},
          ),
        ),
      ),
    ));

    await tester.tap(find.byIcon(Icons.attach_file));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manage attachments (2)'));
    await tester.pumpAndSettle();

    // Twice, since the list must keep working after the first return.
    for (final name in ['first.png', 'second.png']) {
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      final dialog = find.byType(MediaPreviewDialog);
      expect(dialog, findsOneWidget);

      await tester.tap(find.descendant(
          of: dialog, matching: find.byIcon(Icons.close)));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(find.text('first.png'), findsOneWidget);
      expect(find.text('second.png'), findsOneWidget);
    }
  }

  testWidgets('closing a preview returns to the manage sheet (narrow)',
      (tester) => previewAndClose(tester, const Size(400, 800)));

  testWidgets('closing a preview returns to the manage menu (wide)',
      (tester) => previewAndClose(tester, const Size(1200, 800)));
}
