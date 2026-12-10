
import 'package:flutter/material.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/screens/manage_content_screens/content_search_view.dart';
import 'package:leerlus/screens/manage_content_screens/content_selection.dart';
import 'package:leerlus/screens/manage_content_screens/edit_folder_screen.dart';
import 'package:leerlus/screens/manage_content_screens/edit_quiz_screen.dart';
import 'package:leerlus/screens/manage_content_screens/manage_content_screen.dart';
import 'package:leerlus/screens/manage_content_screens/manage_questions_screen.dart';
import 'package:leerlus/utils/folder_navigation.dart';
import 'package:leerlus/utils/import_export_actions.dart';
import 'package:leerlus/utils/text_field_selection_fix.dart';
import 'package:leerlus/widgets/app_image.dart';
import 'package:leerlus/widgets/folder_breadcrumbs.dart';
import 'package:leerlus/widgets/screen_shortcuts.dart';

/// Shows the contents (subfolders + quizzes) of a folder, or the root if
/// [folder] is null. Navigating into a subfolder pushes another instance.
class ManageFolderScreen extends StatefulWidget {
  final AppDatabase db;
  /// null = root level
  final Folder? folder;

  const ManageFolderScreen({super.key, required this.db, this.folder});

  @override
  State<ManageFolderScreen> createState() => _ManageFolderScreenState();
}

class _ManageFolderScreenState extends State<ManageFolderScreen> {
  AppDatabase get db => widget.db;
  Folder? get folder => widget.folder;

  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  final _selection = ContentSelection();
  /// Feeds the breadcrumbs; held so a rebuild doesn't resubscribe.
  late final Stream<List<Folder>> _allFolders = db.watchAllFolders();
  bool _searching = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _selection.addListener(_onSelectionChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _selection.dispose();
    super.dispose();
  }

  void _onSelectionChanged() => setState(() {});

  /// Ctrl+F and the search action. Pressing it again with the bar already open
  /// puts the caret back in the field instead of doing nothing.
  void _startSearch() {
    setState(() => _searching = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocusNode.requestFocus();
    });
  }

  void _stopSearch() {
    setState(() {
      _searching = false;
      _query = '';
      _searchController.clear();
    });
  }

  void _newFolder() => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => EditFolderScreen(db: db, parentFolderId: folder?.id),
        ),
      );

  void _newQuiz() => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => EditQuizScreen(db: db, folderId: folder?.id),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selecting = _selection.active;
    final busy = _searching || selecting;
    return ScreenShortcuts(
      onSearch: selecting ? null : _startSearch,
      // The create shortcuts mirror the FABs, which are hidden while searching
      // or selecting.
      onNew: busy ? null : _newQuiz,
      onNewFolder: busy ? null : _newFolder,
      // Escape / back closes the search bar or leaves selection mode before
      // leaving the screen.
      onEscape: _searching
          ? _stopSearch
          : selecting
              ? _selection.exit
              : null,
      child: _buildScaffold(l10n),
    );
  }

  Widget _buildScaffold(AppLocalizations l10n) {
    final selecting = _selection.active;
    return Scaffold(
      appBar: selecting
          ? buildContentSelectionAppBar(
              context: context,
              db: db,
              selection: _selection,
              currentFolderId: folder?.id,
            )
          : AppBar(
              title: _searching
                  ? TextField(
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      autofocus: true,
                      onTap: collapseSelectionOnTap(_searchController),
                      onChanged: (value) => setState(() => _query = value),
                      style: const TextStyle(fontSize: 18),
                      decoration: InputDecoration(
                        hintText: l10n.searchHint,
                        border: InputBorder.none,
                      ),
                    )
                  : Text(folder?.title ?? l10n.manageContentTitle),
              actions: [
                if (!_searching)
                  IconButton(
                    icon: const Icon(Icons.checklist),
                    tooltip: l10n.selectItems,
                    onPressed: _selection.enter,
                  ),
                IconButton(
                  icon: Icon(_searching ? Icons.close : Icons.search),
                  tooltip: l10n.searchTooltip,
                  onPressed: _searching ? _stopSearch : _startSearch,
                ),
              ],
              bottom: folder == null || _searching
                  ? null
                  : showBreadcrumbs(context)
                      ? PreferredSize(
                          preferredSize:
                              const Size.fromHeight(FolderBreadcrumbs.height),
                          child: _buildBreadcrumbs(l10n),
                        )
                      : PreferredSize(
                          preferredSize: const Size.fromHeight(20),
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(l10n.folderContents,
                                style: const TextStyle(
                                    color: Colors.grey, fontSize: 13)),
                          ),
                        ),
            ),
      floatingActionButton: _searching || selecting
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FloatingActionButton.extended(
                  heroTag: 'add_folder_${folder?.id}',
                  icon: const Icon(Icons.create_new_folder_outlined),
                  label: Text(l10n.addFolder),
                  onPressed: _newFolder,
                ),
                const SizedBox(height: 12),
                FloatingActionButton.extended(
                  heroTag: 'add_quiz_${folder?.id}',
                  icon: const Icon(Icons.quiz_outlined),
                  label: Text(l10n.addQuiz),
                  onPressed: _newQuiz,
                ),
              ],
            ),
      // Results are scoped to this folder's subtree, so searching inside a
      // folder stays about that folder instead of the whole app.
      body: _searching
          ? ContentSearchView(
              db: db,
              query: _query,
              scopeFolderId: folder?.id,
              emptyQueryChild: FolderContentsBody(db: db, folder: folder),
            )
          : FolderContentsBody(db: db, folder: folder, selection: _selection),
    );
  }

  /// Wide screens only. Watches all folders so a rename shows up at once.
  Widget _buildBreadcrumbs(AppLocalizations l10n) {
    return StreamBuilder<List<Folder>>(
      stream: _allFolders,
      builder: (context, snap) {
        final byId = {for (final f in snap.data ?? const <Folder>[]) f.id: f};
        // Until the stream delivers, show at least the folder itself.
        if (folder != null) byId.putIfAbsent(folder!.id, () => folder!);
        final path = ancestorPath(
          folder?.id,
          parentOf: (id) => byId[id]?.parentFolderId,
          titleOf: (id) => byId[id]?.title,
        );
        return FolderBreadcrumbs(
          rootLabel: l10n.rootFolderCrumb,
          path: path,
          onTap: (id) => openFolderPath(
            context,
            kind: 'manage',
            path: crumbIdsTo(path, id),
            build: (id) => id == null
                ? ManageContentScreen(db: db)
                : ManageFolderScreen(db: db, folder: byId[id]),
          ),
        );
      },
    );
  }
}

