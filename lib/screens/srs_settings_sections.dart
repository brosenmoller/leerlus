import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:intl/intl.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/fsrs_settings.dart';
import 'package:leerlus/services/review_log_service.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/utils/app_backup.dart';
import 'package:leerlus/utils/text_field_selection_fix.dart';
import 'package:leerlus/widgets/settings_slider_row.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

String algorithmLabel(SrsAlgorithm a, AppLocalizations l10n) => switch (a) {
      SrsAlgorithm.sm2 => l10n.srsAlgoSm2,
      SrsAlgorithm.fsrs => l10n.srsAlgoFsrs,
    };

/// A maximum interval slider value in years, as "9 mo" or "1 yr 6 mo".
String formatIntervalYears(double years, AppLocalizations l10n) {
  if (years < 1.0) return l10n.srsAlgoMonths((years * 12).round());
  final wholeYears = years.truncate();
  final months = ((years - wholeYears) * 12).round();
  if (months == 0) return l10n.srsAlgoYears(wholeYears);
  return '${l10n.srsAlgoYears(wholeYears)} ${l10n.srsAlgoMonths(months)}';
}

/// Explains both algorithms, so the choice is informed before the (heavy)
/// switch rather than after it.
Future<void> showAlgorithmInfo(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  final theme = Theme.of(context);
  Widget heading(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(text,
            style: theme.textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.bold)),
      );
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.srsAlgoInfoTitle),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            heading(l10n.srsAlgoFsrs),
            Text(l10n.srsAlgoInfoFsrs),
            const SizedBox(height: 16),
            heading(l10n.srsAlgoSm2),
            Text(l10n.srsAlgoInfoSm2),
            const SizedBox(height: 16),
            Text(l10n.srsAlgoInfoVerdict,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(fontStyle: FontStyle.italic)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(l10n.close),
        ),
      ],
    ),
  );
}

/// Asks before the switch to FSRS and, the first time, backs up the SRS data
/// it is about to start rewriting. Returns whether to go ahead.
Future<bool> confirmSwitchToFsrs(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.fsrsSwitchTitle),
      content: Text(l10n.fsrsSwitchBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(l10n.fsrsSwitchConfirm),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  try {
    if (!await AppBackup.hasPreFsrsBackup()) {
      await AppBackup.create(BackupReason.preFsrs);
      messenger.showSnackBar(SnackBar(content: Text(l10n.srsBackupCreated)));
    }
  } catch (e) {
    // No switch without the safety net.
    messenger.showSnackBar(SnackBar(content: Text(l10n.srsBackupFailed(e))));
    return false;
  }
  return true;
}

/// The FSRS knobs, shown in the SRS algorithm tile when FSRS is selected.
class FsrsSettingsPanel extends StatefulWidget {
  const FsrsSettingsPanel({super.key});

  @override
  State<FsrsSettingsPanel> createState() => _FsrsSettingsPanelState();
}

class _FsrsSettingsPanelState extends State<FsrsSettingsPanel> {
  /// The maximum interval slider runs in quarter years up to 3 years, and its
  /// last stop past that is "no limit".
  static const double _maxCapYears = 3.0;
  static const double _noLimitYears = 3.25;

  final _settings = SettingsService();
  late FsrsSettings _fsrs;
  late final TextEditingController _learning;
  late final TextEditingController _relearning;
  late final TextEditingController _params;
  bool _learningValid = true;
  bool _relearningValid = true;
  bool _paramsValid = true;

  @override
  void initState() {
    super.initState();
    _fsrs = _settings.fsrsSettings;
    _learning = TextEditingController(
        text: FsrsSettings.formatSteps(_fsrs.learningStepsMinutes));
    _relearning = TextEditingController(
        text: FsrsSettings.formatSteps(_fsrs.relearningStepsMinutes));
    _params = TextEditingController(
        text: _fsrs.parameters == null
            ? ''
            : FsrsSettings.formatParameters(_fsrs.parameters!));
  }

  @override
  void dispose() {
    _learning.dispose();
    _relearning.dispose();
    _params.dispose();
    super.dispose();
  }

  Future<void> _save(FsrsSettings updated) async {
    setState(() => _fsrs = updated);
    await _settings.setFsrsSettings(updated);
  }

  Future<void> _reset() async {
    await _settings.resetFsrsSettings();
    final fresh = _settings.fsrsSettings;
    setState(() {
      _fsrs = fresh;
      _learning.text = FsrsSettings.formatSteps(fresh.learningStepsMinutes);
      _relearning.text = FsrsSettings.formatSteps(fresh.relearningStepsMinutes);
      _learningValid = _relearningValid = true;
    });
  }

