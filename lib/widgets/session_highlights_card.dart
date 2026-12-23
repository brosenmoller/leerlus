import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/effects_level.dart';
import 'package:leerlus/models/session_tracker.dart';
import 'package:leerlus/services/statistics_service.dart';
import 'package:leerlus/utils/session_highlights.dart';
import 'package:leerlus/widgets/effects/effects.dart';

/// Records the session's best combo and gathers what the end screen shows.
/// Call once, when the session is complete.
Future<SessionSummary> finishSessionSummary(SessionTracker tracker) async {
  final stats = StatisticsService();
  final bestBefore = stats.getBestCombo();
  final newBest = await stats.recordCombo(tracker.bestCombo);
  final recent =
      stats.totalsSince(DateTime.now().subtract(const Duration(days: 30)));
  return SessionSummary.fromTracker(
    tracker,
    newBestCombo: newBest,
    bestComboEver: max(bestBefore, tracker.bestCombo),
    allTimeAnswered: stats.getTotalAnswered(),
    // This session's answers are already in the daily counts; compare with
    // what came before it.
    recent: (
      answered: max(0, recent.answered - tracker.answered),
      correct: max(0, recent.correct - tracker.correct),
    ),
  );
}

/// The achievement chips and one fun fact of a finished session. Empty below
/// [EffectsLevel.lively]; at [EffectsLevel.full] the chips pop in one by one.
class SessionHighlightsCard extends StatefulWidget {
  final SessionSummary summary;

  const SessionHighlightsCard({super.key, required this.summary});

  @override
  State<SessionHighlightsCard> createState() => _SessionHighlightsCardState();
}

class _SessionHighlightsCardState extends State<SessionHighlightsCard> {
  // Picked once, so a rebuild does not swap the fact.
  late final FunFact? _fact = pickFunFact(widget.summary);

  (IconData, String) _chip(Highlight h, AppLocalizations l10n) =>
      switch (h.kind) {
        HighlightKind.perfect => (Icons.verified_rounded, l10n.highlightPerfect),
        HighlightKind.newBestCombo => (
            Icons.emoji_events_rounded,
            l10n.highlightNewBestCombo(h.value)
          ),
        HighlightKind.combo => (
            Icons.local_fire_department_rounded,
            l10n.highlightCombo(h.value)
          ),
        HighlightKind.newLearned => (
            Icons.lightbulb_rounded,
            l10n.highlightNewLearned(h.value)
          ),
        HighlightKind.promoted => (
            Icons.trending_up_rounded,
            l10n.highlightPromoted(h.value)
          ),
        HighlightKind.restingLong => (
            Icons.bedtime_rounded,
            l10n.highlightRestingLong(h.value)
          ),
        HighlightKind.comeback => (Icons.replay_rounded, l10n.highlightComeback),
        HighlightKind.speedy => (Icons.bolt_rounded, l10n.highlightSpeedy),
        HighlightKind.marathon => (
            Icons.directions_run_rounded,
            l10n.highlightMarathon(h.value)
          ),
      };

  String _factText(FunFact f, AppLocalizations l10n, String locale) =>
      switch (f.kind) {
        FunFactKind.fastestAnswer => l10n.funFactFastest(
            NumberFormat('0.0', locale).format(f.value / 1000)),
        FunFactKind.allTimeAnswers =>
          l10n.funFactAllTime(NumberFormat.decimalPattern(locale).format(f.value)),
        FunFactKind.aboveAverage => l10n.funFactAboveAverage(f.value, f.other),
        FunFactKind.studyTime => l10n.funFactStudyTime(f.value),
        FunFactKind.bestComboEver => l10n.funFactBestComboEver(f.other, f.value),
      };

