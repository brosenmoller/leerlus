import 'package:flutter/material.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/utils/typo_match.dart';

/// Shows every typo in an answer next to its correction and asks whether the
/// answer counts as correct. Dismissing it (Escape, back) counts as incorrect.
/// Neither button is focused, so a hasty Enter cannot decide it.
Future<bool> confirmTypos(BuildContext context, List<TypoMatch> typos) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _TypoDialog(typos: typos),
  );
  return result ?? false;
}

class _TypoDialog extends StatefulWidget {
  final List<TypoMatch> typos;

  const _TypoDialog({required this.typos});

  @override
  State<_TypoDialog> createState() => _TypoDialogState();
}

class _TypoDialogState extends State<_TypoDialog> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return AlertDialog(
      title: Text(l10n.typoDialogTitle),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        // Always show the thumb when the list overflows (a set answer can have
        // many typos), so it is clear there is more; it paints nothing when
        // everything fits.
        child: Scrollbar(
          controller: _scrollController,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _scrollController,
            padding: const EdgeInsets.only(right: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.typoDialogBody),
                for (final typo in widget.typos) ...[
                  const SizedBox(height: 16),
                  Text(l10n.typoYouTyped, style: labelStyle),
                  const SizedBox(height: 2),
                  _diffText(context, typo.inputSpans, Colors.red),
                  const SizedBox(height: 8),
                  Text(l10n.typoCorrection, style: labelStyle),
                  const SizedBox(height: 2),
                  _diffText(context, typo.answerSpans, Colors.green),
                ],
              ],
            ),
          ),
        ),
      ),
      // On narrow screens the buttons stack: center them with some room.
      actionsOverflowAlignment: OverflowBarAlignment.center,
      actionsOverflowButtonSpacing: 8,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.typoMarkIncorrect),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.typoMarkCorrect),
        ),
      ],
    );
  }

  Widget _diffText(
    BuildContext context,
    List<DiffSpan> spans,
    MaterialColor color,
  ) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = Theme.of(context).textTheme.titleMedium;
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          for (final span in spans)
            TextSpan(
              text: span.text,
              style: span.changed
                  ? TextStyle(
                      fontWeight: FontWeight.bold,
                      color: dark ? color.shade200 : color.shade800,
                      backgroundColor: color.withValues(
                        alpha: dark ? 0.25 : 0.15,
                      ),
                      decoration: TextDecoration.underline,
                      decorationColor: dark ? color.shade200 : color.shade800,
                    )
                  : null,
            ),
        ],
      ),
    );
  }
}