/// Exported so ManageContentScreen can embed the root-level view directly.
/// Pass [selection] to support selection mode (long-press a row to start).
class FolderContentsBody extends StatelessWidget {
  final AppDatabase db;
  final Folder? folder;
  final ContentSelection? selection;

  const FolderContentsBody(
      {super.key, required this.db, this.folder, this.selection});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return StreamBuilder<List<Folder>>(
      stream: db.watchSubfolders(folder?.id),
      builder: (context, subSnap) {
        return StreamBuilder<List<Quiz>>(
          stream: db.watchQuizzesInFolder(folder?.id),
          builder: (context, quizSnap) {
            if (!subSnap.hasData || !quizSnap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final subfolders = subSnap.data!;
            final quizzes = quizSnap.data!;
            selection?.updateVisible(
              subfolders.map((f) => f.id).toSet(),
              quizzes.map((q) => q.id).toSet(),
            );

            if (subfolders.isEmpty && quizzes.isEmpty) {
              return Center(child: Text(l10n.emptyFolderManage));
            }

            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 100),
                  children: [
                    if (subfolders.isNotEmpty) ...[
                      _SectionHeader(label: l10n.foldersSection),
                      ...subfolders.map((f) => _FolderTile(
                          key: ValueKey(f.id),
                          db: db,
                          f: f,
                          selection: selection)),
                      const Divider(height: 17),
                    ],
                    if (quizzes.isNotEmpty) ...[
                      _SectionHeader(label: l10n.quizzesSection),
                      ...quizzes.map((q) => _QuizTile(
                          key: ValueKey(q.id),
                          db: db,
                          q: q,
                          selection: selection)),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;
  const _SectionHeader({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        label,
        style: Theme.of(context)
            .textTheme
            .labelMedium
            ?.copyWith(color: Colors.grey, letterSpacing: 1),
      ),
    );
  }
}

// ── Tiles ──────────────────────────────────────────────────────────────────────

/// The row layout folders and quizzes share. In selection mode the leading
/// image becomes a checkbox, the trailing actions disappear and a tap toggles.
class _ContentTile extends StatelessWidget {
  final String title;
  final String? imagePath;
  final IconData icon;
  final ContentSelection? selection;
  final bool isSelected;
  final VoidCallback onToggle;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final List<PopupMenuEntry<Object?>> Function(BuildContext) menuItems;

  const _ContentTile({
    required this.title,
    required this.imagePath,
    required this.icon,
    required this.selection,
    required this.isSelected,
    required this.onToggle,
    required this.onOpen,
    required this.onEdit,
    required this.menuItems,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selecting = selection?.active ?? false;
    return ListTile(
      tileColor: isSelected
          ? Theme.of(context)
              .colorScheme
              .primaryContainer
              .withValues(alpha: 0.45)
          : null,
      leading: selecting
          ? Checkbox(value: isSelected, onChanged: (_) => onToggle())
          : imagePath != null
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: AppImage(
                    path: imagePath,
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                  ),
                )
              : CircleAvatar(child: Icon(icon)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      contentPadding: const EdgeInsets.only(left: 16),
      trailing: selecting
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: l10n.edit,
                  onPressed: onEdit,
                ),
                PopupMenuButton<Object?>(
                  icon: const Icon(Icons.more_vert),
                  itemBuilder: menuItems,
                ),
              ],
            ),
      onTap: selecting ? onToggle : onOpen,
      // Long-press starts selection with this row, like the questions list.
      onLongPress: selection == null || selecting ? null : onToggle,
    );
  }
}

PopupMenuItem<Object?> _menuItem(
  IconData icon,
  String label,
  VoidCallback onTap, {
  Color? color,
}) =>
    PopupMenuItem(
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Text(label, style: color == null ? null : TextStyle(color: color)),
        ],
      ),
    );

class _FolderTile extends StatelessWidget {
  final AppDatabase db;
  final Folder f;
  final ContentSelection? selection;
  const _FolderTile(
      {super.key, required this.db, required this.f, this.selection});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _ContentTile(
      title: f.title,
      imagePath: f.imagePath,
      icon: Icons.folder_outlined,
      selection: selection,
      isSelected: selection?.folderIds.contains(f.id) ?? false,
      onToggle: () => selection?.toggleFolder(f.id),
      onOpen: () => Navigator.push(
        context,
        folderRoute('manage', f.id, (_) => ManageFolderScreen(db: db, folder: f)),
      ),
      onEdit: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => EditFolderScreen(db: db, existing: f),
        ),
      ),
      // The same actions as the selection bar, applied to just this folder.
      menuItems: (_) => [
        _menuItem(
          Icons.drive_file_move_outlined,
          l10n.moveTooltip,
          () => moveContent(context,
              db: db, folderIds: {f.id}, currentFolderId: f.parentFolderId),
        ),
        _menuItem(
          Icons.upload_outlined,
          l10n.exportFolderTooltip,
          () => exportContent(context, db: db, folderIds: {f.id}),
        ),
        _menuItem(
          Icons.style_outlined,
          l10n.exportFolderAnki,
          () => exportContent(context,
              db: db, folderIds: {f.id}, format: ExportFormat.anki),
        ),
        _menuItem(
          Icons.delete_outline,
          l10n.delete,
          () => confirmAndDeleteContent(context, db: db, folderIds: {f.id}),
          color: Colors.red,
        ),
      ],
    );
  }
}

