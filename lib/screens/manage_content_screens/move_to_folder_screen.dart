import 'package:flutter/material.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/widgets/folder_breadcrumbs.dart';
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

/// Browses the folder tree like the manage screens do: subfolders in the
/// middle and "Move here" at the bottom for the folder currently open. Wide
/// screens show the path as breadcrumbs; phones get the folder name as title
/// and a back arrow instead. Back steps up a level; close cancels.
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
  late final Stream<List<Folder>> _folders = widget.db.watchAllFolders();

  void _open(String? id) => setState(() => _currentId = id);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final wide = showBreadcrumbs(context);
    return StreamBuilder<List<Folder>>(
      stream: _folders,
      builder: (context, snap) {
        final all = snap.data;
        final byId = {for (final f in all ?? const <Folder>[]) f.id: f};
        // The open folder vanished (deleted by a sync, say): fall back to root.
        final currentId =
            all != null && _currentId != null && !byId.containsKey(_currentId)
                ? null
                : _currentId;
        final current = currentId == null ? null : byId[currentId];
        void up() => _open(current?.parentFolderId);
        void cancel() => Navigator.pop(context);

        final closeButton = IconButton(
          icon: const Icon(Icons.close),
          tooltip: l10n.cancel,
          onPressed: cancel,
        );

        return ScreenShortcuts(
          onEscape: currentId == null ? null : up,
          child: Scaffold(
            appBar: wide
                ? AppBar(
                    leading: closeButton,
                    title: Text(l10n.moveToFolderTitle),
                    bottom: all == null
                        ? null
                        : PreferredSize(
                            preferredSize:
                                const Size.fromHeight(FolderBreadcrumbs.height),
                            child: FolderBreadcrumbs(
                              rootLabel: l10n.rootFolderCrumb,
                              path: ancestorPath(
                                currentId,
                                parentOf: (id) => byId[id]?.parentFolderId,
                                titleOf: (id) => byId[id]?.title,
                              ),
                              onTap: _open,
                            ),
                          ),
                  )
                // Phones: the open folder is the title, the arrow goes up a
                // level, and close stays one tap away.
                : AppBar(
                    leading: current == null
                        ? closeButton
                        : IconButton(
                            icon: const BackButtonIcon(),
                            tooltip: MaterialLocalizations.of(context)
                                .backButtonTooltip,
                            onPressed: up,
                          ),
                    title: Text(current?.title ?? l10n.moveToFolderTitle),
                    actions: [if (current != null) closeButton],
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

  /// Subfolders in the same (insertion) order the manage screens use.
  Widget _buildList(
      AppLocalizations l10n, List<Folder> all, String? currentId) {
    final subfolders =
        all.where((f) => f.parentFolderId == currentId).toList();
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
