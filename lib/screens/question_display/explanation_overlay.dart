import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/services/settings_service.dart';

/// Wraps a question screen with a "?" tab low on the right edge (above the
/// answer controls, so it does not cover the question) that slides an
/// explanation panel in over everything, the SRS rating panel included.
///
/// The tab rides on the panel's left edge, so it stays visible (and closes the
/// panel again) while the panel is open. Swiping left anywhere opens it and
/// swiping right closes it. The drag listens on the whole screen rather than
/// the right edge because Android's gesture navigation claims edge swipes as
/// "back", which would leave the quiz. Child widgets that drag horizontally
/// still win the gesture arena, since they are hit first. The swipe is touch
/// and stylus only: a mouse drag selects text instead (the tab covers mouse).
class ExplanationOverlay extends StatefulWidget {
  /// Markdown source. Ignored while [enabled] is false.
  final String explanation;

  /// Whether the explanation may be shown yet: false until the question has
  /// been answered (or a flashcard flipped), since it usually gives the answer
  /// away.
  final bool enabled;

  final Widget child;

  const ExplanationOverlay({
    super.key,
    required this.explanation,
    required this.enabled,
    required this.child,
  });

  /// Cap shared with the answer widgets' body content.
  static const double maxPanelWidth = 800;
  static const double tabWidth = 40;
  static const double tabHeight = 56;

  /// Room left below the tab for the tallest bottom control, the SRS rating
  /// panel (about 160 at normal text size).
  static const double tabBottomClearance = 180;

  @override
  State<ExplanationOverlay> createState() => _ExplanationOverlayState();
}

