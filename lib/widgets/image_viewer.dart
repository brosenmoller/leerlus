import 'package:flutter/material.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/occlusion_data.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/widgets/question_image.dart';

/// Opens a question image full screen with pinch and scroll-wheel zoom.
///
/// It is its own route, so the viewer's pan and zoom drags never reach the
/// explanation overlay's swipe detector, and Escape or system back pop it
/// before they would leave the quiz.
Future<void> showImageViewer(
  BuildContext context, {
  required String path,
  OcclusionData? occlusionData,
  bool occlusionRevealed = false,
}) {
  final duration = SettingsService().animationsEnabled
      ? const Duration(milliseconds: 200)
      : Duration.zero;
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black87,
      transitionDuration: duration,
      reverseTransitionDuration: duration,
      pageBuilder: (context, _, _) => _ImageViewer(
        path: path,
        occlusionData: occlusionData,
        occlusionRevealed: occlusionRevealed,
      ),
      transitionsBuilder: (context, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

class _ImageViewer extends StatefulWidget {
  final String path;
  final OcclusionData? occlusionData;
  final bool occlusionRevealed;

  const _ImageViewer({
    required this.path,
    required this.occlusionData,
    required this.occlusionRevealed,
  });

  @override
  State<_ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<_ImageViewer> {
  final TransformationController _transform = TransformationController();

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  // A tap closes the viewer only while unzoomed, so tapping around a zoomed
  // image does not throw the user out of it.
  void _onTap() {
    if (_transform.value.getMaxScaleOnAxis() <= 1.01) {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _onTap,
                child: InteractiveViewer(
                  transformationController: _transform,
                  minScale: 1,
                  maxScale: 5,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: QuestionImage(
                        path: widget.path,
                        maxHeight: double.infinity,
                        maxWidth: double.infinity,
                        occlusionData: widget.occlusionData,
                        occlusionRevealed: widget.occlusionRevealed,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton.filledTonal(
                tooltip: l10n.closeImage,
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
