import 'dart:math';
import 'package:flutter/material.dart';

/// Text that shrinks to fit the available height, and scrolls once it reaches
/// [minFontSize].
///
/// With [expand] it is centered and fills the height; without, it takes only
/// the height it needs.
class AutoScaleText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final TextAlign textAlign;
  final bool expand;

  static const double minFontSize = 16;

  const AutoScaleText({
    super.key,
    required this.text,
    this.style,
    this.textAlign = TextAlign.center,
    this.expand = true,
  });

  @override
  Widget build(BuildContext context) {
    final baseStyle = style ?? const TextStyle();
    final baseFontSize = baseStyle.fontSize ?? 14;

    return LayoutBuilder(
      builder: (context, constraints) {
        double measuredHeight(double size) {
          final tp = TextPainter(
            text: TextSpan(
              text: text,
              style: baseStyle.copyWith(fontSize: size),
            ),
            textDirection: TextDirection.ltr,
            textAlign: textAlign,
          )..layout(maxWidth: constraints.maxWidth);
          return tp.height;
        }

        double fontSize = baseFontSize;
        while (fontSize > minFontSize &&
            measuredHeight(fontSize) > constraints.maxHeight) {
          fontSize = max(minFontSize, fontSize - 1);
        }

        final textWidget = Text(
          text,
          style: baseStyle.copyWith(fontSize: fontSize),
          textAlign: textAlign,
        );

        // The scrollbar is always visible, to show that the text continues.
        if (measuredHeight(fontSize) > constraints.maxHeight) {
          return _ScrollableText(child: textWidget);
        }
        return expand ? Center(child: textWidget) : textWidget;
      },
    );
  }
}

/// [Scrollbar.thumbVisibility] requires an attached [ScrollController].
class _ScrollableText extends StatefulWidget {
  final Widget child;

  const _ScrollableText({required this.child});

  @override
  State<_ScrollableText> createState() => _ScrollableTextState();
}

class _ScrollableTextState extends State<_ScrollableText> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      controller: _controller,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _controller,
        // Keeps the text clear of the scrollbar.
        child: Padding(
          padding: const EdgeInsets.only(right: 8),
          child: widget.child,
        ),
      ),
    );
  }
}