  Future<void> _saveParams() async {
    final text = _params.text.trim();
    final parsed = text.isEmpty ? null : FsrsSettings.parseParameters(text);
    if (text.isNotEmpty && parsed == null) {
      setState(() => _paramsValid = false);
      return;
    }
    await _settings.setFsrsParameters(parsed);
    setState(() {
      _paramsValid = true;
      _fsrs = _settings.fsrsSettings;
      _params.text =
          parsed == null ? '' : FsrsSettings.formatParameters(parsed);
    });
  }

  Widget _stepsField({
    required TextEditingController controller,
    required String label,
    required String description,
    required bool valid,
    required void Function(List<int> steps) onValid,
    required void Function(bool valid) setValid,
  }) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: TextField(
        controller: controller,
        onTap: collapseSelectionOnTap(controller),
        keyboardType: TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          helperText: description,
          helperMaxLines: 3,
          errorText: valid ? null : l10n.fsrsStepsInvalid,
          border: const OutlineInputBorder(),
        ),
        onChanged: (text) {
          final steps = FsrsSettings.parseSteps(text);
          setValid(steps != null);
          if (steps != null) onValid(steps);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSliderRow(
          key: ValueKey('retention_${_fsrs.desiredRetention}'),
          label: l10n.fsrsRetention,
          initialValue: _fsrs.desiredRetention,
          min: FsrsSettings.minDesiredRetention,
          max: FsrsSettings.maxDesiredRetention,
          divisions: 27,
          formatValue: (v) => '${(v * 100).round()}%',
          description: l10n.fsrsRetentionDesc,
          onChangeEnd: (v) => _save(_fsrs.copyWith(
              desiredRetention: double.parse(v.toStringAsFixed(2)))),
        ),
        _stepsField(
          controller: _learning,
          label: l10n.fsrsLearningSteps,
          description: l10n.fsrsLearningStepsDesc,
          valid: _learningValid,
          setValid: (v) => setState(() => _learningValid = v),
          onValid: (steps) =>
              _save(_fsrs.copyWith(learningStepsMinutes: steps)),
        ),
        _stepsField(
          controller: _relearning,
          label: l10n.fsrsRelearningSteps,
          description: l10n.fsrsRelearningStepsDesc,
          valid: _relearningValid,
          setValid: (v) => setState(() => _relearningValid = v),
          onValid: (steps) =>
              _save(_fsrs.copyWith(relearningStepsMinutes: steps)),
        ),
        const SizedBox(height: 8),
        SettingsSliderRow(
          key: ValueKey('fsrsMaxInterval_${_fsrs.maxIntervalDays}'),
          label: l10n.srsAlgoMaxInterval,
          initialValue: _fsrs.maxIntervalDays == null
              ? _noLimitYears
              : ((_fsrs.maxIntervalDays! / 365.0 * 4).round() / 4.0)
                  .clamp(0.25, _maxCapYears),
          min: 0.25,
          max: _noLimitYears,
          divisions: 12,
          formatValue: (v) => v > _maxCapYears
              ? l10n.fsrsMaxIntervalNoLimit
              : formatIntervalYears(v, l10n),
          description: l10n.fsrsMaxIntervalDesc,
          onChangeEnd: (v) => _save(_fsrs.withMaxInterval(
              v > _maxCapYears ? null : (v * 365).round())),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: TextField(
            controller: _params,
            onTap: collapseSelectionOnTap(_params),
            minLines: 1,
            maxLines: 4,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            decoration: InputDecoration(
              labelText:
                  '${l10n.fsrsParameters}: ${_fsrs.parameters == null ? l10n.fsrsParametersDefault : l10n.fsrsParametersCustom}',
              helperText: l10n.fsrsParametersDesc,
              helperMaxLines: 3,
              hintText: FsrsSettings.formatParameters(
                  _fsrs.effectiveParameters.take(3).toList()),
              errorText: _paramsValid ? null : l10n.fsrsParametersInvalid,
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                tooltip: l10n.save,
                icon: const Icon(Icons.check),
                onPressed: _saveParams,
              ),
            ),
            onSubmitted: (_) => _saveParams(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: OutlinedButton.icon(
            icon: const Icon(Icons.restore),
            label: Text(l10n.srsAlgoResetDefaults),
            onPressed: _reset,
          ),
        ),
      ],
    );
  }
}

/// Backups of everything except media, and the review history export.
class SrsDataCard extends StatefulWidget {
  const SrsDataCard({super.key});

  @override
  State<SrsDataCard> createState() => _SrsDataCardState();
}

class _SrsDataCardState extends State<SrsDataCard> {
  late Future<List<BackupInfo>> _backups = AppBackup.list();
  bool _busy = false;

  void _reload() => setState(() => _backups = AppBackup.list());

