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

  // Real aspect ratios of the faces' images, by path, resolved async. They
  // decide both how tall the card needs to be and how each face lays out its
  // image, so they are resolved once here rather than per face.
  final Map<String, double> _imageRatios = {};

  // The attachment each side shows this time (by the config's own sides,
  // before any swap), picked once from the side's variants.
  String? _frontPath;
  String? _backPath;

  static String? _pick(List<String> media) {
    if (media.isEmpty) return null;
    if (media.length == 1) return media.first;
    return media[Random().nextInt(media.length)];
  }

  @override
  void initState() {
    super.initState();
    final config = widget.question.flashcardConfig!;
    _sidesSwapped = config.randomizeSides && Random().nextBool();
    _frontPath = _pick(config.frontMedia);
    _backPath = _pick(config.backMedia);
    // A cached image answers synchronously, still inside initState, so the
    // first frame already has the final size. Otherwise the card stays
    // invisible until the ratios are in (see _ratiosPending).
    var inInitState = true;
    for (final path in {_frontPath, _backPath}) {
      if (path == null || !mediaKindOf(path).isImage) continue;
      listenImageAspectRatio(path, (r) {
        if (!mounted) return;
        if (inInitState) {
          _imageRatios[path] = r;
        } else {
          setState(() => _imageRatios[path] = r);
        }
      });
    }
    inInitState = false;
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

  /// The aspect ratio a face's media takes up: the image's own once resolved,
  /// 16:9 for a video (its real ratio is only known once the player loads,
  /// and it is contained anyway), null for audio or no media.
  double? _ratioFor(String? path) {
    if (path == null) return null;
    final kind = mediaKindOf(path);
    if (kind.isImage) return _imageRatios[path];
    if (kind.isAudio) return null;
    return 16 / 9;
  }

  /// The card height a face with both an image (or video) and text needs at
  /// [cardWidth] to show the image at full width with the text below it.
  /// Mirrors the chrome of [_CardFace]: the [Card]'s margin, its padding and
  /// the label line.
  double _neededHeight({
    required double cardWidth,
    required String label,
    required String? text,
    required double? ratio,
    required ThemeData theme,
    required TextStyle? textStyle,
    required TextScaler textScaler,
  }) {
    if (text == null || ratio == null || ratio <= 0) return 0;
    const cardMargin = 4.0;
    const padding = 12.0;
    final innerWidth = max(0.0, cardWidth - 2 * (cardMargin + padding));
    double measure(String s, TextStyle? style, TextAlign align) {
      final painter = TextPainter(
        text: TextSpan(text: s, style: style),
        textDirection: TextDirection.ltr,
        textAlign: align,
        textScaler: textScaler,
      )..layout(maxWidth: innerWidth);
      final height = painter.height;
      painter.dispose();
      return height;
    }

    return 2 * (cardMargin + padding) +
        measure(label, _CardFace.labelStyle(theme), TextAlign.start) +
        _CardFace.labelGap +
        innerWidth / ratio +
        _ImageTextDelegate.gap +
        measure(text, textStyle, TextAlign.center);
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.question.flashcardConfig!;
    final theme = Theme.of(context);
    final textScaler = MediaQuery.textScalerOf(context);
    final textStyle = _CardFace.textStyle(context);

    final frontText = _sidesSwapped ? config.backText : config.frontText;
    final frontImagePath = _sidesSwapped ? _backPath : _frontPath;
    final backText = _sidesSwapped ? config.frontText : config.backText;
    final backImagePath = _sidesSwapped ? _frontPath : _backPath;
    final l10n = AppLocalizations.of(context);
    final frontLabel = _sidesSwapped ? l10n.flashcardBack : l10n.flashcardFront;
    final backLabel = _sidesSwapped ? l10n.flashcardFront : l10n.flashcardBack;
    // A side's occlusion belongs to its first attachment, so it only shows
    // when that one was picked.
    final frontOcclusion = frontImagePath != null &&
            frontImagePath ==
                (_sidesSwapped ? config.backImagePath : config.frontImagePath)
        ? widget.question.occlusionDataByImage[_sidesSwapped ? 'back' : 'front']
        : null;

    final frontRatio = _ratioFor(frontImagePath);
    final backRatio = _ratioFor(backImagePath);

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

    final card = AnimatedBuilder(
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
                      imageAspectRatio: _imageRatios[frontImagePath],
                      occlusionData: frontOcclusion,
                      tapToFlip: !widget.locked,
                      onTap: _flip,
                    )
                  : _CardFace(
                      label: backLabel,
                      text: backText,
                      imagePath: backImagePath,
                      imageAspectRatio: _imageRatios[backImagePath],
                      tapToFlip: !widget.locked,
                      onTap: _flip,
                    ),
            ),
          ],
        );
      },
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
                  // The card is the normal 5:4 shape (shrinking to fit a short
                  // screen) and only grows taller when a face's image plus text
                  // need more room at that width, up to the available height.
                  // Both faces share the size, so a flip never jumps.
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final width = min(
                        constraints.maxWidth,
                        constraints.maxHeight * 5 / 4,
                      );
                      double need(String label, String? text, double? ratio) =>
                          _neededHeight(
                            cardWidth: width,
                            label: label,
                            text: text,
                            ratio: ratio,
                            theme: theme,
                            textStyle: textStyle,
                            textScaler: textScaler,
                          );
                      final height = min(
                        constraints.maxHeight,
                        [
                          width * 4 / 5,
                          need(frontLabel, frontText, frontRatio),
                          need(backLabel, backText, backRatio),
                        ].reduce(max),
                      );
                      // While an image's ratio is still loading (a few ms
                      // from disk) the card's size and the image's box are
                      // not final yet; showing them would flash a wrong size
                      // that snaps to the right one a frame later.
                      final pending = [frontImagePath, backImagePath].any(
                        (p) =>
                            p != null &&
                            mediaKindOf(p).isImage &&
                            !_imageRatios.containsKey(p),
                      );
                      return Center(
                        child: SizedBox(
                          width: width,
                          height: height,
                          child: Opacity(
                            opacity: pending ? 0 : 1,
                            child: card,
                          ),
                        ),
                      );
                    },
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

  /// Real aspect ratio of the image, null until resolved (and for clips).
  /// With occlusion the overlay is painted on an AspectRatio that exactly
  /// matches the image (no letterboxing offset, mirrors QuestionImage); with
  /// text it caps the image slot so no empty band opens up between image and
  /// text.
  final double? imageAspectRatio;
  final OcclusionData? occlusionData;
  final bool tapToFlip;
  final VoidCallback? onTap;

  const _CardFace({
    required this.label,
    this.text,
    this.imagePath,
    this.imageAspectRatio,
    this.occlusionData,
    this.tapToFlip = false,
    this.onTap,
  });

  /// Gap between the label and the content. [FlashcardWidget] sizes the card
  /// with these, so they must match what [build] lays out.
  static const double labelGap = 4;

  /// Tablets, laptops and desktops: shortest side 600 or more, Material's
  /// non-compact size. Phones keep the tighter face layout.
  static bool isLargeScreen(BuildContext context) =>
      MediaQuery.sizeOf(context).shortestSide >= 600;

  /// The face text's starting (largest) size; [AutoScaleText] shrinks it from
  /// there when it does not fit. Larger screens start bigger, since titleLarge
  /// (22) left a short text small in a big, mostly empty face.
  static TextStyle? textStyle(BuildContext context) {
    final style = Theme.of(context).textTheme.titleLarge;
    return isLargeScreen(context) ? style?.copyWith(fontSize: 30) : style;
  }

  static TextStyle? labelStyle(ThemeData theme) =>
      theme.textTheme.labelSmall?.copyWith(
        color: theme.colorScheme.primary,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.2,
      );

  @override
  State<_CardFace> createState() => _CardFaceState();
}

