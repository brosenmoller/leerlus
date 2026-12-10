import 'package:flutter/material.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/screens/manage_content_screens/content_search_view.dart';
import 'package:leerlus/screens/manage_content_screens/content_selection.dart';
import 'package:leerlus/screens/manage_content_screens/edit_folder_screen.dart';
import 'package:leerlus/screens/manage_content_screens/edit_quiz_screen.dart';
import 'package:leerlus/screens/manage_content_screens/manage_folder_screen.dart';
import 'package:leerlus/utils/import_export_actions.dart';
import 'package:leerlus/utils/lus_export_flow.dart';
import 'package:leerlus/utils/text_field_selection_fix.dart';
import 'package:leerlus/widgets/screen_shortcuts.dart';

/// Root management screen. Handles import/export and renders the
/// root folder contents via [ManageFolderScreen].
class ManageContentScreen extends StatefulWidget {
  final AppDatabase db;

  const ManageContentScreen({super.key, required this.db});

  @override
  State<ManageContentScreen> createState() => _ManageContentScreenState();
}

class _ManageContentScreenState extends State<ManageContentScreen> {
  AppDatabase get db => widget.db;

  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  final _selection = ContentSelection();
  bool _searching = false;
  String _query = '';

  /// Whether an import/export flow is running. Blocks a second click while
  /// the native file dialog is still slow to appear.
  bool _busy = false;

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
        MaterialPageRoute(builder: (_) => EditFolderScreen(db: db)),
      );

  void _newQuiz() => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => EditQuizScreen(db: db)),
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
              currentFolderId: null,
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
                  : Text(l10n.manageContentTitle),
              actions: _searching
                  ? [
                      IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: l10n.searchTooltip,
                        onPressed: _stopSearch,
                      ),
                    ]
                  : [
                      IconButton(
                        icon: const Icon(Icons.checklist),
                        tooltip: l10n.selectItems,
                        onPressed: _selection.enter,
                      ),
                      IconButton(
                        icon: const Icon(Icons.search),
                        tooltip: l10n.searchTooltip,
                        onPressed: _startSearch,
                      ),
                      _ImportExportMenu(
                        busy: _busy,
                        onSelected: (action) =>
                            _runExclusive(() => _run(action)),
                      ),
                    ],
            ),
      floatingActionButton: _searching || selecting
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FloatingActionButton.extended(
                  heroTag: 'root_add_folder',
                  icon: const Icon(Icons.create_new_folder_outlined),
                  label: Text(l10n.addFolder),
                  onPressed: _newFolder,
                ),
                const SizedBox(height: 12),
                FloatingActionButton.extended(
                  heroTag: 'root_add_quiz',
                  icon: const Icon(Icons.quiz_outlined),
                  label: Text(l10n.addQuiz),
                  onPressed: _newQuiz,
                ),
              ],
            ),
      // While searching, the search view shows its filter chips immediately
      // (even before any text is typed); below them the root folder view or
      // the live results. Reuse the folder contents view — null = root level.
      body: _searching
          ? ContentSearchView(
              db: db,
              query: _query,
              scopeFolderId: null,
              emptyQueryChild: FolderContentsBody(db: db, folder: null),
            )
          : FolderContentsBody(db: db, folder: null, selection: _selection),
    );
  }

  /// Runs [run] unless an import/export is already in progress. The early
  /// return also catches a second click landing before the rebuild disables
  /// the menu.
  Future<void> _runExclusive(Future<void> Function() run) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await run();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run(_ImportExportAction action) {
    final l10n = AppLocalizations.of(context);
    return switch (action) {
      _ImportExportAction.importLus => importLusFiles(context, db),
      _ImportExportAction.importAnki => importAnkiFiles(context, db),
      _ImportExportAction.importText => importAnkiTextFiles(context, db),
      _ImportExportAction.exportLus => runLusExport(
          context,
          defaultFileName: 'leerlus_export.lus',
          startEncode: db.startExportToLus,
          shareSubject: l10n.exportShareSubject,
        ),
      _ImportExportAction.exportAnki => exportToAnki(
          context,
          loadContent: db.exportToJsonMap,
          defaultFileName: 'leerlus_export.apkg',
          shareSubject: l10n.exportShareSubject,
        ),
    };
  }
}

enum _ImportExportAction { importLus, importAnki, importText, exportLus, exportAnki }

/// The app bar's single "Import and export" button, listing every format.
class _ImportExportMenu extends StatelessWidget {
  final bool busy;
  final ValueChanged<_ImportExportAction> onSelected;

  const _ImportExportMenu({required this.busy, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    PopupMenuItem<_ImportExportAction> item(
            _ImportExportAction value, IconData icon, String label) =>
        PopupMenuItem(
          value: value,
          child: ListTile(
            leading: Icon(icon),
            title: Text(label),
            contentPadding: EdgeInsets.zero,
          ),
        );
    return PopupMenuButton<_ImportExportAction>(
      enabled: !busy,
      tooltip: l10n.importExportTooltip,
      icon: busy ? const _BusyIcon() : const Icon(Icons.import_export),
      onSelected: onSelected,
      itemBuilder: (context) => [
        item(_ImportExportAction.importLus, Icons.upload_file,
            l10n.importLusMenu),
        item(_ImportExportAction.importAnki, Icons.style_outlined,
            l10n.importAnkiMenu),
        item(_ImportExportAction.importText, Icons.description_outlined,
            l10n.importTextMenu),
        const PopupMenuDivider(),
        item(_ImportExportAction.exportLus, Icons.download,
            l10n.exportLusMenu),
        item(_ImportExportAction.exportAnki, Icons.download_outlined,
            l10n.exportAnkiMenu),
      ],
    );
  }
}

/// Icon-sized spinner shown on the import/export button while a flow runs.
class _BusyIcon extends StatelessWidget {
  const _BusyIcon();

  @override
  Widget build(BuildContext context) => const SizedBox(
        width: 24,
        height: 24,
        child: Padding(
          padding: EdgeInsets.all(2),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
}