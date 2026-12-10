import 'package:flutter/material.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/screens/manage_content_screens/move_to_folder_screen.dart';
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/services/lus_archive_service.dart';
import 'package:leerlus/utils/image_storage.dart';
import 'package:leerlus/utils/import_export_actions.dart';
import 'package:leerlus/utils/lus_export_flow.dart';
import 'package:leerlus/utils/progress_dialog.dart';

/// Selection state for the folders + quizzes list of one folder view. Owned by
/// the screen (its app bar changes), read and toggled by [FolderContentsBody].
class ContentSelection extends ChangeNotifier {
  bool _active = false;
  final Set<String> folderIds = {};
  final Set<String> quizIds = {};

  /// What the list is currently showing, recorded on every build so "select
  /// all" knows what "all" is.
  Set<String> _visibleFolderIds = const {};
  Set<String> _visibleQuizIds = const {};

  bool get active => _active;
  int get count => folderIds.length + quizIds.length;
  bool get isEmpty => count == 0;

  void enter() {
    _active = true;
    notifyListeners();
  }

  void exit() {
    _active = false;
    folderIds.clear();
    quizIds.clear();
    notifyListeners();
  }

  void toggleFolder(String id) => _toggle(folderIds, id);
  void toggleQuiz(String id) => _toggle(quizIds, id);

  void _toggle(Set<String> ids, String id) {
    _active = true;
    if (!ids.remove(id)) ids.add(id);
    // Deselecting the last item leaves selection mode, like the questions list.
    if (isEmpty) _active = false;
    notifyListeners();
  }

  /// Selects everything visible, or clears it when it already is.
  void toggleAll() {
    final allSelected = _visibleFolderIds.every(folderIds.contains) &&
        _visibleQuizIds.every(quizIds.contains);
    if (allSelected) {
      folderIds.removeAll(_visibleFolderIds);
      quizIds.removeAll(_visibleQuizIds);
    } else {
      folderIds.addAll(_visibleFolderIds);
      quizIds.addAll(_visibleQuizIds);
    }
    notifyListeners();
  }

  /// Called from build with the rows on screen. Drops selected ids that are
  /// gone (deleted or moved away) without notifying, since it runs mid-build.
  void updateVisible(Set<String> folders, Set<String> quizzes) {
    _visibleFolderIds = folders;
    _visibleQuizIds = quizzes;
    folderIds.retainAll(folders);
    quizIds.retainAll(quizzes);
  }
}

/// The app bar shown while [selection] is active: close, count, select all,
/// then the bulk actions.
AppBar buildContentSelectionAppBar({
  required BuildContext context,
  required AppDatabase db,
  required ContentSelection selection,
  required String? currentFolderId,
}) {
  final l10n = AppLocalizations.of(context);
  final hasSelection = !selection.isEmpty;
  Future<void> run(Future<bool> Function() action) async {
    if (await action()) selection.exit();
  }

  return AppBar(
    leading: IconButton(
      icon: const Icon(Icons.close),
      tooltip: l10n.cancel,
      onPressed: selection.exit,
    ),
    title: Text(l10n.nSelected(selection.count)),
    actions: [
      IconButton(
        icon: const Icon(Icons.select_all),
        tooltip: l10n.selectAll,
        onPressed: selection.toggleAll,
      ),
      IconButton(
        icon: const Icon(Icons.drive_file_move_outlined),
        tooltip: l10n.moveTooltip,
        onPressed: hasSelection
            ? () => run(() => moveContent(
                  context,
                  db: db,
                  folderIds: {...selection.folderIds},
                  quizIds: {...selection.quizIds},
                  currentFolderId: currentFolderId,
                ))
            : null,
      ),
      PopupMenuButton<ExportFormat>(
        icon: const Icon(Icons.upload_outlined),
        tooltip: l10n.exportSelectionTooltip,
        enabled: hasSelection,
        onSelected: (format) => exportContent(
          context,
          db: db,
          folderIds: {...selection.folderIds},
          quizIds: {...selection.quizIds},
          format: format,
        ),
        itemBuilder: (_) => [
          PopupMenuItem(
            value: ExportFormat.lus,
            child: Text(l10n.exportFormatLus),
          ),
          PopupMenuItem(
            value: ExportFormat.anki,
            child: Text(l10n.exportFormatAnki),
          ),
        ],
      ),
      IconButton(
        icon: Icon(Icons.delete_outline,
            color: hasSelection ? Colors.red : null),
        tooltip: l10n.delete,
        onPressed: hasSelection
            ? () => run(() => confirmAndDeleteContent(
                  context,
                  db: db,
                  folderIds: {...selection.folderIds},
                  quizIds: {...selection.quizIds},
                ))
            : null,
      ),
    ],
  );
}

// ── Actions ───────────────────────────────────────────────────────────────────
// Shared by the selection bar and the per-tile menus (which pass one id), so a
// single move/delete/export behaves exactly like a bulk one.

