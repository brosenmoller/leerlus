import 'package:flutter/material.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/widgets/screen_shortcuts.dart';

/// The folder chosen in [MoveToFolderScreen]. Wrapped so the root (a null
/// [folderId]) can be told apart from cancelling (a null result).
class MoveTarget {
  final String? folderId;
  const MoveTarget(this.folderId);
}

/// Opens the folder browser at [startFolderId] (null = root) and returns the
/// folder the user moved into, or null on cancel. Folders in [excludeIds] are
/// shown but can't be entered (a folder can't move into its own subtree).
Future<MoveTarget?> showMoveToFolderPicker(
  BuildContext context, {
  required AppDatabase db,
  String? startFolderId,
  Set<String> excludeIds = const {},
}) =>
    Navigator.push<MoveTarget>(
      context,
      MaterialPageRoute(
        builder: (_) => MoveToFolderScreen(
          db: db,
          startFolderId: startFolderId,
          excludeIds: excludeIds,
        ),
      ),
    );

/// Browses the folder tree like the manage screens do: breadcrumbs on top,
/// subfolders in the middle, and "Move here" at the bottom for the folder
/// currently open. Back steps up a level; the close button cancels.
class MoveToFolderScreen extends StatefulWidget {
  final AppDatabase db;
  final String? startFolderId;
  final Set<String> excludeIds;

  const MoveToFolderScreen({
    super.key,
    required this.db,
    this.startFolderId,
    this.excludeIds = const {},
  });

  @override
  State<MoveToFolderScreen> createState() => _MoveToFolderScreenState();
}

class _MoveToFolderScreenState extends State<MoveToFolderScreen> {
  late String? _currentId = widget.startFolderId;
  final _crumbScroll = ScrollController();

  @override
  void dispose() {
    _crumbScroll.dispose();
    super.dispose();
  }

  void _open(String? id) {
    setState(() => _currentId = id);
    // Keep the current (last) crumb in view when the path is wider than the
    // screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _crumbScroll.hasClients) {
        _crumbScroll.jumpTo(_crumbScroll.position.maxScrollExtent);
      }
    });
  }

  /// Root first, current folder last. The visited set guards against a
  /// parent cycle that a bad sync could leave behind.
  List<Folder> _pathTo(String? id, Map<String, Folder> byId) {
    final path = <Folder>[];
    final visited = <String>{};
    var f = id == null ? null : byId[id];
    while (f != null && visited.add(f.id)) {
      path.insert(0, f);
      f = f.parentFolderId == null ? null : byId[f.parentFolderId];
    }
    return path;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return StreamBuilder<List<Folder>>(
      stream: widget.db.watchAllFolders(),
      builder: (context, snap) {
        final all = snap.data;
        final byId = {for (final f in all ?? const <Folder>[]) f.id: f};
        // The open folder vanished (deleted by a sync, say): fall back to root.
        final currentId =
            all != null && _currentId != null && !byId.containsKey(_currentId)
                ? null
                : _currentId;
        final parentId = currentId == null ? null : byId[currentId]?.parentFolderId;

        return ScreenShortcuts(
          onEscape: currentId == null ? null : () => _open(parentId),
          child: Scaffold(
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.close),
                tooltip: l10n.cancel,
                onPressed: () => Navigator.pop(context),
              ),
              title: Text(l10n.moveToFolderTitle),
              bottom: all == null
                  ? null
                  : PreferredSize(
                      preferredSize: const Size.fromHeight(44),
                      child: _buildBreadcrumbs(
                          l10n, _pathTo(currentId, byId)),
                    ),
            ),
            body: all == null
                ? const Center(child: CircularProgressIndicator())
                : _buildList(l10n, all, currentId),
            bottomNavigationBar: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 800),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        icon: const Icon(Icons.drive_file_move_outlined),
                        label: Text(l10n.moveHereButton),
                        // Moving into the folder the items are already in
                        // would change nothing.
                        onPressed: all == null ||
                                currentId == widget.startFolderId
                            ? null
                            : () => Navigator.pop(
                                context, MoveTarget(currentId)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBreadcrumbs(AppLocalizations l10n, List<Folder> path) {
    final theme = Theme.of(context);
    Widget crumb({required Widget child, VoidCallback? onTap}) => InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: child,
          ),
        );
    TextStyle? style(bool isCurrent) => isCurrent
        ? theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)
        : theme.textTheme.bodyMedium
            ?.copyWith(color: theme.colorScheme.primary);

    final children = <Widget>[
      crumb(
        onTap: path.isEmpty ? null : () => _open(null),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.home_outlined,
                size: 18,
                color: path.isEmpty ? null : theme.colorScheme.primary),
            const SizedBox(width: 4),
            Text(l10n.rootFolderCrumb, style: style(path.isEmpty)),
          ],
        ),
      ),
    ];
    for (var i = 0; i < path.length; i++) {
      final f = path[i];
      final isCurrent = i == path.length - 1;
      children
        ..add(const Icon(Icons.chevron_right, size: 18, color: Colors.grey))
        ..add(crumb(
          onTap: isCurrent ? null : () => _open(f.id),
          child: Text(f.title, style: style(isCurrent)),
        ));
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: SingleChildScrollView(
        controller: _crumbScroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
        child: Row(children: children),
      ),
    );
  }

  Widget _buildList(
      AppLocalizations l10n, List<Folder> all, String? currentId) {
    final subfolders = all.where((f) => f.parentFolderId == currentId).toList()
      ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    if (subfolders.isEmpty) {
      return Center(
        child: Text(l10n.noSubfolders,
            style: const TextStyle(color: Colors.grey)),
      );
    }
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: ListView(
          children: [
            for (final f in subfolders)
              ListTile(
                key: ValueKey(f.id),
                enabled: !widget.excludeIds.contains(f.id),
                leading: const Icon(Icons.folder_outlined),
                title: Text(f.title),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(f.id),
              ),
          ],
        ),
      ),
    );
  }
}
