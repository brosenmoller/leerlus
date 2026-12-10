import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/services/lus_archive_service.dart';
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/utils/progress_dialog.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Runs an export end-to-end with a save-location dialog (desktop), a
/// debounced cancellable progress dialog, and the right delivery per platform
/// (write-to-chosen-path + snackbar on desktop, share sheet on mobile).
///
/// [startEncode] gathers the content and starts a background encode. It is
/// invoked once the destination is known (so the desktop save dialog appears
/// *before* any heavy work begins). [extension] and [mimeType] describe the
/// file (`.lus` by default, `.apkg` for Anki).
Future<void> runLusExport(
  BuildContext context, {
  required String defaultFileName,
  required Future<CancellableLusEncode> Function() startEncode,
  required String shareSubject,
  String extension = 'lus',
  String mimeType = 'application/zip',
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final isDesktop = Platform.isWindows || Platform.isMacOS || Platform.isLinux;

  // 1. Resolve the destination path.
  String destPath;
  if (isDesktop) {
    final chosen = await FilePicker.platform.saveFile(
      dialogTitle: l10n.exportSaveDialogTitle,
      fileName: defaultFileName,
      initialDirectory: SettingsService().lastExportDirectory,
      type: FileType.custom,
      allowedExtensions: [extension],
    );
    if (chosen == null) return; // user cancelled the save dialog
    destPath = chosen.toLowerCase().endsWith('.$extension')
        ? chosen
        : '$chosen.$extension';
    await SettingsService().setLastExportDirectory(p.dirname(destPath));
  } else {
    final dir = await getApplicationDocumentsDirectory();
    destPath = p.join(dir.path, defaultFileName);
  }

  try {
    // 2. Start the cancellable background encode and await it behind a
    //    debounced progress dialog.
    final encode = await startEncode();
    if (!context.mounted) {
      encode.cancel();
      return;
    }
    var cancelled = false;

    Uint8List bytes;
    try {
      bytes = await awaitWithProgress<Uint8List>(
        context,
        result: encode.result,
        onCancel: () {
          cancelled = true;
          encode.cancel();
        },
        progressLabel: l10n.exportInProgress,
        cancelLabel: l10n.cancel,
      );
    } on LusEncodeCancelled {
      messenger.showSnackBar(SnackBar(content: Text(l10n.exportCancelled)));
      return;
    }
    if (cancelled) return; // raced: cancel pressed just as encode finished

    // 3. Deliver the result.
    final file = File(destPath);
    await file.writeAsBytes(bytes);

    if (isDesktop) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.exportedTo(file.path))),
      );
    } else {
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: mimeType)],
        subject: shareSubject,
      ));
    }
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.exportFailed(e))));
  }
}

/// What the user chose in [askImportOptions].
class ImportOptions {
  /// Overwrite items already in the library with the file's version.
  final bool updateExisting;

  /// Text files only: rows become typed-answer questions instead of
  /// flashcards.
  final bool typedAnswers;

  const ImportOptions({this.updateExisting = false, this.typedAnswers = false});
}

/// Asks whether items already in the library should be overwritten by the ones
/// in the file being imported (and, with [askAnswerType], what kind of question
/// a text file's rows become). Returns the choice, or `null` if the user backed
/// out of the import entirely.
///
/// Defaults to off, so confirming without touching the checkbox keeps the
/// long-standing "skip what's already there" behaviour.
Future<ImportOptions?> askImportOptions(
  BuildContext context, {
  bool askAnswerType = false,
}) {
  final l10n = AppLocalizations.of(context);
  return showDialog<ImportOptions>(
    context: context,
    builder: (dialogContext) {
      var updateExisting = false;
      var typedAnswers = false;
      return StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(l10n.importOptionsTitle),
          contentPadding: const EdgeInsets.fromLTRB(8, 20, 8, 0),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (askAnswerType) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(l10n.importTextAnswerType,
                      style: Theme.of(context).textTheme.titleSmall),
                ),
                RadioGroup<bool>(
                  groupValue: typedAnswers,
                  onChanged: (v) => setState(() => typedAnswers = v ?? false),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RadioListTile<bool>(
                        value: false,
                        title: Text(l10n.importTextAsFlashcards),
                      ),
                      RadioListTile<bool>(
                        value: true,
                        title: Text(l10n.importTextAsTyped),
                      ),
                    ],
                  ),
                ),
              ],
              CheckboxListTile(
                value: updateExisting,
                onChanged: (v) => setState(() => updateExisting = v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(l10n.importUpdateExisting),
                subtitle: Text(l10n.importUpdateExistingSubtitle),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(ImportOptions(
                updateExisting: updateExisting,
                typedAnswers: typedAnswers,
              )),
              child: Text(l10n.importAction),
            ),
          ],
        ),
      );
    },
  );
}

