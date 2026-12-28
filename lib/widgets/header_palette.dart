import 'package:flutter/material.dart';

/// Colors of the large gradient headers. In dark mode a full gradient of the
/// pastel accents would glare, so it becomes a soft tint over the surface.
class HeaderPalette {
  /// The collapsed bar.
  final Color bar;
  final List<Color> gradient;

  final Color foreground;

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