class _QuizTile extends StatelessWidget {
  final AppDatabase db;
  final Quiz q;
  final ContentSelection? selection;
  const _QuizTile(
      {super.key, required this.db, required this.q, this.selection});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _ContentTile(
      title: q.title,
      imagePath: q.imagePath,
      icon: Icons.quiz_outlined,
      selection: selection,
      isSelected: selection?.quizIds.contains(q.id) ?? false,
      onToggle: () => selection?.toggleQuiz(q.id),
      onOpen: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ManageQuestionsScreen(db: db, quiz: q),
        ),
      ),
      onEdit: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              EditQuizScreen(db: db, folderId: q.folderId, existing: q),
        ),
      ),
      menuItems: (_) => [
        _menuItem(
          Icons.drive_file_move_outlined,
          l10n.moveTooltip,
          () => moveContent(context,
              db: db, quizIds: {q.id}, currentFolderId: q.folderId),
        ),
        _menuItem(
          Icons.upload_outlined,
          l10n.exportQuizTooltip,
          () => exportContent(context, db: db, quizIds: {q.id}),
        ),
        _menuItem(
          Icons.style_outlined,
          l10n.exportQuizAnki,
          () => exportContent(context,
              db: db, quizIds: {q.id}, format: ExportFormat.anki),
        ),
        _menuItem(
          Icons.delete_outline,
          l10n.delete,
          () => confirmAndDeleteContent(context, db: db, quizIds: {q.id}),
          color: Colors.red,
        ),
      ],
    );
  }
}
