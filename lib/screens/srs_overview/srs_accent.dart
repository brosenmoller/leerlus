import 'package:flutter/material.dart';

/// Colors of the red SRS buttons and bars. In dark mode the error color is a
/// glaring pastel, so the error container is used.
({Color background, Color foreground}) srsAccent(ColorScheme scheme) =>
    scheme.brightness == Brightness.light
        ? (background: scheme.error, foreground: scheme.onError)
        : (background: scheme.errorContainer, foreground: scheme.onErrorContainer);
