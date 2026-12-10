import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/services/anki/anki_export.dart';
import 'package:leerlus/services/anki/anki_import.dart';
import 'package:leerlus/services/anki/anki_text_import.dart';
import 'package:leerlus/services/lus_archive_service.dart';
import 'package:leerlus/utils/image_storage.dart';
import 'package:leerlus/utils/lus_export_flow.dart';

/// The file formats content can be exported to.
enum ExportFormat {
  lus('lus'),
  anki('apkg');

  final String extension;
  const ExportFormat(this.extension);
}

const ankiPackageExtensions = ['apkg', 'colpkg'];
const ankiTextExtensions = ['txt', 'csv', 'tsv'];

/// Picks one or more files with one of [extensions]. Android's picker cannot
/// filter on extensions it has no MIME type for (`.apkg`, `.lus` on some
/// devices) and throws, so it falls back to any file and filters here.
Future<List<String>?> pickImportFiles(List<String> extensions) async {
  FilePickerResult? result;
  try {
    result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: extensions,
      allowMultiple: true,
    );
  } catch (_) {
    result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      allowMultiple: true,
    );
  }
  final paths = result?.files.map((f) => f.path).whereType<String>();
  return paths
      ?.where((path) => extensions
          .contains(p.extension(path).replaceFirst('.', '').toLowerCase()))
      .toList();
}

/// Imports `.lus` packs.
Future<void> importLusFiles(BuildContext context, AppDatabase db) =>
    runLusImport(
      context,
      pickFiles: () => pickImportFiles(const ['lus']),
      startImport: (path, bytes, options) => db.startImportFromLus(bytes,
          updateExisting: options.updateExisting),
    );

/// Imports Anki packages (`.apkg` decks and `.colpkg` collections; both are
/// merged into the library, nothing is replaced).
Future<void> importAnkiFiles(BuildContext context, AppDatabase db) async {
  final tempDir = (await getTemporaryDirectory()).path;
  if (!context.mounted) return;
  final fallbackTitle = AppLocalizations.of(context).flashcardFallbackTitle;
  final mediaDir = contentDir.path;
  return runLusImport(
    context,
    pickFiles: () => pickImportFiles(ankiPackageExtensions),
    startImport: (path, bytes, options) => db.startConvertedImport(
      _ankiPackageWork(bytes, tempDir, mediaDir, fallbackTitle),
      updateExisting: options.updateExisting,
    ),
  );
}

/// Imports text files in Anki's text format.
Future<void> importAnkiTextFiles(BuildContext context, AppDatabase db) {
  final fallbackTitle = AppLocalizations.of(context).flashcardFallbackTitle;
  return runLusImport(
    context,
    askAnswerType: true,
    pickFiles: () => pickImportFiles(ankiTextExtensions),
    startImport: (path, bytes, options) => db.startConvertedImport(
      _ankiTextWork(
          bytes, p.basename(path), options.typedAnswers, fallbackTitle),
      updateExisting: options.updateExisting,
    ),
  );
}

/// Exports content to an Anki `.apkg`. [loadContent] returns the content map
/// (`AppDatabase.export*ToJsonMap`). Questions Anki has no counterpart for
/// are listed first, and the user can still back out.
Future<void> exportToAnki(
  BuildContext context, {
  required Future<Map<String, dynamic>> Function() loadContent,
  required String defaultFileName,
  required String shareSubject,
}) async {
  final plan = planAnkiExport(await loadContent());
  if (!context.mounted) return;
  if (plan.skippedCount > 0 || plan.notes.isEmpty) {
    final go = await _confirmAnkiSkips(context, plan);
    if (go != true || !context.mounted) return;
  }
  final tempDir = (await getTemporaryDirectory()).path;
  if (!context.mounted) return;
  return runLusExport(
    context,
    defaultFileName: defaultFileName,
    shareSubject: shareSubject,
    extension: ExportFormat.anki.extension,
    mimeType: 'application/apkg',
    startEncode: () async {
      final media = <String, Uint8List>{};
      for (final name in plan.media) {
        final file = File(p.join(contentDir.path, name));
        if (await file.exists()) media[name] = await file.readAsBytes();
      }
      return CancellableLusEncode.run(_apkgWork(plan.notes, media, tempDir));
    },
  );
}

// The work sent to a background isolate is built here, in functions of their
// own: a closure carries its whole enclosing scope along, and the callers'
// scopes hold a BuildContext and the database, which cannot cross isolates.

Map<String, dynamic> Function() _ankiPackageWork(Uint8List bytes,
        String tempDir, String mediaDir, String fallbackTitle) =>
    () => convertAnkiPackage(
          bytes,
          tempDir: tempDir,
          mediaDir: mediaDir,
          fallbackTitle: fallbackTitle,
        );

Map<String, dynamic> Function() _ankiTextWork(Uint8List bytes,
        String fileName, bool typedAnswers, String fallbackTitle) =>
    () => convertAnkiText(
          utf8.decode(bytes, allowMalformed: true),
          fileName: fileName,
          typedAnswers: typedAnswers,
          fallbackTitle: fallbackTitle,
        );

Uint8List Function() _apkgWork(List<AnkiExportNote> notes,
        Map<String, Uint8List> media, String tempDir) =>
    () => buildApkg(notes, media, tempDir);

/// Lists what an Anki export leaves out. Returns true to export the rest;
/// with nothing left to export it only informs.
Future<bool?> _confirmAnkiSkips(BuildContext context, AnkiExportPlan plan) {
  final l10n = AppLocalizations.of(context);
  final lines = [
    for (final MapEntry(key: reason, value: count) in plan.skipped.entries)
      switch (reason) {
        AnkiSkipReason.mapRegion => l10n.ankiSkippedMap(count),
        AnkiSkipReason.imageClick => l10n.ankiSkippedImageClick(count),
        AnkiSkipReason.external => l10n.ankiSkippedExternal(count),
        AnkiSkipReason.occlusion => l10n.ankiSkippedOcclusion(count),
        AnkiSkipReason.unknown => l10n.ankiSkippedOther(count),
      },
  ];
  final nothing = plan.notes.isEmpty;
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(nothing ? l10n.ankiNothingToExport : l10n.ankiSkippedTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(nothing ? l10n.ankiNothingToExportBody : l10n.ankiSkippedBody),
          const SizedBox(height: 8),
          for (final line in lines) Text('• $line'),
        ],
      ),
      actions: nothing
          ? [
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.close),
              ),
            ]
          : [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(l10n.ankiExportAnyway),
              ),
            ],
    ),
  );
}
