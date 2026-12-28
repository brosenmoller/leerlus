import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Moves a title from [expandedLeft] to [collapsedLeft] as its
/// [FlexibleSpaceBar] collapses, so it clears the back button. Set the left
/// [FlexibleSpaceBar.titlePadding] to 0.
class CollapsibleAppBarTitle extends StatelessWidget {
  final Widget child;
  final double expandedLeft;
  final double collapsedLeft;

  const CollapsibleAppBarTitle({
    super.key,
    required this.child,
    this.expandedLeft = 20,
    this.collapsedLeft = 72,
  });

  @override
  Widget build(BuildContext context) {
    final settings =
        context.dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    double leftPad = expandedLeft;
    if (settings != null && settings.maxExtent > settings.minExtent) {
      final t = ((settings.maxExtent - settings.currentExtent) /
              (settings.maxExtent - settings.minExtent))
          .clamp(0.0, 1.0);
      leftPad = ui.lerpDouble(expandedLeft, collapsedLeft, t)!;
    }
    return Padding(
      padding: EdgeInsets.only(left: leftPad),
      child: child,
    );
  }
}
