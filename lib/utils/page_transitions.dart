import 'package:flutter/material.dart';
import 'package:leerlus/services/settings_service.dart';

/// The new screen fades in while lifting slightly. Instant with animations off.
class SubtlePageTransitionsBuilder extends PageTransitionsBuilder {
  const SubtlePageTransitionsBuilder();

  /// In logical pixels, so it stays small on a large window.
  static const double _lift = 12;

  static const _duration = Duration(milliseconds: 240);

  @override
  Duration get transitionDuration =>
      SettingsService().animationsEnabled ? _duration : Duration.zero;

  @override
  Duration get reverseTransitionDuration => transitionDuration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );
    return FadeTransition(
      opacity: curved,
      child: AnimatedBuilder(
        animation: curved,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, _lift * (1 - curved.value)),
          child: child,
        ),
        child: child,
      ),
    );
  }
}
