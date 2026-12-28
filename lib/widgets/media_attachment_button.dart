import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/media_kind.dart';
import 'package:leerlus/utils/image_storage.dart';
import 'package:leerlus/widgets/media_browser_dialog.dart';
import 'package:leerlus/widgets/media_preview.dart';

enum MediaSource {
  newFile,

  existing,
}

/// Warns before attaching a large file, which slows down sync and bloats `.lus`
/// exports.
Future<bool> confirmIfLargeMedia(BuildContext context, String path) async {
  final size = await mediaFileSize(path);
  if (size == null || size <= largeMediaWarningBytes) return true;
  if (!context.mounted) return false;

  final l10n = AppLocalizations.of(context);
  final mb = (size / (1024 * 1024)).toStringAsFixed(1);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.attachmentsLargeFileTitle),
      content: Text(l10n.attachmentsLargeFileContent(p.basename(path), mb)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(l10n.attachmentsAttachAnyway),
        ),
      ],
    ),
  );
  return ok == true;
}



/// The clip button: a cascading menu for attaching images, audio and video.
///
/// Below [_cascadeMinWidth] a submenu would cover its parent, so the same tree
/// is shown as a drill-down bottom sheet.
///
/// With [multi], new files are appended and a "Manage attachments" submenu
/// lists the current ones. Without it, a filled slot offers replace, view and
/// remove.
class MediaAttachmentButton extends StatelessWidget {
  /// Holds at most one item without [multi].
  final List<String> attachments;

  final bool multi;

  /// Other kinds are not offered.
  final Set<MediaKind> allowedKinds;

  /// The parent decides whether to append or replace.
  final Future<void> Function(MediaKind kind, String path) onAttach;

  final void Function(String path) onRemove;

  const MediaAttachmentButton({
    super.key,
    required this.attachments,
    required this.onAttach,
    required this.onRemove,
    this.multi = true,
    this.allowedKinds = const {
      MediaKind.image,
      MediaKind.audio,
      MediaKind.video,
    },
  });

  // ── Picking ────────────────────────────────────────────────────────────────

  static const _pickerTypes = {
    MediaKind.image: FileType.image,
    MediaKind.audio: FileType.audio,
    MediaKind.video: FileType.video,
  };

  Future<void> _pick(
      BuildContext context, MediaKind kind, MediaSource source) async {
    String? path;

    if (source == MediaSource.existing) {
      path = await MediaBrowserDialog.show(context, kind);
      if (path == null) return;
    } else {
      final result =
          await FilePicker.platform.pickFiles(type: _pickerTypes[kind]!);
      path = result?.files.single.path;
      if (path == null) return;
      if (!context.mounted) return;
      if (!await confirmIfLargeMedia(context, path)) return;
    }

    // The image cache is keyed on the path alone, and the file may have
    // changed.
    await evictImageCache(path);
    await onAttach(kind, path);
  }

  // ── Labels ─────────────────────────────────────────────────────────────────

  String _kindLabel(AppLocalizations l10n, MediaKind kind) {
    final replacing = !multi && attachments.isNotEmpty;
    return switch (kind) {
      MediaKind.image =>
        replacing ? l10n.attachmentsReplaceImage : l10n.attachmentsAddImage,
      MediaKind.audio =>
        replacing ? l10n.attachmentsReplaceAudio : l10n.attachmentsAddAudio,
      MediaKind.video =>
        replacing ? l10n.attachmentsReplaceVideo : l10n.attachmentsAddVideo,
    };
  }

  (String, String) _sourceLabels(AppLocalizations l10n, MediaKind kind) =>
      switch (kind) {
        MediaKind.image => (
            l10n.attachmentsNewImage,
            l10n.attachmentsExistingImage
          ),
        MediaKind.audio => (
            l10n.attachmentsNewAudio,
            l10n.attachmentsExistingAudio
          ),
        MediaKind.video => (
            l10n.attachmentsNewVideo,
            l10n.attachmentsExistingVideo
          ),
      };

  // ── Menu ───────────────────────────────────────────────────────────────────

