import 'dart:math';

import 'package:flutter/material.dart';

/// A lightning strike drawn in code: a jagged bolt from above the top edge
/// down to [LightningPainter.reach] of the height, with a few forks, a glow
/// and a short screen flash. [progress] runs 0 to 1 over the strike.
class LightningPainter extends CustomPainter {
  final double progress;
  final int seed;

  /// How far down the screen the bolt reaches, as a fraction of the height.
  static const reach = 0.62;

  LightningPainter({required this.progress, required this.seed});

  /// Brightness over time: a strike, a dip, a second flicker, then a fade.
  static double intensity(double t) {
    if (t < 0.06) return t / 0.06;
    if (t < 0.14) return 1 - (t - 0.06) / 0.08 * 0.75;
    if (t < 0.22) return 0.25 + (t - 0.14) / 0.08 * 0.75;
    if (t < 0.32) return 1;
    return max(0, 1 - (t - 0.32) / 0.68);
  }

  /// Midpoint displacement: splits each segment and nudges the middle
  /// sideways, [depth] times, for a natural jagged line.
  static List<Offset> bolt(Offset from, Offset to, Random rnd,
      {int depth = 6, double roughness = 0.22}) {
    var points = [from, to];
    var spread = (to - from).distance * roughness;
    for (var d = 0; d < depth; d++) {
      final next = <Offset>[points.first];
      for (var i = 0; i < points.length - 1; i++) {
        final a = points[i], b = points[i + 1];
        final mid = (a + b) / 2;
        final dir = b - a;
        final normal = Offset(-dir.dy, dir.dx) / max(dir.distance, 0.001);
        next
          ..add(mid + normal * ((rnd.nextDouble() * 2 - 1) * spread))
          ..add(b);
      }
      points = next;
      spread /= 2;
    }
    return points;
  }

  static Path _path(List<Offset> points) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final k = intensity(progress);
    if (k <= 0) return;

    // Flash: the whole screen lights up a little at the strike.
    final flash = progress < 0.35 ? k * 0.22 : 0.0;
    if (flash > 0) {
      canvas.drawRect(Offset.zero & size,
          Paint()..color = const Color(0xFFE8F1FF).withValues(alpha: flash));
    }

    final rnd = Random(seed);
    final startX = size.width * (0.35 + rnd.nextDouble() * 0.3);
    final endX = size.width * (0.4 + rnd.nextDouble() * 0.2);
    final main = bolt(
        Offset(startX, -20), Offset(endX, size.height * reach), rnd);

    final paths = <(Path, double)>[(_path(main), 1)];
    final forks = 2 + rnd.nextInt(3);
    for (var i = 0; i < forks; i++) {
      final at = main[(main.length * (0.2 + rnd.nextDouble() * 0.55)).floor()];
      final side = rnd.nextBool() ? 1 : -1;
      final len = size.height * (0.12 + rnd.nextDouble() * 0.16);
      final angle = pi / 2 + side * (0.35 + rnd.nextDouble() * 0.5);
      final end = at + Offset(cos(angle), sin(angle)) * len;
      paths.add((_path(bolt(at, end, rnd, depth: 4, roughness: 0.3)), 0.5));
    }

    const glowColor = Color(0xFF8AB4FF);
    for (final (path, weight) in paths) {
      canvas
        ..drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 14 * weight
              ..strokeJoin = StrokeJoin.round
              ..color = glowColor.withValues(alpha: 0.45 * k)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10))
        ..drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4.5 * weight
              ..strokeJoin = StrokeJoin.round
              ..color = glowColor.withValues(alpha: k))
        ..drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.8 * weight
              ..strokeJoin = StrokeJoin.round
              ..color = Colors.white.withValues(alpha: k));
    }
  }

  @override
  bool shouldRepaint(LightningPainter old) =>
      old.progress != progress || old.seed != seed;
}
