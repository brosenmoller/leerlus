import 'dart:math';

import 'package:flutter/material.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/effects_level.dart';
import 'package:leerlus/models/session_tracker.dart';
import 'package:leerlus/widgets/effects/effects.dart';
import 'package:leerlus/widgets/effects/lightning_overlay.dart';

/// The lightning strike and the encouraging messages of a session, drawn
/// over the question screen. It lives in the session screen rather than the
/// question screen, so an effect keeps playing when a flashcard moves on to
/// the next question at once. Never takes a tap.
class SessionEffectsLayer extends StatefulWidget {
  final Widget child;

  const SessionEffectsLayer({super.key, required this.child});

  @override
  SessionEffectsLayerState createState() => SessionEffectsLayerState();
}

class SessionEffectsLayerState extends State<SessionEffectsLayer>
    with TickerProviderStateMixin {
  static const _bannerDuration = Duration(milliseconds: 1900);

  late final AnimationController _lightning = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 700));
  late final AnimationController _banner =
      AnimationController(vsync: this, duration: _bannerDuration);

  final _random = Random();
  int _lightningSeed = 0;
  String? _message;
  Color? _messageColor;

  /// The last variant shown per kind, so a message never repeats right away.
  final Map<EncouragementKind, int> _lastVariant = {};

  @override
  void dispose() {
    _lightning.dispose();
    _banner.dispose();
    super.dispose();
  }

  /// Plays what [feedback] earned at the current effects level.
  void celebrate(AnswerFeedback feedback) {
    if (!mounted) return;
    final level = effectsLevelOf(context);
    if (level != EffectsLevel.full) return;
    if (feedback.lightning) {
      _lightningSeed = _random.nextInt(1 << 30);
      _lightning.forward(from: 0);
      effectsHaptic(level, strong: true);
    }
    final kind = feedback.encouragement;
    if (kind != null) {
      setState(() {
        _message = _pickMessage(kind, feedback);
        _messageColor =
            kind == EncouragementKind.combo ? comboColor(feedback.combo) : null;
      });
      _banner.forward(from: 0);
      if (!feedback.lightning) effectsHaptic(level);
    }
  }

  String _pickMessage(EncouragementKind kind, AnswerFeedback feedback) {
    final combo = feedback.combo;
    final l10n = AppLocalizations.of(context);
    final List<String> variants = switch (kind) {
      EncouragementKind.combo => [
          l10n.encourageCombo1(combo),
          l10n.encourageCombo2(combo),
          l10n.encourageCombo3(combo),
          l10n.encourageCombo4(combo),
        ],
      EncouragementKind.comeback => [
          l10n.encourageComeback1,
          l10n.encourageComeback2,
          l10n.encourageComeback3,
        ],
      EncouragementKind.halfway => [
          l10n.encourageHalfway1,
          l10n.encourageHalfway2,
        ],
      EncouragementKind.steady => [
          l10n.encourageSteady1(feedback.answered),
          l10n.encourageSteady2(feedback.answered),
        ],
      EncouragementKind.oneMore => [
          l10n.encourageOneMore1,
          l10n.encourageOneMore2,
        ],
    };
    var i = _random.nextInt(variants.length);
    if (variants.length > 1 && i == _lastVariant[kind]) {
      i = (i + 1) % variants.length;
    }
    _lastVariant[kind] = i;
    return variants[i];
  }

  Widget _buildBanner(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = _messageColor ?? scheme.primary;
    return AnimatedBuilder(
      animation: _banner,
      builder: (context, child) {
        final t = _banner.value;
        if (t == 0 || t == 1) return const SizedBox.shrink();
        // In over the first 15%, out over the last 20%.
        final inT = Curves.easeOutBack.transform((t / 0.15).clamp(0.0, 1.0));
        final outT = ((t - 0.8) / 0.2).clamp(0.0, 1.0);
        return Opacity(
          opacity: (1 - outT) * inT.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, -24 * (1 - inT) - 12 * outT),
            child: child,
          ),
        );
      },
      child: Material(
        elevation: 3,
        color: scheme.surfaceContainerHighest,
        shape: StadiumBorder(side: BorderSide(color: accent, width: 1.5)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _messageColor != null
                    ? Icons.local_fire_department_rounded
                    : Icons.auto_awesome_rounded,
                color: accent,
                size: 20,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _message ?? '',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold, color: scheme.onSurface),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top + kToolbarHeight + 12;
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _lightning,
              builder: (context, _) => _lightning.isAnimating
                  ? CustomPaint(
                      painter: LightningPainter(
                          progress: _lightning.value, seed: _lightningSeed),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
        Positioned(
          top: top,
          left: 16,
          right: 16,
          child: IgnorePointer(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: _buildBanner(context),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