  /// Fits a menu (about 280dp) and its submenu (about 230dp) side by side.
  static const _cascadeMinWidth = 560.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    if (MediaQuery.sizeOf(context).width < _cascadeMinWidth) {
      return _withBadge(
        context,
        IconButton(
          tooltip: l10n.attachmentsTooltip,
          icon: const Icon(Icons.attach_file),
          isSelected: attachments.isNotEmpty,
          onPressed: () => _openSheet(context),
        ),
      );
    }

    return MenuAnchor(
      menuChildren: _menuChildren(context, l10n),
      builder: (context, controller, _) => _withBadge(
        context,
        IconButton(
          tooltip: l10n.attachmentsTooltip,
          icon: const Icon(Icons.attach_file),
          isSelected: attachments.isNotEmpty,
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
        ),
      ),
    );
  }

  /// A count badge, so a filled slot shows without opening the menu.
  Widget _withBadge(BuildContext context, Widget button) {
    final count = attachments.length;
    if (count == 0) return button;
    final theme = Theme.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        button,
        Positioned(
          right: 2,
          top: 2,
          child: IgnorePointer(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 10,
                  height: 1.2,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.onPrimary,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Narrow-screen sheet ────────────────────────────────────────────────────

  /// The sheet pops with an intent that is carried out here, since a file
  /// picker or dialog must not be anchored to a closing route. Previews are the
  /// exception: they open on top of the sheet.
  Future<void> _openSheet(BuildContext context) async {
    final intent = await showModalBottomSheet<_AttachmentIntent>(
      context: context,
      showDragHandle: true,
      builder: (_) => _AttachmentSheet(button: this),
    );
    if (intent == null || !context.mounted) return;
    switch (intent) {
      case _PickIntent(:final kind, :final source):
        await _pick(context, kind, source);
      case _ViewIntent(:final path):
        await MediaPreviewDialog.show(context, path);
      case _RemoveIntent(:final path):
        onRemove(path);
    }
  }

  List<Widget> _menuChildren(BuildContext context, AppLocalizations l10n) {
    final children = <Widget>[];

    for (final kind in MediaKind.values) {
      if (!allowedKinds.contains(kind)) continue;
      final (newLabel, existingLabel) = _sourceLabels(l10n, kind);
      children.add(
        SubmenuButton(
          leadingIcon: Icon(iconForMediaKind(kind)),
          menuChildren: [
            MenuItemButton(
              leadingIcon: const Icon(Icons.file_open_outlined),
              onPressed: () => _pick(context, kind, MediaSource.newFile),
              child: Text(newLabel),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.photo_library_outlined),
              onPressed: () => _pick(context, kind, MediaSource.existing),
              child: Text(existingLabel),
            ),
          ],
          child: Text(_kindLabel(l10n, kind)),
        ),
      );
    }

    if (attachments.isEmpty) return children;

    children.add(const Divider(height: 1));

    if (multi) {
      children.add(
        SubmenuButton(
          leadingIcon: const Icon(Icons.collections_outlined),
          menuChildren: [
            for (final path in attachments)
              _ManageRow(
                path: path,
                onView: () => MediaPreviewDialog.show(context, path),
                onRemove: () => onRemove(path),
              ),
          ],
          child: Text(l10n.attachmentsManage(attachments.length)),
        ),
      );
    } else {
      final path = attachments.first;
      children.addAll([
        MenuItemButton(
          leadingIcon: const Icon(Icons.visibility_outlined),
          onPressed: () => MediaPreviewDialog.show(context, path),
          child: Text(l10n.attachmentsView),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.delete_outline),
          onPressed: () => onRemove(path),
          child: Text(l10n.attachmentsRemove),
        ),
      ]);
    }

    return children;
  }
}

/// A row of the manage submenu. The row opens a preview over the open menu; the
/// X is its own button, so it takes the tap.
class _ManageRow extends StatelessWidget {
  final String path;
  final VoidCallback onView;
  final VoidCallback onRemove;