  @override
  Widget build(BuildContext context) {
    final level = effectsLevelOf(context);
    if (!level.atLeast(EffectsLevel.lively)) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final highlights = sessionHighlights(widget.summary);
    final fact = _fact;
    if (highlights.isEmpty && fact == null) return const SizedBox.shrink();
    final locale = Localizations.localeOf(context).toString();
    final pop = level == EffectsLevel.full;

    return Card(
      elevation: 0,
      color: scheme.surfaceContainerHigh,
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (highlights.isNotEmpty) ...[
              Text(l10n.sessionHighlightsTitle,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (i, h) in highlights.indexed)
                    _PopIn(
                      enabled: pop,
                      delay: Duration(milliseconds: 250 + 140 * i),
                      child: _HighlightChip(
                        icon: _chip(h, l10n).$1,
                        label: _chip(h, l10n).$2,
                        color: h.kind == HighlightKind.combo ||
                                h.kind == HighlightKind.newBestCombo
                            ? comboColor(h.value)
                            : scheme.primary,
                      ),
                    ),
                ],
              ),
            ],
            if (fact != null) ...[
              if (highlights.isNotEmpty) const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.auto_awesome_rounded,
                      size: 18, color: scheme.tertiary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _factText(fact, l10n, locale),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HighlightChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _HighlightChip(
      {required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(label,
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface)),
          ),
        ],
      ),
    );
  }
}

/// Scales its child in after [delay]; shows it as is when not [enabled].
class _PopIn extends StatelessWidget {
  final bool enabled;
  final Duration delay;
  final Widget child;

  const _PopIn(
      {required this.enabled, required this.delay, required this.child});

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    const pop = Duration(milliseconds: 420);
    final total = delay + pop;
    final start = delay.inMilliseconds / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      builder: (context, t, child) {
        final local = ((t - start) / (1 - start)).clamp(0.0, 1.0);
        return Opacity(
          opacity: local,
          child: Transform.scale(
              scale: Curves.easeOutBack.transform(local), child: child),
        );
      },
      child: child,
    );
  }
}

/// A full-screen confetti burst for a perfect session or a new best combo, at
/// [EffectsLevel.full] only. Put it on top of the end screen's Stack.
class SessionCelebration extends StatefulWidget {
  final SessionSummary? summary;

  const SessionCelebration({super.key, required this.summary});

  static bool worthCelebrating(SessionSummary? s) =>
      s != null &&
      (s.perfect || (s.newBestCombo && s.bestCombo >= comboHighlightMin));

  @override
  State<SessionCelebration> createState() => _SessionCelebrationState();
}

class _SessionCelebrationState extends State<SessionCelebration> {
  final _controller = ConfettiController(duration: const Duration(seconds: 2));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final level = effectsLevelOf(context);
    if (level == EffectsLevel.full &&
        SessionCelebration.worthCelebrating(widget.summary)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _controller.play();
        effectsHaptic(level);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: IgnorePointer(
        child: ConfettiWidget(
          confettiController: _controller,
          blastDirectionality: BlastDirectionality.explosive,
          shouldLoop: false,
          numberOfParticles: 30,
          maxBlastForce: 30,
          minBlastForce: 12,
          gravity: 0.25,
          colors: const [
            Colors.green,
            Colors.blue,
            Colors.pink,
            Colors.orange,
            Colors.amber,
            Colors.purple,
          ],
        ),
      ),
    );
  }
}

/// A number that counts up from 0 at [EffectsLevel.full], else shows as is.
class CountUpText extends StatelessWidget {
  final int value;
  final String Function(int) format;
  final TextStyle? style;
  final TextAlign? textAlign;

  const CountUpText({
    super.key,
    required this.value,
    required this.format,
    this.style,
    this.textAlign,
  });

  @override
  Widget build(BuildContext context) {
    if (effectsLevelOf(context) != EffectsLevel.full) {
      return Text(format(value), style: style, textAlign: textAlign);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: Duration(milliseconds: 500 + min(value, 50) * 20),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) =>
          Text(format(v.round()), style: style, textAlign: textAlign),
    );
  }
}
