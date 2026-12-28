import 'dart:math';

import 'package:flutter/material.dart';
import 'package:leerlus/models/occlusion_data.dart';
import 'package:leerlus/widgets/question_media.dart';

/// Stacks the question text, image and answer widget. The text shrinks before
/// the image drops below [kMinQuestionImageHeight], where it shows a zoom
/// badge.
class QuestionLayout extends StatelessWidget {
  final Widget header;
  final Widget body;

  final String? mediaPath;
  final OcclusionData? occlusionData;
  final bool occlusionRevealed;

  const QuestionLayout({
    super.key,
    required this.header,
    required this.body,
    this.mediaPath,
    this.occlusionData,
    this.occlusionRevealed = false,
  });

  @override
  Widget build(BuildContext context) {
    final path = mediaPath;
    if (path == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [header, const Spacer(), body],
      );
    }

    return CustomMultiChildLayout(
      delegate: _StackedDelegate(),
      children: [
        LayoutId(id: _Slot.header, child: header),
        LayoutId(
          id: _Slot.media,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, _mediaBottomGap),
            child: QuestionMedia(
              path: path,
              maxHeight: double.infinity,
              occlusionData: occlusionData,
              occlusionRevealed: occlusionRevealed,
            ),
          ),
        ),
        LayoutId(id: _Slot.body, child: body),
      ],
    );
  }
}

const double _mediaBottomGap = 16;

enum _Slot { header, media, body }

/// Measures the body first, then the text, and gives the image the rest.
class _StackedDelegate extends MultiChildLayoutDelegate {
  /// Keeps the question readable when the options alone fill the screen.
  static const double _minHeaderHeight = 72;

  @override
  void performLayout(Size size) {
    final width = size.width;
    final height = size.height;

    final body = layoutChild(
      _Slot.body,
      BoxConstraints(minWidth: width, maxWidth: width, maxHeight: height),
    );

    final headerCap = height * 0.4;
    final headerMax = max(
      min(headerCap, _minHeaderHeight),
      min(
        headerCap,
        height - body.height - kMinQuestionImageHeight - _mediaBottomGap,
      ),
    );
    final header = layoutChild(
      _Slot.header,
      BoxConstraints(minWidth: width, maxWidth: width, maxHeight: headerMax),
    );

    final mediaHeight = max(0.0, height - body.height - header.height);
    layoutChild(
      _Slot.media,
      BoxConstraints.tightFor(width: width, height: mediaHeight),
    );

    positionChild(_Slot.header, Offset.zero);
    positionChild(_Slot.media, Offset(0, header.height));
    positionChild(_Slot.body, Offset(0, height - body.height));
  }

  @override
  bool shouldRelayout(_StackedDelegate oldDelegate) => false;
}
