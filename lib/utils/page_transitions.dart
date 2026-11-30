import 'package:flutter/material.dart';
import 'package:leerlus/services/settings_service.dart';

/// App-wide page transition: the new screen fades in while lifting a few
/// pixels, and the screen below stays put. Replaces the platform default zoom,
/// which covers the whole window and feels heavy on desktop.
///
/// Respects the animations setting: with animations off, pages switch
/// instantly.
class SubtlePageTransitionsBuilder extends PageTransitionsBuilder {
  const SubtlePageTransitionsBuilder();

  /// How far the incoming page travels, in logical pixels. Fixed rather than a
  /// fraction of the screen so it stays small on a large window.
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
