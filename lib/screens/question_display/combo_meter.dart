import 'dart:math';

import 'package:flutter/material.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/widgets/effects/effects.dart';

/// The flame and count above the session progress bar. Hidden below
/// [minShown]; pops when the combo grows and shakes away when it breaks.
/// Always takes [height], so the progress bar never moves.
class ComboMeter extends StatefulWidget {
  final int combo;

  static const minShown = 3;
  static const height = 22.0;

  const ComboMeter({super.key, required this.combo});

  @override
  State<ComboMeter> createState() => _ComboMeterState();
}

class _ComboMeterState extends State<ComboMeter> with TickerProviderStateMixin {
  late final AnimationController _pop;
  late final AnimationController _break;

  /// The combo that just broke, shown while [_break] runs.
  int _broken = 0;

  @override
  void initState() {
    super.initState();
    // Not lazily in the field: a meter that never animated would then first
    // create them in dispose(), which throws in debug and cuts the cleanup of
    // the whole question screen short. Its Scaffold stays registered for
    // snackbars, and the next showSnackBar throws.
    _pop = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 380));
    _break = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 650));
  }

  @override
  void didUpdateWidget(ComboMeter old) {
    super.didUpdateWidget(old);
    if (widget.combo > old.combo && widget.combo >= ComboMeter.minShown) {
      _pop.forward(from: 0);
    } else if (widget.combo == 0 && old.combo >= ComboMeter.minShown) {
      _broken = old.combo;
      _break.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    _break.dispose();
    super.dispose();
  }

  Widget _pill(BuildContext context, int combo, Color color) {
    return Semantics(
      label: AppLocalizations.of(context).comboSemantics(combo),
      excludeSemantics: true,
      child: Container(
        height: ComboMeter.height,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(ComboMeter.height / 2),
          border: Border.all(color: color.withValues(alpha: 0.6)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_fire_department_rounded, size: 16, color: color),
            const SizedBox(width: 2),
            Text(
              'x$combo',
              style: TextStyle(
                fontSize: 13,
                height: 1,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final combo = widget.combo;
    Widget child;
    if (combo >= ComboMeter.minShown) {
      final color = comboColor(combo);
      child = AnimatedBuilder(
        animation: _pop,
        builder: (context, child) {
          // Overshoots to 1.35 and settles back.
          final t = _pop.value;
          final scale = _pop.isAnimating ? 1 + 0.35 * sin(pi * t) : 1.0;
          return Transform.scale(scale: scale, child: child);
        },
        child: _pill(context, combo, color),
      );
    } else if (_broken > 0) {
      // Fades to nothing; stays built (invisible) once the shake is done.
      child = AnimatedBuilder(
        animation: _break,
        builder: (context, child) {
          final t = _break.value;
          final dx = sin(t * pi * 8) * 6 * (1 - t);
          return Opacity(
            opacity: (1 - t).clamp(0.0, 1.0),
            child: Transform.translate(offset: Offset(dx, 0), child: child),
          );
        },
        child: _pill(
            context, _broken, Theme.of(context).colorScheme.error),
      );
    } else {
      child = const SizedBox.shrink();
    }
    return SizedBox(height: ComboMeter.height, child: Center(child: child));
  }
}
