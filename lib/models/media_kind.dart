import 'package:path/path.dart' as p;

/// Derived from the file extension, so audio and video need no extra column or
/// sync field. The `image*` columns hold every kind of attachment.
enum MediaKind {
  image,
  audio,
  video;

  bool get isImage => this == MediaKind.image;
  bool get isAudio => this == MediaKind.audio;
  bool get isVideo => this == MediaKind.video;
}

const imageExtensions = <String>{
  '.png', '.jpg', '.jpeg', '.webp', '.gif', '.bmp',
};

const audioExtensions = <String>{
  '.mp3', '.m4a', '.aac', '.wav', '.ogg', '.oga', '.opus', '.flac', '.wma',
};

const videoExtensions = <String>{
  '.mp4', '.mov', '.webm', '.mkv', '.avi', '.m4v', '.wmv', '.mpeg', '.mpg',
};

/// Unknown extensions count as [MediaKind.image].
MediaKind mediaKindOf(String path) {
  final ext = p.extension(path).toLowerCase();
  if (audioExtensions.contains(ext)) return MediaKind.audio;
  if (videoExtensions.contains(ext)) return MediaKind.video;
  return MediaKind.image;
}

Set<String> extensionsFor(MediaKind kind) => switch (kind) {
      MediaKind.image => imageExtensions,
      MediaKind.audio => audioExtensions,
      MediaKind.video => videoExtensions,
    };

Set<String> get allMediaExtensions =>
    {...imageExtensions, ...audioExtensions, ...videoExtensions};

/// Whether [path] has an attachable extension.
bool isMediaPath(String path) =>
    allMediaExtensions.contains(p.extension(path).toLowerCase());
