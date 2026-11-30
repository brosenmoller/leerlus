import 'package:flutter/material.dart';

import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/media_kind.dart';
import 'package:leerlus/models/occlusion_data.dart';
import 'package:leerlus/widgets/image_viewer.dart';
import 'package:leerlus/widgets/media_player_widget.dart';
import 'package:leerlus/widgets/question_image.dart';

/// The smallest a question image is squeezed to before the question text has
/// to give way instead. At this size it shows a zoom badge.
const double kMinQuestionImageHeight = 120;

/// Renders whatever attachment a question resolved to.
///
/// Images go straight through to [QuestionImage], occlusion overlay and all, so
/// that path is entirely unchanged. Audio and video get a player instead: audio
/// starts on its own (a listening drill shouldn't need a tap), video waits for
/// one so it never surprises the user with sound.
///
/// With [zoomable] (the default) tapping an image opens [showImageViewer].
class QuestionMedia extends StatelessWidget {
  final String path;
  final double maxHeight;

  /// Only ever set for images — occlusion is an image-only feature.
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
          return Tooltip(
            message: AppLocalizations.of(context).enlargeImage,
            child: MouseRegion(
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
            ),
          );
        },
      );
    }
    return Center(
      child: MediaPlayerWidget(
        // Keyed on the path so switching questions builds a fresh player
        // instead of reusing one that is still holding the previous clip.
        key: ValueKey(path),
        path: path,
        autoPlay: kind.isAudio,
        maxHeight: maxHeight,
      ),
    );
  }
}

/// Hint on an image squeezed to [kMinQuestionImageHeight] that a tap shows it
/// bigger.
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
