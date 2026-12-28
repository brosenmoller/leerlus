import 'package:flutter/material.dart';
import 'package:leerlus/utils/page_transitions.dart';

const _seed = Colors.blue;

PageTransitionsTheme _pageTransitions() => PageTransitionsTheme(builders: {
      for (final platform in TargetPlatform.values)
        platform: const SubtlePageTransitionsBuilder(),
      // Keeps the system back-swipe peek; the subtle fade covers the rest.
      TargetPlatform.android: const PredictiveBackPageTransitionsBuilder(),
    });

/// The original look of the app.
ThemeData buildLightTheme() => ThemeData(
      colorSchemeSeed: _seed,
      useMaterial3: true,
      pageTransitionsTheme: _pageTransitions(),
    );

/// The light theme for widgets that stay light in dark mode, such as the map
/// (its online tiles are always light) and what sits on top of it.
final ThemeData mapLightTheme = buildLightTheme();

/// Dark theme on soft greys. Material 3's default dark surface (about
/// #111318) is close to black and harsh to read on, so the whole surface
/// family is lifted a few tones while keeping its steps between levels.
ThemeData buildDarkTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: _seed,
    brightness: Brightness.dark,
  ).copyWith(
    surface: const Color(0xFF1E2127),
    surfaceDim: const Color(0xFF1E2127),
    surfaceBright: const Color(0xFF41454D),
    surfaceContainerLowest: const Color(0xFF191C21),
    surfaceContainerLow: const Color(0xFF22252B),
    surfaceContainer: const Color(0xFF262A30),
    surfaceContainerHigh: const Color(0xFF2D3037),
    surfaceContainerHighest: const Color(0xFF353840),
    // The default dark error container (#93000A) is far more saturated than
    // the seeded containers beside it; this sits at their strength.
    errorContainer: const Color(0xFF5C3232),
    onErrorContainer: const Color(0xFFFFDAD6),
  );
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    pageTransitionsTheme: _pageTransitions(),
    // Material 3 inverts snackbars, which makes them near white here. A lifted
    // grey still stands out from the page without glaring.
    snackBarTheme: SnackBarThemeData(
      backgroundColor: scheme.surfaceBright,
      contentTextStyle: TextStyle(color: scheme.onSurface, fontSize: 14),
      actionTextColor: scheme.primary,
      closeIconColor: scheme.onSurfaceVariant,
    ),
  );
}
