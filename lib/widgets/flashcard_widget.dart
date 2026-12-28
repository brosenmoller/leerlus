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

  // Unlike _controller.isDismissed, stays true after flipping back, so the
  // answer buttons stay live.
  bool _hasFlipped = false;

  // By path. They decide the card's height and each face's layout.
  final Map<String, double> _imageRatios = {};

  // The attachment shown per side, picked once. By the config's sides, before
  // any swap.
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
    // A cached image answers synchronously, so the first frame has its final
    // size. Otherwise the card stays hidden until the ratios are in.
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
    // The buttons depend only on the animation status.
    _controller.addStatusListener((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Ignored mid-animation and once an answer is given.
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

  /// 16:9 for a video, null for audio or no media.
  double? _ratioFor(String? path) {
    if (path == null) return null;
    final kind = mediaKindOf(path);
    if (kind.isImage) return _imageRatios[path];
    if (kind.isAudio) return null;
    return 16 / 9;
  }

  /// Height a face with media and text needs at [cardWidth]. Must match the
  /// margins and padding of [_CardFace].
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
    // Occlusion belongs to the side's first attachment.
    final frontOcclusion = frontImagePath != null &&
            frontImagePath ==
                (_sidesSwapped ? config.backImagePath : config.frontImagePath)
        ? widget.question.occlusionDataByImage[_sidesSwapped ? 'back' : 'front']
        : null;

    final frontRatio = _ratioFor(frontImagePath);
    final backRatio = _ratioFor(backImagePath);

    // Always in the layout, so the card does not move when the buttons fade in.
    final answerButtons = widget.spacedRepetitionMode
        ? SrsButtons(
            question: widget.question,
            // Not isCompleted: SrsButtons claims focus once, on false to true.
            autofocus: _hasFlipped,
            // onSrsAnswered returns void, so `?.call() ?? onAnswered()` would
            // call both and record the answer twice.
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
        // 0 to 1 within each half of the flip.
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
        // Once flipped, the keys belong to the answer buttons.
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
            // Same cap as the question text and options.
            constraints: const BoxConstraints(maxWidth: 800),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  // 5:4, growing taller only when media plus text need it. Both
                  // faces share the size, so a flip never jumps.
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
                      // Hidden until the image ratios are known, which would
                      // otherwise show a wrong size for a frame.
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
                    // Invisible and non-interactive until the first flip.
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
                    // Positioned, so it does not affect the height.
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

  /// Null until resolved, and for clips. Makes the occlusion overlay match the
  /// image exactly and caps the image slot.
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

  /// [FlashcardWidget] sizes the card with these, so they must match [build].
  static const double labelGap = 4;

  /// Shortest side of 600 or more, Material's non-compact size.
  static bool isLargeScreen(BuildContext context) =>
      MediaQuery.sizeOf(context).shortestSide >= 600;

  /// The largest size; [AutoScaleText] shrinks it to fit.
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
  // A tap while text is selected clears the selection instead of flipping. The
  // flip tap wins the arena, so the region has to be cleared by hand.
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

    // Fills the slot, scaling a small image up. With the ratio known, an
    // AspectRatio box makes the rounded corners and occlusion land on the
    // picture.
    Widget buildMedia(
      String path, {
      Alignment alignment = Alignment.center,
      bool shrinkWrap = false,
    }) {
      final kind = mediaKindOf(path);
      if (!kind.isImage) {
        return Align(
          alignment: alignment,
          // Shrink-wrapped, so the text can sit right below the player.
          widthFactor: shrinkWrap ? 1 : null,
          heightFactor: shrinkWrap ? 1 : null,
          child: MediaPlayerWidget(
            // Keyed on the path, so the other side gets a fresh player.
            key: ValueKey(path),
            path: path,
            autoPlay: kind.isAudio,
            // The card face already bounds the height.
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
        // The text takes the lines it needs, up to its cap; the image gets the
        // rest.
        final isAudio = mediaKindOf(imagePath).isAudio;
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

    // Outside the tap detector: the deeper recognizer wins a plain tap, so
    // tapping text flips the card while a drag selects.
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

/// Lays out the text first, capped at [_maxTextFraction] of the face (or what a
/// full-width image leaves over), then the image in the remaining height. The
/// two are centered together.
///
/// With [isAudio] the player takes its natural height and the text the rest.
class _ImageTextDelegate extends MultiChildLayoutDelegate {
  final double? imageAspectRatio;
  final bool isAudio;

  /// Minimum share of the height for the text, so a caption on a large screen
  /// is not cramped against the edge. 0 on phones.
  final double minTextFraction;

  /// Above the image and below the text. 0 on phones, unused for audio.
  final double verticalMargin;

  _ImageTextDelegate({
    this.imageAspectRatio,
    this.isAudio = false,
    this.minTextFraction = 0,
    this.verticalMargin = 0,
  });

  static const double _maxTextFraction = 0.35;

  /// Between image and text. [FlashcardWidget] sizes the card with it.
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

    final inner = max(0.0, height - 2 * verticalMargin);

    // The text may also use what a full-width image leaves over.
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

    // The image shrinks to leave this band for the text.
    final textBand = max(text.height, inner * minTextFraction);
    final available = max(0.0, inner - textBand - gap);
    final mediaHeight = min(available, fullImageHeight);
    layoutChild(
      _FaceSlot.media,
      BoxConstraints.tightFor(width: width, height: mediaHeight),
    );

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