/// Snackbar text for a finished import, reporting inserts and updates
/// separately (a bare "0 new items" after an update-mode import reads as
/// "already up to date" when it is anything but), plus what could not be
/// converted.
String importSummary(AppLocalizations l10n, ImportResult result) {
  final String counts;
  if (result.isEmpty) {
    counts = l10n.importAlreadyUpToDate;
  } else if (result.updated == 0) {
    counts = l10n.importedItemsCount(result.inserted);
  } else if (result.inserted == 0) {
    counts = l10n.importUpdatedCount(result.updated);
  } else {
    counts = l10n.importInsertedAndUpdatedCount(result.inserted, result.updated);
  }
  if (result.skipped == 0) return counts;
  return '$counts. ${l10n.importSkippedCards(result.skipped)}';
}

/// Runs a `.lus` import end-to-end with the import-options dialog and a
/// debounced cancellable progress dialog (mirroring [runLusExport]). The heavy
/// ZIP decode runs in a background isolate so the progress bar stays animated.
///
/// [pickFiles] returns the absolute paths of the archives to import; `null` or
/// an empty list aborts silently (nothing selected). The options dialog is
/// asked once and applies to every file. Files are imported one after the
/// other, each read only when its turn comes, so several large packs are never
/// in memory at once. A file that fails is reported and the queue goes on;
/// cancelling stops the queue, keeping the files already imported.
/// [startImport] begins the cancellable background decode + DB import of one
/// file and completes with its insert/update counts, summed in the snackbar.
/// The Anki and text file imports run through here too; [askAnswerType] adds
/// the text file question to the options dialog.
Future<void> runLusImport(
  BuildContext context, {
  required Future<List<String>?> Function() pickFiles,
  required Future<CancellableLusImport> Function(
    String path,
    Uint8List bytes,
    ImportOptions options,
  ) startImport,
  bool askAnswerType = false,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);

  final List<String> paths;
  try {
    paths = await pickFiles() ?? const [];
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.importFailed(e))));
    return;
  }
  if (paths.isEmpty) return; // nothing selected

  if (!context.mounted) return;
  final options =
      await askImportOptions(context, askAnswerType: askAnswerType);
  if (options == null || !context.mounted) return; // backed out

  var inserted = 0;
  var updated = 0;
  var skipped = 0;
  var importedAny = false;
  var cancelled = false;
  final failed = <String>[];
  Object? lastError;

  // One dialog for the whole queue: it stays open from file to file and only
  // its label changes. Cancel stops whichever file is running.
  CancellableLusImport? current;
  final progress = ProgressDialogSession(
    context,
    onCancel: () {
      cancelled = true;
      current?.cancel();
    },
    cancelLabel: l10n.cancel,
  );

  Future<ImportResult> importOne(String path) async {
    final bytes = await File(path).readAsBytes();
    final import = await startImport(path, bytes, options);
    current = import;
    // Cancel pressed while the file was still being read, or the screen left.
    if (cancelled || !context.mounted) import.cancel();
    return import.result;
  }

  try {
    for (var i = 0; i < paths.length && !cancelled; i++) {
      if (!context.mounted) break;
      final path = paths[i];
      try {
        final result = await progress.track(
          importOne(path),
          paths.length == 1
              ? l10n.importInProgress
              : l10n.importProgressFile(i + 1, paths.length, p.basename(path)),
        );
        if (cancelled) break; // raced: cancel pressed just as decode finished

        inserted += result.inserted;
        updated += result.updated;
        skipped += result.skipped;
        importedAny = true;
      } on LusEncodeCancelled {
        cancelled = true;
        break;
      } catch (e) {
        failed.add(p.basename(path));
        lastError = e;
      } finally {
        current = null;
      }
    }
  } finally {
    progress.close();
  }

  if (importedAny) await QuestionService().refresh();

  final String message;
  if (cancelled) {
    message = l10n.importCancelled;
  } else if (paths.length == 1 && lastError != null) {
    message = l10n.importFailed(lastError);
  } else {
    final summary = importSummary(
        l10n,
        ImportResult(inserted: inserted, updated: updated, skipped: skipped));
    final failure = failed.isEmpty
        ? null
        : l10n.importSomeFilesFailed(failed.length, failed.join(', '));
    message = failure == null
        ? summary
        : importedAny
            ? '$summary. $failure'
            : failure;
  }
  messenger.showSnackBar(SnackBar(content: Text(message)));
}