class _ExplanationOverlayState extends State<ExplanationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final FocusNode _panelFocusNode = FocusNode();

  // Focus held before the panel opened (the continue button or the SRS
  // buttons), handed back on close so Enter and the 1-4 keys keep working.
  FocusNode? _focusBeforeOpen;

  double _panelWidth = ExplanationOverlay.maxPanelWidth;

  bool get _isOpen => _controller.value > 0;

  Duration get _duration => SettingsService().animationsEnabled
      ? const Duration(milliseconds: 250)
      : Duration.zero;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _duration);
    _controller.addStatusListener(_onStatusChanged);
  }

  @override
  void didUpdateWidget(ExplanationOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && _isOpen) _controller.value = 0;
  }

  @override
  void dispose() {
    _controller.dispose();
    _panelFocusNode.dispose();
    super.dispose();
  }

  void _onStatusChanged(AnimationStatus status) {
    // Rebuild so PopScope.canPop and the scrim's hit testing follow the
    // open/closed state.
    if (mounted) setState(() {});
    if (status == AnimationStatus.dismissed) _restoreFocus();
  }

  void _open() {
    if (!widget.enabled) return;
    if (!_isOpen) _focusBeforeOpen = FocusManager.instance.primaryFocus;
    _controller.duration = _duration;
    _controller.forward();
    _panelFocusNode.requestFocus();
  }

  void _close() {
    _controller.duration = _duration;
    _controller.reverse();
  }

  void _restoreFocus() {
    final previous = _focusBeforeOpen;
    _focusBeforeOpen = null;
    if (previous != null && previous.context != null) previous.requestFocus();
  }

  void _onDragStart(DragStartDetails details) {
    if (!_isOpen) _focusBeforeOpen = FocusManager.instance.primaryFocus;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    _controller.value -= details.primaryDelta! / _panelWidth;
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.velocity.pixelsPerSecond.dx;
    if (velocity.abs() > 365) {
      velocity < 0 ? _open() : _close();
    } else if (_controller.value >= 0.5) {
      _open();
    } else {
      _close();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    // Leave room for the tab beside the panel so it stays reachable.
    _panelWidth = min(
      screenWidth - ExplanationOverlay.tabWidth,
      ExplanationOverlay.maxPanelWidth,
    );

    // The tab sits low on the right edge, above the answer controls (the
    // continue arrow, the flashcard and SRS buttons, the rating panel), so it
    // does not cover the question. The gap grows with the text size, as those
    // controls do, but never pushes the tab up behind the app bar.
    final padding = MediaQuery.paddingOf(context);
    final screenHeight = MediaQuery.sizeOf(context).height;
    final tabBottom = max(
      0.0,
      min(
        padding.bottom +
            MediaQuery.textScalerOf(context)
                .scale(ExplanationOverlay.tabBottomClearance),
        screenHeight -
            padding.top -
            kToolbarHeight -
            ExplanationOverlay.tabHeight,
      ),
    );

    final dragEnabled = widget.enabled;

    return PopScope(
      // Escape and system back close the panel before they leave the quiz.
      canPop: !_isOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isOpen) _close();
      },
      child: GestureDetector(
        // A mouse's drag slop is smaller than text selection's, so a mouse
        // swipe would beat drag-to-select over the question text.
        supportedDevices: const {
          PointerDeviceKind.touch,
          PointerDeviceKind.stylus,
          PointerDeviceKind.invertedStylus,
        },
        onHorizontalDragStart: dragEnabled ? _onDragStart : null,
        onHorizontalDragUpdate: dragEnabled ? _onDragUpdate : null,
        onHorizontalDragEnd: dragEnabled ? _onDragEnd : null,
        child: Stack(
          children: [
            widget.child,
            if (widget.enabled)
              AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final t = Curves.easeOut.transform(_controller.value);
                  final panelOffset = _panelWidth * (1 - t);
                  return Stack(
                    children: [
                      // Scrim: dims the question and closes on tap.
                      Positioned.fill(
                        child: IgnorePointer(
                          ignoring: !_isOpen,
                          child: GestureDetector(
                            onTap: _close,
                            child: ColoredBox(
                              color: Colors.black.withValues(alpha: 0.4 * t),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 0,
                        bottom: 0,
                        right: -panelOffset,
                        width: _panelWidth + ExplanationOverlay.tabWidth,
                        child: Row(
                          children: [
                            Padding(
                              padding: EdgeInsets.only(bottom: tabBottom),
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: _ExplanationTab(
                                  tooltip: _isOpen
                                      ? l10n.closeExplanation
                                      : l10n.showExplanation,
                                  onPressed: _isOpen ? _close : _open,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Visibility(
                                visible: _isOpen,
                                maintainState: true,
                                child: Focus(
                                  focusNode: _panelFocusNode,
                                  child: _ExplanationPanel(
                                    explanation: widget.explanation,
                                    onClose: _close,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _ExplanationTab extends StatelessWidget {
  final String tooltip;
  final VoidCallback onPressed;

  const _ExplanationTab({required this.tooltip, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      // Slides in from the edge once the explanation becomes available.
      tween: Tween(begin: 1, end: 0),
      duration: SettingsService().animationsEnabled
          ? const Duration(milliseconds: 300)
          : Duration.zero,
      curve: Curves.easeOut,
      builder: (context, v, child) => Transform.translate(
        offset: Offset(v * ExplanationOverlay.tabWidth, 0),
        child: child,
      ),
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: cs.primaryContainer,
          elevation: 3,
          borderRadius: const BorderRadius.horizontal(left: Radius.circular(14)),
          child: InkWell(
            onTap: onPressed,
            borderRadius:
                const BorderRadius.horizontal(left: Radius.circular(14)),
            child: SizedBox(
              width: ExplanationOverlay.tabWidth,
              height: ExplanationOverlay.tabHeight,
              child: Icon(Icons.question_mark, color: cs.onPrimaryContainer),
            ),
          ),
        ),
      ),
    );
  }
}

class _ExplanationPanel extends StatelessWidget {
  final String explanation;
  final VoidCallback onClose;

  const _ExplanationPanel({required this.explanation, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final styleSheet = MarkdownStyleSheet.fromTheme(theme).copyWith(
      p: theme.textTheme.bodyLarge,
      listBullet: theme.textTheme.bodyLarge,
    );

    return Material(
      elevation: 8,
      color: theme.colorScheme.surface,
      child: SafeArea(
        left: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.explanationTitle,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.closeExplanation,
                    icon: const Icon(Icons.close),
                    onPressed: onClose,
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: SelectionArea(
                child: Markdown(
                  data: explanation,
                  styleSheet: styleSheet,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
