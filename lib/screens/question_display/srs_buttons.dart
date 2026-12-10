import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/map_border_mode.dart';
import 'package:leerlus/models/question_data.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/services/srs_service.dart';

class SrsButtons extends StatefulWidget {
  final QuestionData question;
  final Function(SrsQuality quality)? onAnswered;
  // When false, keyboard focus is not claimed until this flips to true.
  // Used by FlashcardWidget to defer focus until the card has been flipped.
  final bool autofocus;

  const SrsButtons({
    super.key,
    required this.question,
    this.onAnswered,
    this.autofocus = true,
  });

  @override
  State<SrsButtons> createState() => _SrsButtonsState();
}

class _SrsButtonsState extends State<SrsButtons> {
  final _focusNode = FocusNode();

  static bool get _isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

  void _claimFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void initState() {
    super.initState();
    if (_isDesktop && widget.autofocus) _claimFocus();
  }

  @override
  void didUpdateWidget(SrsButtons oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_isDesktop && widget.autofocus && !oldWidget.autofocus) _claimFocus();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    final qualities = SrsQuality.values; // [again, hard, good, easy]
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.digit1 || key == LogicalKeyboardKey.numpad1) {
      widget.onAnswered?.call(qualities[0]);
    } else if (key == LogicalKeyboardKey.digit2 || key == LogicalKeyboardKey.numpad2) {
      widget.onAnswered?.call(qualities[1]);
    } else if (key == LogicalKeyboardKey.digit3 || key == LogicalKeyboardKey.numpad3) {
      widget.onAnswered?.call(qualities[2]);
    } else if (key == LogicalKeyboardKey.digit4 || key == LogicalKeyboardKey.numpad4) {
      widget.onAnswered?.call(qualities[3]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final qualities = SrsQuality.values;
    final isDesktop = _isDesktop;

    final qualityLabels = {
      SrsQuality.again: l10n.srsAgain,
      SrsQuality.hard: l10n.srsHard,
      SrsQuality.good: l10n.srsGood,
      SrsQuality.easy: l10n.srsEasy,
    };

    Widget content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.srsHowWellKnew,
          style: Theme.of(context).textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Row(
          children: List.generate(qualities.length, (i) {
            final quality = qualities[i];
            final preview = _preview(quality);
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _SrsChip(
                  quality: quality,
                  label: qualityLabels[quality]!,
                  nextReview: _formatDuration(preview.nextReview, l10n),
                  promoted: preview.promoted,
                  keyHint: isDesktop ? '${i + 1}' : null,
                  onTap: () => widget.onAnswered?.call(quality),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 4),
      ],
    );

    if (isDesktop) {
      content = KeyboardListener(
        focusNode: _focusNode,
        onKeyEvent: _handleKey,
        child: content,
      );
    }

    return content;
  }

  /// What answering [quality] would do: the next review, and whether it moves
  /// a map card on to the map without borders (its schedule then restarts,
  /// so the time would read 0m).
  ({DateTime nextReview, bool promoted}) _preview(SrsQuality quality) {
    final srs = SrsService();
    final current = srs.getUserData(widget.question);
    final simulated = current.copy();
    srs.applyAnswer(simulated, quality);
    return (
      nextReview: simulated.nextReview,
      // Only mixed mode restarts the schedule on promotion; never mode moves
      // the stage silently.
      promoted: SettingsService().mapBorderMode == MapBorderMode.mixed &&
          simulated.mapStage > current.mapStage,
    );
  }

  String _formatDuration(DateTime nextReview, AppLocalizations l10n) {
    final diff = nextReview.difference(DateTime.now());
    final minutes = (diff.inSeconds / 60).round();
    if (minutes < 60) return l10n.durationMinutes(minutes);
    final hours = (diff.inMinutes / 60).round();
    if (hours < 24) return l10n.durationHours(hours);
    final days = (diff.inHours / 24).round();
    return l10n.durationDays(days);
  }
}

/// The colour of each SRS grade button. The statistics screen derives its
/// muted grade chips from these, so the hues match.
Color srsQualityColor(SrsQuality quality) => switch (quality) {
      SrsQuality.again => Colors.red.shade400,
      SrsQuality.hard => Colors.orange.shade400,
      SrsQuality.good => Colors.blue.shade500,
      SrsQuality.easy => Colors.green.shade500,
    };

class _SrsChip extends StatelessWidget {
  final SrsQuality quality;
  final String label;
  final String nextReview;
  final String? keyHint;
  final VoidCallback onTap;

  /// The grade moves a map card on to no borders: show that, not the time.
  final bool promoted;

  const _SrsChip({
    required this.quality,
    required this.label,
    required this.nextReview,
    required this.onTap,
    this.keyHint,
    this.promoted = false,
  });

  static const _subStyle = TextStyle(fontSize: 12, color: Colors.white70);
  static const double _iconSize = 14;
  static const double _iconGap = 3;

  /// The border icon with "No borders" beside it when that fits the button,
  /// else the icon alone (the tooltip explains it). Never wraps or overflows.
  Widget _promotedLine(BuildContext context) {
    final text = AppLocalizations.of(context).srsMapNoBorders;
    return LayoutBuilder(builder: (context, constraints) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: _subStyle),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final fits = _iconSize + _iconGap + painter.width <= constraints.maxWidth;
      painter.dispose();
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.border_clear, size: _iconSize, color: Colors.white70),
          if (fits) ...[
            const SizedBox(width: _iconGap),
            Text(text, style: _subStyle, maxLines: 1, softWrap: false),
          ],
        ],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final button = ElevatedButton(
      onPressed: onTap,
      style: ElevatedButton.styleFrom(
        backgroundColor: srsQualityColor(quality),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (keyHint != null)
            Text(
              keyHint!,
              style: const TextStyle(fontSize: 11, color: Colors.white54),
            ),
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          if (promoted)
            _promotedLine(context)
          else
            Text(nextReview, style: _subStyle),
        ],
      ),
    );
    if (!promoted) return button;
    return Tooltip(
      message: AppLocalizations.of(context).srsMapNoBordersTooltip,
      child: button,
    );
  }
}
