import 'package:flutter/material.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/media_kind.dart';
import 'flashcard_side_editor.dart';

class FlashcardSection extends StatelessWidget {
  /// Swaps the front and back (text, attachments and occlusion).
  final VoidCallback onSwapSides;
  final TextEditingController frontTextController;
  final TextEditingController backTextController;
  final FocusNode? frontFocusNode;
  final FocusNode? backFocusNode;
  final List<String> frontMedia;
  final List<String> backMedia;
  final Future<void> Function(MediaKind kind, String path) onAttachFront;
  final Future<void> Function(MediaKind kind, String path) onAttachBack;
  final void Function(String path) onRemoveFront;
  final void Function(String path) onRemoveBack;

  const FlashcardSection({
    super.key,
    required this.onSwapSides,
    required this.frontTextController,
    required this.backTextController,
    this.frontFocusNode,
    this.backFocusNode,
    required this.frontMedia,
    required this.backMedia,
    required this.onAttachFront,
    required this.onAttachBack,
    required this.onRemoveFront,
    required this.onRemoveBack,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FlashcardSideEditor(
          headerLabel: l10n.flashcardFrontSide,
          textOptionalLabel: l10n.flashcardFrontTextOptional,
          textController: frontTextController,
          focusNode: frontFocusNode,
          media: frontMedia,
          onAttach: onAttachFront,
          onRemove: onRemoveFront,
        ),
        const SizedBox(height: 4),
        // A row of its own between the sides. Same width as the clip buttons
        // and right-aligned like them, so it sits between the two in their
        // column.
        Align(
          alignment: Alignment.centerRight,
          child: IconButton(
            onPressed: onSwapSides,
            tooltip: l10n.flashcardSwapSides,
            icon: const Icon(Icons.swap_vert),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(
                minWidth: 48, maxWidth: 48, minHeight: 32, maxHeight: 32),
            visualDensity: VisualDensity.compact,
          ),
        ),
        const SizedBox(height: 4),
        FlashcardSideEditor(
          headerLabel: l10n.flashcardBackSide,
          textOptionalLabel: l10n.flashcardBackTextOptional,
          textController: backTextController,
          focusNode: backFocusNode,
          media: backMedia,
          onAttach: onAttachBack,
          onRemove: onRemoveBack,
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
