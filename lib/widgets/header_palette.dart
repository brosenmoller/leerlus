import 'package:flutter/material.dart';

/// Colors of the big gradient headers (home, browse, SRS, favorites).
///
/// Light keeps the full accent gradient. In dark the accents are light pastel
/// tones, and a full gradient of them glares against the grey surfaces, so the
/// header becomes a soft tint of the same hues over the surface, with the
/// normal text color on top.
class HeaderPalette {
  /// Background of the pinned (collapsed) bar.
  final Color bar;
  final List<Color> gradient;

  /// Title, icons and breadcrumbs.
  final Color foreground;

  /// The large faded icon in the corner.
  final Color watermark;

  const HeaderPalette._(
    this.bar,
    this.gradient,
    this.foreground,
    this.watermark,
  );

  factory HeaderPalette.of(
    ColorScheme scheme, {
    required Color start,
    required Color end,
    required Color onStart,
  }) {
    if (scheme.brightness == Brightness.light) {
      return HeaderPalette._(
        start,
        [start, end],
        onStart,
        onStart.withValues(alpha: 0.12),
      );
    }
    final base = scheme.surfaceContainer;
    final from = Color.alphaBlend(start.withValues(alpha: 0.20), base);
    final to = Color.alphaBlend(end.withValues(alpha: 0.10), base);
    return HeaderPalette._(
      from,
      [from, to],
      scheme.onSurface,
      start.withValues(alpha: 0.16),
    );
  }

  BoxDecoration get decoration => BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: gradient,
    ),
  );
}