class _CardFaceState extends State<_CardFace> {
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = widget.label;
    final text = widget.text;
    final imagePath = widget.imagePath;
    final occlusionData = widget.occlusionData;
    final aspectRatio = widget.imageAspectRatio;

    // Image rendering shared between the image-only and image+text layouts.
    // The image always fills its slot (scaled up if the file is small): under
    // the Align a bare Image is loose and takes its native pixel size, which
    // left a low-res picture tiny in a corner of a big slot. With the ratio
    // known, an AspectRatio box is the largest that fits, so the rounded
    // corners sit on the picture and an occlusion overlay lands exactly on it.
    // Until then the image is contained in the whole slot.
    Widget buildMedia(
      String path, {
      Alignment alignment = Alignment.center,
      bool shrinkWrap = false,
    }) {
      final kind = mediaKindOf(path);
      if (!kind.isImage) {
        return Align(
          alignment: alignment,
          // Shrink-wrapped, the slot is only as big as the player, so the
          // layout delegate can put the text right below it.
          widthFactor: shrinkWrap ? 1 : null,
          heightFactor: shrinkWrap ? 1 : null,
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
      if (aspectRatio == null) {
        return AppImage(
          path: path,
          fit: BoxFit.contain,
          width: double.infinity,
          height: double.infinity,
        );
      }
      return Align(
        alignment: alignment,
        child: AspectRatio(
          aspectRatio: aspectRatio,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: occlusionData != null
                ? OccludedImage(
                    imagePath: path,
                    occlusionData: occlusionData,
                    revealed: false,
                  )
                : AppImage(path: path, fit: BoxFit.fill),
          ),
        ),
      );
    }

    Widget buildContent() {
      if (imagePath != null && text != null) {
        // The text takes only the lines it needs (scaling down, then
        // scrolling, past its cap); the image gets everything else.
        final isAudio = mediaKindOf(imagePath).isAudio;
        // Phones keep the tight layout; larger screens give the text a
        // roomier band and the block some room above and below.
        final large = _CardFace.isLargeScreen(context);
        return CustomMultiChildLayout(
          delegate: _ImageTextDelegate(
            imageAspectRatio: aspectRatio,
            isAudio: isAudio,
            minTextFraction: large ? 0.2 : 0,
            verticalMargin: large ? 16 : 0,
          ),
          children: [
            LayoutId(
              id: _FaceSlot.media,
              child: buildMedia(
                imagePath,
                alignment: isAudio ? Alignment.center : Alignment.topCenter,
                shrinkWrap: isAudio,
              ),
            ),
            LayoutId(
              id: _FaceSlot.text,
              child: AutoScaleText(
                text: text,
                style: _CardFace.textStyle(context),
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
        return AutoScaleText(text: text, style: _CardFace.textStyle(context));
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
                  Text(label, style: _CardFace.labelStyle(theme)),
                  const SizedBox(height: _CardFace.labelGap),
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
/// and capped at [_maxTextFraction] of the face (or more, if a full-width image
/// leaves more), then the image at full width in whatever height is left. With
/// a known [imageAspectRatio] the image slot is no taller than the image
/// itself. Image and text are centered together, the text at the top of its
/// band right below the image.
///
/// With [isAudio] the player is only a short row: it takes its natural height,
/// the text gets the rest, and the two are centered together like a text-only
/// face.
class _ImageTextDelegate extends MultiChildLayoutDelegate {
  final double? imageAspectRatio;
  final bool isAudio;

  /// Least share of the face height the text is centered in, even when it
  /// needs less. 0 on phones; on larger screens a one-line caption under a
  /// big image otherwise looks cramped against the bottom edge.
  final double minTextFraction;

  /// Extra space above the image and below the text band (not used for
  /// audio). 0 on phones.
  final double verticalMargin;

  _ImageTextDelegate({
    this.imageAspectRatio,
    this.isAudio = false,
    this.minTextFraction = 0,
    this.verticalMargin = 0,
  });

  static const double _maxTextFraction = 0.35;

  /// Gap between image and text. [FlashcardWidget] sizes the card with it.
  static const double gap = 8;
  static const double _audioGap = 16;

  @override
  void performLayout(Size size) {
    final width = size.width;
    final height = size.height;

    if (isAudio) {
      final media = layoutChild(
        _FaceSlot.media,
        BoxConstraints(maxWidth: width, maxHeight: height),
      );
      final text = layoutChild(
        _FaceSlot.text,
        BoxConstraints(
          minWidth: width,
          maxWidth: width,
          maxHeight: max(0.0, height - media.height - _audioGap),
        ),
      );
      final total = media.height + _audioGap + text.height;
      final top = max(0.0, (height - total) / 2);
      positionChild(_FaceSlot.media, Offset((width - media.width) / 2, top));
      positionChild(
        _FaceSlot.text,
        Offset(0, top + media.height + _audioGap),
      );
      return;
    }

    // [verticalMargin] above the image and below the text band, taken from
    // the image like the band is.
    final inner = max(0.0, height - 2 * verticalMargin);

    // The text may also take whatever a full-width image leaves over, so on a
    // card FlashcardWidget grew to fit, a longer text is not squeezed.
    final ratio = imageAspectRatio;
    final fullImageHeight =
        ratio != null && ratio > 0 ? width / ratio : double.infinity;
    final text = layoutChild(
      _FaceSlot.text,
      BoxConstraints(
        minWidth: width,
        maxWidth: width,
        maxHeight: max(
          inner * _maxTextFraction,
          inner - fullImageHeight - gap,
        ),
      ),
    );

    // The band under the image the text sits at the top of: at least
    // [minTextFraction] of the face, which the image gives up by shrinking
    // (narrower, with empty bars beside it) rather than the card getting
    // wider.
    final textBand = max(text.height, inner * minTextFraction);
    final available = max(0.0, inner - textBand - gap);
    final mediaHeight = min(available, fullImageHeight);
    layoutChild(
      _FaceSlot.media,
      BoxConstraints.tightFor(width: width, height: mediaHeight),
    );

    // Centered as a block, so spare height is split above and below.
    final top = verticalMargin +
        max(0.0, (inner - mediaHeight - gap - textBand) / 2);
    positionChild(_FaceSlot.media, Offset(0, top));
    positionChild(_FaceSlot.text, Offset(0, top + mediaHeight + gap));
  }

  @override
  bool shouldRelayout(_ImageTextDelegate oldDelegate) =>
      oldDelegate.imageAspectRatio != imageAspectRatio ||
      oldDelegate.isAudio != isAudio ||
      oldDelegate.minTextFraction != minTextFraction ||
      oldDelegate.verticalMargin != verticalMargin;
}