/// Lets the user pick a destination starting at [currentFolderId] and moves
/// everything there. Returns whether anything moved.
Future<bool> moveContent(
  BuildContext context, {
  required AppDatabase db,
  Set<String> folderIds = const {},
  Set<String> quizIds = const {},
  required String? currentFolderId,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final exclude = <String>{};
  for (final id in folderIds) {
    exclude.addAll(await db.getFolderSubtreeIds(id));
  }
  if (!context.mounted) return false;

  final target = await showMoveToFolderPicker(
    context,
    db: db,
    startFolderId: currentFolderId,
    excludeIds: exclude,
  );
  if (target == null) return false;

  for (final id in folderIds) {
    await db.moveFolderToParent(id, target.folderId);
  }
  for (final id in quizIds) {
    await db.moveQuizToFolder(id, target.folderId);
  }
  await QuestionService().refresh();
  messenger.showSnackBar(SnackBar(
      content: Text(l10n.moveNItemsDone(folderIds.length + quizIds.length))));
  return true;
}

/// Exports the items to one `.lus` or Anki `.apkg`. A single folder or quiz
/// keeps its own file name and share subject.
Future<void> exportContent(
  BuildContext context, {
  required AppDatabase db,
  Set<String> folderIds = const {},
  Set<String> quizIds = const {},
  ExportFormat format = ExportFormat.lus,
}) async {
  final l10n = AppLocalizations.of(context);
  final String fileName;
  final String subject;
  final Future<Map<String, dynamic>> Function() load;
  final Future<CancellableLusEncode> Function() encode;
  if (folderIds.length + quizIds.length == 1 && folderIds.isNotEmpty) {
    final f = await db.getFolderById(folderIds.single);
    if (f == null) return;
    fileName = lusFileName('folder', f.title, format.extension);
    subject = l10n.exportFolderShareSubject;
    load = () => db.exportFolderToJsonMap(f.id);
    encode = () => db.startExportFolderToLus(f.id);
  } else if (folderIds.length + quizIds.length == 1) {
    final q = await db.getQuizById(quizIds.single);
    if (q == null) return;
    fileName = lusFileName('quiz', q.title, format.extension);
    subject = l10n.exportQuizShareSubject;
    load = () => db.exportQuizToJsonMap(q.id);
    encode = () => db.startExportQuizToLus(q.id);
  } else {
    fileName = 'leerlus_selection.${format.extension}';
    subject = l10n.exportSelectionShareSubject;
    load = () =>
        db.exportSelectionToJsonMap(folderIds: folderIds, quizIds: quizIds);
    encode = () =>
        db.startExportSelectionToLus(folderIds: folderIds, quizIds: quizIds);
  }
  if (!context.mounted) return;
  return switch (format) {
    ExportFormat.lus => runLusExport(context,
        defaultFileName: fileName, startEncode: encode, shareSubject: subject),
    ExportFormat.anki => exportToAnki(context,
        defaultFileName: fileName, loadContent: load, shareSubject: subject),
  };
}

String lusFileName(String prefix, String title, [String extension = 'lus']) =>
    '${prefix}_${title.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_').toLowerCase()}.$extension';

/// Asks for confirmation (offering to delete images nothing else uses), then
/// deletes the folders with their whole subtree and the quizzes. Returns
/// whether it deleted.
Future<bool> confirmAndDeleteContent(
  BuildContext context, {
  required AppDatabase db,
  Set<String> folderIds = const {},
  Set<String> quizIds = const {},
}) async {
  final l10n = AppLocalizations.of(context);

  final subtreeIds = <String>{};
  final allQuizIds = <String>{...quizIds};
  for (final id in folderIds) {
    subtreeIds.addAll(await db.getFolderSubtreeIds(id));
    allQuizIds.addAll(await db.getFolderQuizIds(id));
  }
  final ownPaths = (await db.getImagePathsForFolders(subtreeIds))
      .union(await db.getImagePathsForQuizzes(allQuizIds));
  final otherPaths = await db.getAllReferencedUserImagePaths(
    excludeQuizIds: allQuizIds,
    excludeFolderIds: subtreeIds,
  );
  final orphans = ownPaths.difference(otherPaths).toList();

  // One item keeps its specific wording; a mix gets the generic one.
  final count = folderIds.length + quizIds.length;
  String title;
  String content;
  if (count == 1 && folderIds.isNotEmpty) {
    final f = await db.getFolderById(folderIds.single);
    title = l10n.deleteFolderTitle;
    content = l10n.deleteFolderContent(f?.title ?? '');
  } else if (count == 1) {
    final q = await db.getQuizById(quizIds.single);
    title = l10n.deleteQuizTitle;
    content = l10n.deleteQuizContent(q?.title ?? '');
  } else {
    title = l10n.deleteNItemsTitle(count);
    content = l10n.deleteNItemsContent;
  }

  if (!context.mounted) return false;

  bool deleteOrphans = orphans.isNotEmpty;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setStateDlg) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The generic text only matters when folders are involved.
            if (count == 1 || folderIds.isNotEmpty) Text(content),
            if (orphans.isNotEmpty) ...[
              const SizedBox(height: 12),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  l10n.deleteOrphanImages(orphans.length),
                  style: const TextStyle(fontSize: 13),
                ),
                value: deleteOrphans,
                onChanged: (v) => setStateDlg(() => deleteOrphans = v ?? false),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    ),
  );

  if (confirmed != true || !context.mounted) return false;
  // Not cancellable: stopping halfway would leave a partly deleted subtree.
  await awaitWithProgress<void>(
    context,
    progressLabel: l10n.deleteInProgress,
    result: () async {
      for (final id in folderIds) {
        await db.deleteFolder(id);
      }
      for (final id in quizIds) {
        await db.deleteQuiz(id);
      }
      if (deleteOrphans) {
        for (final path in orphans) {
          await deleteAppImageFile(path);
        }
      }
      await QuestionService().refresh();
    }(),
  );
  return true;
}