  String _reasonLabel(BackupInfo b, AppLocalizations l10n) {
    final reason = switch (b.reason) {
      BackupReason.manual => l10n.srsBackupReasonManual,
      BackupReason.preFsrs => l10n.srsBackupReasonPreFsrs,
      BackupReason.preRestore => l10n.srsBackupReasonPreRestore,
    };
    return b.full ? reason : '$reason (${l10n.backupSrsOnly})';
  }

  Future<void> _backupNow() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await AppBackup.create(BackupReason.manual);
      messenger.showSnackBar(SnackBar(content: Text(l10n.srsBackupCreated)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.srsBackupFailed(e))));
    }
    if (mounted) setState(() => _busy = false);
    _reload();
  }

  Future<bool> _confirm(String title, String? body, String action) async {
    final l10n = AppLocalizations.of(context);
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(title),
            content: body == null ? null : Text(body),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(action),
              ),
            ],
          ),
        ) ==
        true;
  }

  Future<void> _restore(BackupInfo backup) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (!await _confirm(l10n.srsBackupRestoreTitle, l10n.srsBackupRestoreBody,
        l10n.srsBackupRestore)) {
      return;
    }
    setState(() => _busy = true);
    try {
      await AppBackup.scheduleRestore(backup);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.srsBackupFailed(e))));
      if (mounted) setState(() => _busy = false);
      _reload();
      return;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.backupRestartTitle),
        content: Text(l10n.backupRestartBody),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.backupRestartClose),
          ),
        ],
      ),
    );
    // Everything is written to disk before the files are swapped at the next
    // launch.
    await Hive.close();
    await AppDatabase.instance.close();
    exit(0);
  }

  Future<void> _delete(BackupInfo backup) async {
    final l10n = AppLocalizations.of(context);
    if (!await _confirm(l10n.srsBackupDeleteTitle, null, l10n.delete)) return;
    await AppBackup.delete(backup);
    _reload();
  }

  Future<void> _exportHistory() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final isDesktop = Platform.isWindows || Platform.isMacOS || Platform.isLinux;
    final stamp = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final fileName = 'leerlus_review_history_$stamp.csv';
    try {
      String destPath;
      if (isDesktop) {
        final chosen = await FilePicker.platform.saveFile(
          dialogTitle: l10n.exportSaveDialogTitle,
          fileName: fileName,
          initialDirectory: SettingsService().lastExportDirectory,
          type: FileType.custom,
          allowedExtensions: ['csv'],
        );
        if (chosen == null) return;
        destPath =
            chosen.toLowerCase().endsWith('.csv') ? chosen : '$chosen.csv';
        await SettingsService().setLastExportDirectory(p.dirname(destPath));
      } else {
        destPath = p.join((await getTemporaryDirectory()).path, fileName);
      }
      await File(destPath).writeAsString(ReviewLogService().toCsv());
      if (isDesktop) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.exportedTo(destPath))));
      } else {
        await SharePlus.instance.share(ShareParams(
          files: [XFile(destPath, mimeType: 'text/csv')],
          subject: l10n.reviewHistoryShareSubject,
        ));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.exportFailed(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final logCount = ReviewLogService().length;
    return ExpansionTile(
      leading: const Icon(Icons.history),
      title: Text(l10n.srsDataSectionTitle),
      subtitle: Text(l10n.srsDataSectionSubtitle),
      childrenPadding: const EdgeInsets.only(bottom: 12),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: OutlinedButton.icon(
            icon: const Icon(Icons.save_alt),
            label: Text(l10n.srsBackupNow),
            onPressed: _busy ? null : _backupNow,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text(
            l10n.backupContentsNote(AppBackup.keep),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        FutureBuilder<List<BackupInfo>>(
          future: _backups,
          builder: (context, snap) {
            final backups = snap.data;
            if (backups == null) return const SizedBox(height: 8);
            if (backups.isEmpty) {
              return ListTile(dense: true, title: Text(l10n.srsBackupsEmpty));
            }
            return Column(children: [
              for (final b in backups)
                ListTile(
                  // The date leads: it is what tells backups apart.
                  title: Text(
                    DateFormat.yMMMMEEEEd(locale).add_Hm().format(b.createdAt),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(l10n.backupDetails(
                    _reasonLabel(b, l10n),
                    b.cardCount,
                    algorithmLabel(b.algorithm, l10n),
                  )),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    TextButton(
                      onPressed: _busy ? null : () => _restore(b),
                      child: Text(l10n.srsBackupRestore),
                    ),
                    IconButton(
                      tooltip: l10n.delete,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _delete(b),
                    ),
                  ]),
                ),
            ]);
          },
        ),
        const Divider(indent: 16, endIndent: 16),
        ListTile(
          leading: const Icon(Icons.table_chart_outlined),
          title: Text(l10n.reviewHistoryExport),
          subtitle: Text(l10n.reviewHistoryCount(logCount)),
          enabled: logCount > 0,
          onTap: _exportHistory,
        ),
      ],
    );
  }
}
