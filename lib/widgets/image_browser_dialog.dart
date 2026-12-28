import 'package:flutter/material.dart';

import 'package:leerlus/models/media_kind.dart';
import 'package:leerlus/widgets/media_browser_dialog.dart';

/// [MediaBrowserDialog] for slots that only take images: folder and quiz
/// covers, and the imageClick picture.
class ImageBrowserDialog {
  const ImageBrowserDialog._();

  static Future<String?> show(BuildContext context) =>
      MediaBrowserDialog.show(context, MediaKind.image);
}
