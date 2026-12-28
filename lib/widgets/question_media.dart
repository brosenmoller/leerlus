import 'package:flutter/material.dart';

import 'package:leerlus/models/media_kind.dart';
import 'package:leerlus/models/occlusion_data.dart';
import 'package:leerlus/widgets/image_viewer.dart';
import 'package:leerlus/widgets/media_player_widget.dart';
import 'package:leerlus/widgets/question_image.dart';

/// Below this the question text shrinks instead. At this size the image shows a
/// zoom badge.
const double kMinQuestionImageHeight = 120;

/// A question's attachment: an image, or a player. Audio starts by itself,
/// video waits for a tap. With [zoomable], tapping an image opens
/// [showImageViewer].
class QuestionMedia extends StatelessWidget {
  final String path;
  final double maxHeight;

  /// Images only.
  final OcclusionData? occlusionData;
  final bool occlusionRevealed;
  final bool zoomable;

  const QuestionMedia({
    super.key,
    required this.path,
    this.maxHeight = 260,
    this.occlusionData,
    this.occlusionRevealed = false,
    this.zoomable = true,
  });

  @override
  Widget build(BuildContext context) {
    final kind = mediaKindOf(path);
    if (kind.isImage) {
      final image = QuestionImage(
        path: path,
        maxHeight: maxHeight,
        occlusionData: occlusionData,
        occlusionRevealed: occlusionRevealed,
      );
      if (!zoomable) return image;
      return LayoutBuilder(
        builder: (context, constraints) {
          final atFloor = constraints.maxHeight <= kMinQuestionImageHeight + 1;
          return MouseRegion(
            cursor: SystemMouseCursors.zoomIn,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => showImageViewer(
                context,
                path: path,
                occlusionData: occlusionData,
                occlusionRevealed: occlusionRevealed,
              ),
              child: Stack(
                alignment: AlignmentDirectional.bottomCenter,
                children: [image, if (atFloor) const _ZoomBadge()],
              ),
            ),
          );
        },
      );
    }
    return Center(
      child: MediaPlayerWidget(
        // Keyed on the path, so another question gets a fresh player.
        key: ValueKey(path),
        path: path,
        autoPlay: kind.isAudio,
        maxHeight: maxHeight,
      ),
    );
  }
}

/// Shown on an image squeezed to [kMinQuestionImageHeight].
class _ZoomBadge extends StatelessWidget {
  const _ZoomBadge();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: cs.secondaryContainer.withValues(alpha: 0.9),
        shape: const StadiumBorder(),
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: Icon(Icons.zoom_in, size: 20, color: cs.onSecondaryContainer),
        ),
      ),
    );
  }
}
