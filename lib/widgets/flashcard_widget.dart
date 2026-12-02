import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:leerlus/models/occlusion_data.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/screens/question_display/srs_buttons.dart';
import 'package:leerlus/widgets/app_image.dart';
import 'package:leerlus/widgets/auto_scale_text.dart';
import 'package:leerlus/widgets/occluded_image.dart';
import 'package:leerlus/models/media_kind.dart';
import 'package:leerlus/widgets/media_player_widget.dart';
import 'package:leerlus/l10n/app_localizations.dart';

class FlashcardWidget extends StatefulWidget {
  final QuestionData question;
  final bool locked;
  final Function(bool isCorrect) onAnswered;
  final Function(SrsQuality quality)? onSrsAnswered;
  final bool spacedRepetitionMode;

  /// Called once, the first time the card is turned to its back.
  final VoidCallback? onFirstFlip;

  const FlashcardWidget({
    super.key,
    required this.question,
    required this.locked,
    required this.onAnswered,
    this.onSrsAnswered,
    required this.spacedRepetitionMode,
    this.onFirstFlip,
  });

  @override
  State<FlashcardWidget> createState() => _FlashcardWidgetState();
}

class _FlashcardWidgetState extends State<FlashcardWidget>
    with SingleTickerProviderStateMixin {
  late bool _sidesSwapped;
  late AnimationController _controller;

  // True once the card has been flipped at least once. Distinct from
  // _controller.isDismissed, which is also true after flipping back to the
  // front — the answer buttons must stay live in that case.
  bool _hasFlipped = false;

  @override
  void initState() {
    super.initState();
    final config = widget.question.flashcardConfig!;
    _sidesSwapped = config.randomizeSides && Random().nextBool();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    // Rebuild button section on status changes (dismissed / completed).
    // The card uses AnimatedBuilder for per-frame updates; buttons only need status.
    _controller.addStatusListener((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Flips either way: the card can be turned back and forth freely until an
  // answer is given (which locks it). Taps mid-animation are ignored.
  void _flip() {
    if (widget.locked || _controller.isAnimating) return;
    if (!_hasFlipped) {
      setState(() => _hasFlipped = true);
      widget.onFirstFlip?.call();
    }
    if (_controller.isCompleted) {
      _controller.reverse();
    } else {
      _controller.forward();
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.question.flashcardConfig!;

    final frontText = _sidesSwapped ? config.backText : config.frontText;
    final frontImagePath = _sidesSwapped
        ? config.backImagePath
        : config.frontImagePath;
    final backText = _sidesSwapped ? config.frontText : config.backText;
    final backImagePath = _sidesSwapped
        ? config.frontImagePath
        : config.backImagePath;
    final l10n = AppLocalizations.of(context);
    final frontLabel = _sidesSwapped ? l10n.flashcardBack : l10n.flashcardFront;
    final backLabel = _sidesSwapped ? l10n.flashcardFront : l10n.flashcardBack;
    final frontOcclusion =
        widget.question.occlusionDataByImage[_sidesSwapped ? 'back' : 'front'];

    // A face showing both an image and text needs more vertical room, so the
    // card switches to a tall portrait shape whenever either side has both.
    // The AspectRatio still shrinks to fit on short screens.
    final frontHasBoth = frontImagePath != null && frontText != null;
    final backHasBoth = backImagePath != null && backText != null;
    final cardAspectRatio = (frontHasBoth || backHasBoth) ? 2 / 3 : 5 / 4;

    // The answer buttons are always in the layout tree to anchor the button
    // section height. They fade in on the first flip; the flip button is
    // overlaid as a positioned child so it never affects layout height.
    // This keeps the Expanded card area — and therefore card position — stable
    // across all three states: before flip, during flip, and after flip.
    final answerButtons = widget.spacedRepetitionMode
        ? SrsButtons(
            question: widget.question,
            // _hasFlipped, not isCompleted: SrsButtons claims focus on a
            // false→true edge and has no release path, so this must only
            // transition once — not on every flip back to the front.
            autofocus: _hasFlipped,
            // Branch explicitly: onSrsAnswered is a void callback, so
            // `onSrsAnswered?.call(...) ?? onAnswered(true)` would fire BOTH
            // (the call returns null, triggering the ?? fallback) and record
            // the answer twice.
            onAnswered: (quality) {
              final onSrs = widget.onSrsAnswered;
              if (onSrs != null) {
                onSrs(quality);
              } else {
                widget.onAnswered(true);
              }
            },
          )
        : Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: widget.locked
                        ? null
                        : () => widget.onAnswered(false),
                    icon: const Icon(Icons.close, color: Colors.red),
                    label: Text(
                      l10n.flashcardIncorrect,
                      style: const TextStyle(color: Colors.red),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.red),
                    ),
                  ),
                  const SizedBox(width: 16),
                  FilledButton.icon(
                    onPressed: widget.locked
                        ? null
                        : () => widget.onAnswered(true),
                    icon: const Icon(Icons.check),
                    label: Text(l10n.flashcardCorrect),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.green.shade600,
                    ),
                  ),
                ],
              ),
            ),
          );

    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        // Enter / Space flips the card while it's still on the front.
        // Once flipped, let the event propagate so focused answer/SRS
        // buttons handle it normally.
        if (event is KeyDownEvent &&
            _controller.isDismissed &&
            !widget.locked &&
            (event.logicalKey == LogicalKeyboardKey.enter ||
                event.logicalKey == LogicalKeyboardKey.numpadEnter ||
                event.logicalKey == LogicalKeyboardKey.space)) {
          _flip();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Center(
          child: ConstrainedBox(
            // Same cap as the question text and options elsewhere.
            constraints: const BoxConstraints(maxWidth: 800),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.center,
                    child: AspectRatio(
                      aspectRatio: cardAspectRatio,
                      child: AnimatedBuilder(
                        animation: _controller,
                        builder: (context, _) {
                          final t = _controller.value;
                          final showFront = t < 0.5;
                          // Normalize t to 0→1 within each half and apply a curve
                          // so the first half eases in (compress) and second eases out (expand).
                          final halfT = showFront ? t / 0.5 : (t - 0.5) / 0.5;
                          final curvedT = showFront
                              ? Curves.easeIn.transform(halfT)
                              : Curves.easeOut.transform(halfT);
                          final scaleX = showFront ? 1.0 - curvedT : curvedT;

                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              Transform.scale(
                                scaleX: scaleX,
                                child: showFront
                                    ? _CardFace(
                                        label: frontLabel,
                                        text: frontText,
                                        imagePath: frontImagePath,
                                        occlusionData: frontOcclusion,
                                        tapToFlip: !widget.locked,
                                        onTap: _flip,
                                      )
                                    : _CardFace(
                                        label: backLabel,
                                        text: backText,
                                        imagePath: backImagePath,
                                        tapToFlip: !widget.locked,
                                        onTap: _flip,
                                      ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Stack(
                  children: [
                    // Answer buttons: always in layout (height anchor).
                    // Non-interactive and invisible until the first flip; from
                    // then on they stay live, including on the front face.
                    ExcludeFocus(
                      excluding: !_hasFlipped,
                      child: IgnorePointer(
                        ignoring: !_hasFlipped,
                        child: AnimatedOpacity(
                          opacity: _hasFlipped ? 1.0 : 0.0,
                          duration: const Duration(milliseconds: 200),
                          child: answerButtons,
                        ),
                      ),
                    ),
                    // Flip button: positioned overlay, only present before the
                    // first flip. Does not contribute to Stack height.
                    if (!_hasFlipped)
                      Positioned.fill(
                        child: Center(
                          child: OutlinedButton.icon(
                            onPressed: widget.locked ? null : _flip,
                            icon: const Icon(Icons.flip),
                            label: Text(l10n.flashcardFlip),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CardFace extends StatefulWidget {
  final String label;
  final String? text;
  final String? imagePath;
  final OcclusionData? occlusionData;
  final bool tapToFlip;
  final VoidCallback? onTap;

  const _CardFace({
    required this.label,
    this.text,
    this.imagePath,
    this.occlusionData,
    this.tapToFlip = false,
    this.onTap,
  });

  @override
  State<_CardFace> createState() => _CardFaceState();
}

class _CardFaceState extends State<_CardFace> {
  // Real aspect ratio of the image, resolved async. With occlusion the overlay
  // is painted on an AspectRatio that exactly matches the image (no
  // letterboxing offset, mirrors QuestionImage); with text it caps the image
  // slot so no empty band opens up between image and text.
  double? _aspectRatio;

  // Whether text on this face is selected, and whether it was when the current
  // pointer went down. A tap while text is selected clears it instead of
  // flipping. The flip tap wins the arena, so the region never sees that tap
  // and has to be cleared by hand.
  final _selectionKey = GlobalKey<SelectionAreaState>();
  bool _hasSelection = false;
  bool _selectionAtPointerDown = false;

  void _handleTap() {
    if (_selectionAtPointerDown) {
      _selectionKey.currentState?.selectableRegion.clearSelection();
      _hasSelection = false;
      return;
    }
    widget.onTap?.call();
  }

  @override
  void initState() {
    super.initState();
    _resolveAspectRatioIfNeeded();
  }

  @override
  void didUpdateWidget(_CardFace old) {
    super.didUpdateWidget(old);
    if (widget.imagePath != old.imagePath) {
      _aspectRatio = null;
      _resolveAspectRatioIfNeeded();
    }
  }

  void _resolveAspectRatioIfNeeded() {
    final path = widget.imagePath;
    if (path == null) return;
    // A clip has no aspect ratio to resolve.
    if (!mediaKindOf(path).isImage) return;
    resolveImageAspectRatio(path).then((r) {
      if (mounted) setState(() => _aspectRatio = r);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = widget.label;
    final text = widget.text;
    final imagePath = widget.imagePath;
    final occlusionData = widget.occlusionData;

    // Image rendering shared between the image-only and image+text layouts.
    // With occlusion, paint the overlay on an AspectRatio that matches the
    // image so hidden/highlight areas land exactly on it. Until the ratio
    // resolves (or without occlusion), fall back to a plain contained image.
    Widget buildMedia(String path, {Alignment alignment = Alignment.center}) {
      final kind = mediaKindOf(path);
      if (!kind.isImage) {
        return Align(
          alignment: alignment,
          child: MediaPlayerWidget(
            // Keyed on the path so flipping to the other side builds a fresh
            // player rather than reusing one still holding this side's clip.
            key: ValueKey(path),
            path: path,
            autoPlay: kind.isAudio,
            // No cap of its own: the card face already bounds the box, and the
            // default 260 left the picture floating in the middle of a much
            // larger face with dead space all around it.
            maxHeight: double.infinity,
          ),
        );
      }
      return Align(
        alignment: alignment,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: occlusionData != null && _aspectRatio != null
              ? AspectRatio(
                  aspectRatio: _aspectRatio!,
                  child: OccludedImage(
                    imagePath: path,
                    occlusionData: occlusionData,
                    revealed: false,
                  ),
                )
              : AppImage(path: path, fit: BoxFit.contain),
        ),
      );
    }

    Widget buildContent() {
      if (imagePath != null && text != null) {
        // The text takes only the lines it needs (scaling down, then
        // scrolling, past its cap); the image gets everything else.
        return CustomMultiChildLayout(
          delegate: _ImageTextDelegate(imageAspectRatio: _aspectRatio),
          children: [
            LayoutId(
              id: _FaceSlot.media,
              child: buildMedia(imagePath, alignment: Alignment.topCenter),
            ),
            LayoutId(
              id: _FaceSlot.text,
              child: AutoScaleText(
                text: text,
                style: theme.textTheme.titleLarge,
                expand: false,
              ),
            ),
          ],
        );
      }
      if (imagePath != null) {
        return buildMedia(imagePath);
      }
      if (text != null) {
        return AutoScaleText(text: text, style: theme.textTheme.titleLarge);
      }
      return const SizedBox.shrink();
    }

    // The SelectionArea sits outside the tap detector on purpose: the deeper
    // recognizer wins a plain tap, so tapping the text still flips the card
    // while a drag or long-press selects.
    return SelectionArea(
      key: _selectionKey,
      onSelectionChanged: (content) =>
          _hasSelection = content != null && content.plainText.isNotEmpty,
      child: Listener(
        onPointerDown: (_) => _selectionAtPointerDown = _hasSelection,
        child: GestureDetector(
          onTap: widget.tapToFlip ? _handleTap : null,
          child: Card(
            elevation: 3,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Expanded(child: buildContent()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _FaceSlot { media, text }

/// Lays out a face with both an image and text: the text first, shrink-wrapped
/// and capped at [_maxTextFraction] of the face, then the image at full width
/// in whatever height is left. With a known [imageAspectRatio] the image slot
/// is no taller than the image itself. The image is anchored to the top with
/// the text right below it; any spare height is left at the bottom.
class _ImageTextDelegate extends MultiChildLayoutDelegate {
  final double? imageAspectRatio;

  _ImageTextDelegate({this.imageAspectRatio});

  static const double _maxTextFraction = 0.35;
  static const double _gap = 8;

  @override
  void performLayout(Size size) {
    final width = size.width;
    final height = size.height;

    final text = layoutChild(
      _FaceSlot.text,
      BoxConstraints(
        minWidth: width,
        maxWidth: width,
        maxHeight: height * _maxTextFraction,
      ),
    );

    final available = max(0.0, height - text.height - _gap);
    final ratio = imageAspectRatio;
    final mediaHeight = ratio != null && ratio > 0
        ? min(available, width / ratio)
        : available;
    layoutChild(
      _FaceSlot.media,
      BoxConstraints.tightFor(width: width, height: mediaHeight),
    );

    positionChild(_FaceSlot.media, Offset.zero);
    positionChild(_FaceSlot.text, Offset(0, mediaHeight + _gap));
  }

  @override
  bool shouldRelayout(_ImageTextDelegate oldDelegate) =>
      oldDelegate.imageAspectRatio != imageAspectRatio;
}
