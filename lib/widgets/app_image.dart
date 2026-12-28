import 'dart:async';
import 'package:flutter/material.dart';
import 'package:leerlus/utils/image_storage.dart';

Future<double> resolveImageAspectRatio(String path) {
  final completer = Completer<double>();
  listenImageAspectRatio(path, (ratio) => completer.complete(ratio));
  return completer.future;
}

/// Calls [onRatio] once with the image's aspect ratio (16:9 if it cannot be
/// loaded). Synchronous for a cached image, so `initState` can have the ratio
/// before the first frame.
void listenImageAspectRatio(String path, void Function(double ratio) onRatio) {
  final stream = imageProviderFor(path).resolve(ImageConfiguration.empty);
  late ImageStreamListener listener;
  var done = false;
  void finish(double ratio) {
    if (done) return;
    done = true;
    stream.removeListener(listener);
    onRatio(ratio);
  }

  listener = ImageStreamListener((info, _) {
    final ratio = info.image.width / info.image.height;
    info.dispose();
    finish(ratio);
  }, onError: (_, _) => finish(16 / 9));
  stream.addListener(listener);
}

class AppImage extends StatelessWidget {
  final String? path;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Widget Function(BuildContext, Object, StackTrace?)? errorBuilder;

  const AppImage({
    super.key,
    required this.path,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.errorBuilder,
  });

  @override
  Widget build(BuildContext context) {
    if (path == null) return const SizedBox.shrink();

    final fallback = errorBuilder ??
            (_, _, _) => const Icon(Icons.broken_image);

    // Shares its cache key with evictImageCache.
    return Image(
      image: imageProviderFor(path!),
      fit: fit,
      width: width,
      height: height,
      errorBuilder: fallback,
    );
  }
}