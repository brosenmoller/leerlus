import 'package:flutter/material.dart';

/// Fill and content color of the red spaced repetition buttons and bars.
/// Light uses the solid error color. In dark that is a bright pastel that
/// glares against the grey surfaces, so the muted error container is used.
({Color background, Color foreground}) srsAccent(ColorScheme scheme) =>
    scheme.brightness == Brightness.light
        ? (background: scheme.error, foreground: scheme.onError)
        : (background: scheme.errorContainer, foreground: scheme.onErrorContainer);
