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

/// Runs an export: a save dialog on desktop, cancellable progress, then a
/// snackbar or (on mobile) the share sheet.
///
/// [startEncode] is called once the destination is known.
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

  String destPath;
  if (isDesktop) {
    final chosen = await FilePicker.platform.saveFile(
      dialogTitle: l10n.exportSaveDialogTitle,
      fileName: defaultFileName,
      initialDirectory: SettingsService().lastExportDirectory,
      type: FileType.custom,
      allowedExtensions: [extension],
    );
    if (chosen == null) return; // save dialog cancelled
    destPath = chosen.toLowerCase().endsWith('.$extension')
        ? chosen
        : '$chosen.$extension';
    await SettingsService().setLastExportDirectory(p.dirname(destPath));
  } else {
    final dir = await getApplicationDocumentsDirectory();
    destPath = p.join(dir.path, defaultFileName);
  }

  try {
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
    if (cancelled) return; // cancelled just as the encode finished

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

class ImportOptions {
  /// Overwrite items already in the library.
  final bool updateExisting;

  /// Text files only: rows become typed questions instead of flashcards.
  final bool typedAnswers;

  const ImportOptions({this.updateExisting = false, this.typedAnswers = false});
}

/// Asks whether to overwrite existing items (default off) and, with
/// [askAnswerType], which question type text rows become. Null when cancelled.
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

/// Reports inserts and updates separately, plus what could not be converted.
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

/// Runs an import: options, cancellable progress, result snackbar.
///
/// [pickFiles] returns absolute paths; null or empty aborts silently. The
/// options apply to every file. Each file is read only when its turn comes, to
/// limit memory. A failing file is reported and the queue goes on; cancelling
/// stops it and keeps what was imported.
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
  if (paths.isEmpty) return;

  if (!context.mounted) return;
  final options =
      await askImportOptions(context, askAnswerType: askAnswerType);
  if (options == null || !context.mounted) return;

  var inserted = 0;
  var updated = 0;
  var skipped = 0;
  var importedAny = false;
  var cancelled = false;
  final failed = <String>[];
  Object? lastError;

  // One dialog for the whole queue; only its label changes.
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
    // Cancelled during the read, or the screen was left.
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
        if (cancelled) break; // cancelled just as the decode finished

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