  const _ManageRow({
    required this.path,
    required this.onView,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MenuItemButton(
      leadingIcon: MediaThumbnail(path: path, size: 32),
      trailingIcon: IconButton(
        tooltip: l10n.attachmentsRemoveTooltip,
        icon: const Icon(Icons.close, size: 18),
        visualDensity: VisualDensity.compact,
        onPressed: () {
          // Closed first, since the list behind the open menu is about to
          // change.
          MenuController.maybeOf(context)?.close();
          onRemove();
        },
      ),
      closeOnActivate: false,
      onPressed: onView,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 220),
        child: Text(p.basename(path), overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

// ── Narrow-screen sheet ──────────────────────────────────────────────────────

/// What the user chose in the sheet; see `_openSheet`.
sealed class _AttachmentIntent {
  const _AttachmentIntent();
}

class _PickIntent extends _AttachmentIntent {
  final MediaKind kind;
  final MediaSource source;
  const _PickIntent(this.kind, this.source);
}

class _ViewIntent extends _AttachmentIntent {
  final String path;
  const _ViewIntent(this.path);
}

class _RemoveIntent extends _AttachmentIntent {
  final String path;
  const _RemoveIntent(this.path);
}

/// The cascading menu as a sheet, one level at a time.
class _AttachmentSheet extends StatefulWidget {
  /// Used for its labels and attachments only. The sheet never calls its
  /// callbacks.
  final MediaAttachmentButton button;

  const _AttachmentSheet({required this.button});

  @override
  State<_AttachmentSheet> createState() => _AttachmentSheetState();
}

class _AttachmentSheetState extends State<_AttachmentSheet> {
  /// Null shows the root list.
  MediaKind? _kind;
  bool _manage = false;

  void _pop(_AttachmentIntent intent) => Navigator.pop(context, intent);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: AnimatedSize(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _kind != null
                ? _sourcePage(l10n, _kind!)
                : _manage
                    ? _managePage(l10n)
                    : _rootPage(l10n),
          ),
        ),
      ),
    );
  }

  /// Back arrow and title of a drilled-in page.
  Widget _header(String title) {
    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => setState(() {
            _kind = null;
            _manage = false;
          }),
        ),
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 12),
      ],
    );
  }

  List<Widget> _rootPage(AppLocalizations l10n) {
    final b = widget.button;
    return [
      for (final kind in MediaKind.values)
        if (b.allowedKinds.contains(kind))
          ListTile(
            leading: Icon(iconForMediaKind(kind)),
            title: Text(b._kindLabel(l10n, kind)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => setState(() => _kind = kind),
          ),
      if (b.attachments.isNotEmpty) ...[
        const Divider(height: 1),
        if (b.multi)
          ListTile(
            leading: const Icon(Icons.collections_outlined),
            title: Text(l10n.attachmentsManage(b.attachments.length)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => setState(() => _manage = true),
          )
        else ...[
          ListTile(
            leading: const Icon(Icons.visibility_outlined),
            title: Text(l10n.attachmentsView),
            onTap: () => _pop(_ViewIntent(b.attachments.first)),
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text(l10n.attachmentsRemove),
            onTap: () => _pop(_RemoveIntent(b.attachments.first)),
          ),
        ],
      ],
    ];
  }

  List<Widget> _sourcePage(AppLocalizations l10n, MediaKind kind) {
    final b = widget.button;
    final (newLabel, existingLabel) = b._sourceLabels(l10n, kind);
    return [
      _header(b._kindLabel(l10n, kind)),
      const Divider(height: 1),
      ListTile(
        leading: const Icon(Icons.file_open_outlined),
        title: Text(newLabel),
        onTap: () => _pop(_PickIntent(kind, MediaSource.newFile)),
      ),
      ListTile(
        leading: const Icon(Icons.photo_library_outlined),
        title: Text(existingLabel),
        onTap: () => _pop(_PickIntent(kind, MediaSource.existing)),
      ),
    ];
  }

  List<Widget> _managePage(AppLocalizations l10n) {
    final b = widget.button;
    return [
      _header(l10n.attachmentsManage(b.attachments.length)),
      const Divider(height: 1),
      for (final path in b.attachments)
        ListTile(
          leading: MediaThumbnail(path: path, size: 40),
          title: Text(p.basename(path), overflow: TextOverflow.ellipsis),
          trailing: IconButton(
            tooltip: l10n.attachmentsRemoveTooltip,
            icon: const Icon(Icons.close),
            onPressed: () => _pop(_RemoveIntent(path)),
          ),
          onTap: () => MediaPreviewDialog.show(context, path),
        ),
    ];
  }
}
