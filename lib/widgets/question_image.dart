import 'package:flutter/material.dart';
import 'package:leerlus/models/occlusion_data.dart';
import 'package:leerlus/widgets/app_image.dart';
import 'package:leerlus/widgets/occluded_image.dart';

/// A question image with an optional occlusion overlay. The overlay needs the
/// image's aspect ratio, to line up without letterboxing.
class QuestionImage extends StatefulWidget {
  final String path;
  final double maxHeight;
  final double maxWidth;

  final OcclusionData? occlusionData;

  final bool occlusionRevealed;

  const QuestionImage({
    super.key,
    required this.path,
    this.maxHeight = 260,
    this.maxWidth = 700,
    this.occlusionData,
    this.occlusionRevealed = false,
  });

  @override
  State<QuestionImage> createState() => _QuestionImageState();
}

class _QuestionImageState extends State<QuestionImage> {
  double? _aspectRatio;

  @override
  void initState() {
    super.initState();
    if (widget.occlusionData != null) {
      resolveImageAspectRatio(widget.path).then((r) {
        if (mounted) setState(() => _aspectRatio = r);
      });
    }
  }

  @override
  void didUpdateWidget(QuestionImage old) {
    super.didUpdateWidget(old);
    if (widget.occlusionData != null && widget.path != old.path) {
      setState(() => _aspectRatio = null);
      resolveImageAspectRatio(widget.path).then((r) {
        if (mounted) setState(() => _aspectRatio = r);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget child;

    if (widget.occlusionData != null && _aspectRatio != null) {
      // The overlay must match the image exactly.
      child = AspectRatio(
        aspectRatio: _aspectRatio!,
        child: OccludedImage(
          imagePath: widget.path,
          occlusionData: widget.occlusionData!,
          revealed: widget.occlusionRevealed,
        ),
      );
    } else {
      // Also used while the aspect ratio is loading.
      child = AppImage(path: widget.path, fit: BoxFit.contain);
    }

    return ConstrainedBox(
      constraints:
          BoxConstraints(maxHeight: widget.maxHeight, maxWidth: widget.maxWidth),
      child: Center(child: child),
    );
  }
}
