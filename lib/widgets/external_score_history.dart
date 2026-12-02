import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/services/external_score_service.dart';

/// Recent rounds of an external quiz: a sparkline of the score share, with
/// the latest rounds listed below it as text.
class ExternalScoreHistory extends StatelessWidget {
  final String questionId;

  /// Share of a round that counts as well remembered, drawn as a guide line.
  final double? target;

  /// How many rounds the chart and list show at most.
  static const int maxRounds = 20;
  static const int listedRounds = 3;

  const ExternalScoreHistory({
    super.key,
    required this.questionId,
    this.target,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final all = ExternalScoreService().entriesFor(questionId);
    final rounds =
        all.length > maxRounds ? all.sublist(all.length - maxRounds) : all;
    final dateFormat =
        DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.externalHistoryTitle, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        if (rounds.isEmpty)
          Text(l10n.externalHistoryEmpty,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: cs.onSurfaceVariant))
        else ...[
          if (rounds.length >= 2)
            Semantics(
              label: l10n.externalHistoryChart(rounds.length),
              child: SizedBox(
                height: 64,
                width: double.infinity,
                child: CustomPaint(
                  painter: _SparklinePainter(
                    values: [for (final r in rounds) r.fraction],
                    target: target,
                    line: cs.primary,
                    surface: cs.surface,
                    guide: cs.outlineVariant,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          for (final r in rounds.reversed.take(listedRounds))
            Text(
              l10n.externalHistoryEntry(
                dateFormat.format(r.playedAt.toLocal()),
                r.correct,
                r.total,
                (r.fraction * 100).round(),
              ),
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: cs.onSurfaceVariant),
            ),
        ],
      ],
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> values;
  final double? target;
  final Color line;
  final Color surface;
  final Color guide;

  _SparklinePainter({
    required this.values,
    required this.target,
    required this.line,
    required this.surface,
    required this.guide,
  });

  static const double _markerRadius = 4;

  @override
  void paint(Canvas canvas, Size size) {
    // Inset so markers at 0% / 100% and at the ends are not clipped.
    const inset = _markerRadius + 2;
    final h = size.height - inset * 2;
    final w = size.width - inset * 2;
    double y(double v) => inset + h * (1 - v.clamp(0.0, 1.0));
    double x(int i) =>
        values.length == 1 ? size.width / 2 : inset + w * i / (values.length - 1);

    if (target != null) {
      final guidePaint = Paint()
        ..color = guide
        ..strokeWidth = 1;
      final gy = y(target!);
      for (double gx = 0; gx < size.width; gx += 6) {
        canvas.drawLine(Offset(gx, gy), Offset(gx + 3, gy), guidePaint);
      }
    }

    final path = Path();
    for (int i = 0; i < values.length; i++) {
      final p = Offset(x(i), y(values[i]));
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );

    final ring = Paint()..color = surface;
    final dot = Paint()..color = line;
    for (int i = 0; i < values.length; i++) {
      final p = Offset(x(i), y(values[i]));
      canvas.drawCircle(p, _markerRadius + 2, ring);
      canvas.drawCircle(p, _markerRadius, dot);
    }
  }

  @override
  bool shouldRepaint(_SparklinePainter old) =>
      old.values != values ||
      old.target != target ||
      old.line != line ||
      old.surface != surface ||
      old.guide != guide;
}
