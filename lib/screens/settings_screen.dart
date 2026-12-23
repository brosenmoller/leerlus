import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/effects_level.dart';
import 'package:leerlus/models/fsrs_settings.dart';
import 'package:leerlus/models/map_border_mode.dart';
import 'package:leerlus/models/session_progress_style.dart';
import 'package:leerlus/models/srs_settings.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:leerlus/screens/content_management_screen.dart';
import 'package:leerlus/screens/srs_settings_sections.dart';
import 'package:leerlus/screens/sync_screen.dart';
import 'package:leerlus/services/favorites_service.dart';
import 'package:leerlus/services/notification_service.dart';
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/services/srs_service.dart';
import 'package:leerlus/services/streak_service.dart';
import 'package:leerlus/utils/language_data.dart';
import 'package:leerlus/widgets/effects/effects.dart';
import 'package:leerlus/widgets/settings_slider_row.dart';

class SettingsScreen extends StatefulWidget {
  final AppDatabase db;

  const SettingsScreen({super.key, required this.db});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final SrsService _srsService = SrsService();
  final SettingsService _settings = SettingsService();
  final StreakService _streak = StreakService();
  final NotificationService _notifs = NotificationService();

  late SrsSettings _srs;
  late SrsAlgorithm _algorithm;
  late bool _streakEnabled;
  late bool _notifsEnabled;
  bool _notifsBlocked = false;
  late TimeOfDay _notifTime;
  late bool _notifsSound;
  late bool _notifsVibration;
  late EffectsLevel _effectsLevel;
  late bool _mapOnline;
  late MapBorderMode _mapBorderMode;
  late int _mapBorderMisses;
  late int _leechThreshold;
  late SessionProgressStyle _progressStyle;
  late int _typoTolerance;

  /// Quick-review batch size; 0 means unlimited (feature off).
  late int _batchSize;
  late bool _newCardLimitEnabled;
  late int _newCardLimit;
  late final TextEditingController _defaultLangController;
  final FocusNode _defaultLangFocusNode = FocusNode();
  String? _defaultLangCode;
  String? _version;

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((info) {
      if (mounted) setState(() => _version = info.version);
    });
    _srs = _settings.srsSettings;
    _algorithm = _settings.srsAlgorithm;
    _streakEnabled = _streak.streakEnabled;
    _notifsEnabled = _streak.notifsEnabled;
    _notifTime = TimeOfDay(hour: _streak.notifsHour, minute: _streak.notifsMinute);
    _notifsSound = _streak.notifsSound;
    _notifsVibration = _streak.notifsVibration;
    _effectsLevel = _settings.effectsLevel;
    _mapOnline = _settings.mapOnline;
    _mapBorderMode = _settings.mapBorderMode;
    _mapBorderMisses = _settings.mapBorderMisses;
    _leechThreshold = _settings.leechThreshold;
    _progressStyle = _settings.sessionProgressStyle;
    _typoTolerance = _settings.typoTolerance;
    _batchSize = _settings.srsBatchSize;
    _newCardLimitEnabled = _settings.newCardLimitEnabled;
    _newCardLimit = _settings.srsNewCardLimit;
    _defaultLangCode = _settings.defaultQuizLanguageCode;
    _defaultLangController = TextEditingController(
      text: codeToDisplay(_defaultLangCode),
    );
    _defaultLangFocusNode.addListener(() {
      if (_defaultLangFocusNode.hasFocus) {
        _defaultLangController.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _defaultLangController.text.length,
        );
      }
    });
    _checkNotifPermission();
  }

  /// Detects the case where reminders are enabled in-app but the OS has
  /// notifications blocked (so scheduled reminders are silently dropped).
  Future<void> _checkNotifPermission() async {
    if (!_notifs.isSupported || !_notifsEnabled) return;
    final ok = await _notifs.hasPermission();
    if (mounted && _notifsBlocked != !ok) {
      setState(() => _notifsBlocked = !ok);
    }
  }

  /// Shown when permission was permanently denied or revoked: explains the
  /// situation and offers to open the system app-settings screen.
  Future<void> _showNotifBlockedDialog() async {
    final l10n = AppLocalizations.of(context);
    final open = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.streakNotifsBlockedTitle),
        content: Text(l10n.streakNotifsBlockedBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.streakNotifsOpenSettings),
          ),
        ],
      ),
    );
    if (open == true) await _notifs.openSettings();
  }

  @override
  void dispose() {
    _defaultLangController.dispose();
    _defaultLangFocusNode.dispose();
    super.dispose();
  }

  Future<void> _saveSrs(SrsSettings updated) async {
    setState(() => _srs = updated);
    await _settings.setSrsSettings(updated);
  }

  static String _formatMinutes(int minutes, AppLocalizations l10n) {
    if (minutes < 60) return l10n.durationMinutes(minutes);
    final rest = minutes % 60;
    final hours = l10n.durationHours(minutes ~/ 60);
    return rest == 0 ? hours : '$hours ${l10n.durationMinutes(rest)}';
  }

  Future<void> _resetSrs() async {
    await _settings.resetSrsSettings();
    setState(() => _srs = const SrsSettings());
  }

  Future<void> _setAlgorithm(SrsAlgorithm algorithm) async {
    if (algorithm == _algorithm) return;
    if (algorithm == SrsAlgorithm.fsrs && !await confirmSwitchToFsrs(context)) {
      return;
    }
    await _settings.setSrsAlgorithm(algorithm);
    if (mounted) setState(() => _algorithm = algorithm);
  }

  /// Lists every effects level by name with what it adds.
  void _showEffectsInfo(AppLocalizations l10n) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.effectsInfoTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final level in EffectsLevel.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text.rich(TextSpan(children: [
                    TextSpan(
                      text: '${effectsLevelName(level, l10n)}: ',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    TextSpan(text: effectsLevelDescription(level, l10n)),
                  ])),
                ),
              Text(l10n.effectsInfoCumulative,
                  style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(MaterialLocalizations.of(context).okButtonLabel),
          ),
        ],
      ),
    );
  }

  Widget _algorithmPicker(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(l10n.srsAlgoChoice,
                    style: Theme.of(context).textTheme.bodyMedium),
              ),
              IconButton(
                icon: const Icon(Icons.info_outline, size: 20),
                tooltip: l10n.srsAlgoInfoTooltip,
                visualDensity: VisualDensity.compact,
                onPressed: () => showAlgorithmInfo(context),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SegmentedButton<SrsAlgorithm>(
            segments: [
              for (final a in SrsAlgorithm.values)
                ButtonSegment(value: a, label: Text(algorithmLabel(a, l10n))),
            ],
            selected: {_algorithm},
            onSelectionChanged: (s) => _setAlgorithm(s.single),
          ),
        ],
      ),
    );
  }

  /// The SM-2 knobs, apart from the maximum interval slider in the tile.
  List<Widget> _sm2Sliders(AppLocalizations l10n) => [
      SettingsSliderRow(
        key: ValueKey('hardStart_${_srs.hardStartMinutes}'),
        label: l10n.srsAlgoHardStart,
        initialValue: _srs.hardStartMinutes.toDouble(),
        min: 5,
        max: 120,
        divisions: 23,
        formatValue: (v) => _formatMinutes(v.round(), l10n),
        description: l10n.srsAlgoHardStartDesc,
        onChangeEnd: (v) =>
            _saveSrs(_srs.copyWith(hardStartMinutes: v.round())),
      ),
      SettingsSliderRow(
        key: ValueKey('goodStart_${_srs.goodStartDays}'),
        label: l10n.srsAlgoGoodStart,
        initialValue: _srs.goodStartDays.toDouble(),
        min: 1,
        max: 5,
        divisions: 4,
        formatValue: (v) => l10n.durationDays(v.round()),
        description: l10n.srsAlgoGoodStartDesc,
        onChangeEnd: (v) =>
            _saveSrs(_srs.copyWith(goodStartDays: v.round())),
      ),
      SettingsSliderRow(
        key: ValueKey('easyStart_${_srs.easyStartDays}'),
        label: l10n.srsAlgoEasyStart,
        initialValue: _srs.easyStartDays.toDouble(),
        min: 2,
        max: 10,
        divisions: 8,
        formatValue: (v) => l10n.durationDays(v.round()),
        description: l10n.srsAlgoEasyStartDesc,
        onChangeEnd: (v) =>
            _saveSrs(_srs.copyWith(easyStartDays: v.round())),
      ),
      SettingsSliderRow(
        key: ValueKey('lapse_${_srs.lapseMultiplier}'),
        label: l10n.srsAlgoLapseMultiplier,
        initialValue: _srs.lapseMultiplier,
        min: 0.05,
        max: 0.75,
        divisions: 14,
        formatValue: (v) => v.toStringAsFixed(2),
        description: l10n.srsAlgoLapseDesc,
        onChangeEnd: (v) => _saveSrs(
          _srs.copyWith(lapseMultiplier: double.parse(v.toStringAsFixed(2))),
        ),
      ),
      SettingsSliderRow(
        key: ValueKey('again_${_srs.easeAgain}'),
        label: l10n.srsAlgoAgainPenalty,
        initialValue: _srs.easeAgain,
        min: -0.50,
        max: -0.05,
        divisions: 9,
        formatValue: (v) => v.toStringAsFixed(2),
        description: l10n.srsAlgoAgainDesc,
        onChangeEnd: (v) => _saveSrs(
          _srs.copyWith(easeAgain: double.parse(v.toStringAsFixed(2))),
        ),
      ),
      SettingsSliderRow(
        key: ValueKey('hard_${_srs.easeHard}'),
        label: l10n.srsAlgoHardPenalty,
        initialValue: _srs.easeHard,
        min: -0.50,
        max: -0.05,
        divisions: 9,
        formatValue: (v) => v.toStringAsFixed(2),
        description: l10n.srsAlgoHardDesc,
        onChangeEnd: (v) => _saveSrs(
          _srs.copyWith(easeHard: double.parse(v.toStringAsFixed(2))),
        ),
      ),
      SettingsSliderRow(
        key: ValueKey('good_${_srs.easeGood}'),
        label: l10n.srsAlgoGoodAdjust,
        initialValue: _srs.easeGood,
        min: -0.05,
        max: 0.10,
        divisions: 15,
        formatValue: (v) {
          final s = v.toStringAsFixed(2);
          return v > 0 ? '+$s' : s;
        },
        description: l10n.srsAlgoGoodDesc,
        onChangeEnd: (v) => _saveSrs(
          _srs.copyWith(easeGood: double.parse(v.toStringAsFixed(2))),
        ),
      ),
      SettingsSliderRow(
        key: ValueKey('easy_${_srs.easeEasy}'),
        label: l10n.srsAlgoEasyBonus,
        initialValue: _srs.easeEasy,
        min: 0.05,
        max: 0.50,
        divisions: 9,
        formatValue: (v) => '+${v.toStringAsFixed(2)}',
        description: l10n.srsAlgoEasyDesc,
        onChangeEnd: (v) => _saveSrs(
          _srs.copyWith(easeEasy: double.parse(v.toStringAsFixed(2))),
        ),
      ),
      SettingsSliderRow(
        key: ValueKey('hardMult_${_srs.hardMultiplier}'),
        label: l10n.srsAlgoHardMultiplier,
        initialValue: _srs.hardMultiplier,
        min: 0.2,
        max: 0.9,
        divisions: 14,
        formatValue: (v) => '×${v.toStringAsFixed(2)}',
        description: l10n.srsAlgoHardMultiplierDesc,
        onChangeEnd: (v) => _saveSrs(
          _srs.copyWith(hardMultiplier: double.parse(v.toStringAsFixed(2))),
        ),
      ),
      SettingsSliderRow(
        key: ValueKey('easyMult_${_srs.easyBonus}'),
        label: l10n.srsAlgoEasyMultiplier,
        initialValue: _srs.easyBonus,
        min: 1.0,
        max: 2.0,
        divisions: 10,
        formatValue: (v) => '×${v.toStringAsFixed(1)}',
        description: l10n.srsAlgoEasyMultiplierDesc,
        onChangeEnd: (v) => _saveSrs(
          _srs.copyWith(easyBonus: double.parse(v.toStringAsFixed(1))),
        ),
      ),
      SettingsSliderRow(
        key: ValueKey('initial_${_srs.initialEase}'),
        label: l10n.srsAlgoInitialEase,
        initialValue: _srs.initialEase,
        min: 1.3,
        max: 3.0,
        divisions: 17,
        formatValue: (v) => v.toStringAsFixed(1),
        description: l10n.srsAlgoInitialEaseDesc,
        onChangeEnd: (v) => _saveSrs(
          _srs.copyWith(initialEase: double.parse(v.toStringAsFixed(1))),
        ),
      ),
      ];


  Future<void> _confirmWipe() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Wipe all content?'),
        content: const Text(
            'This deletes every folder, quiz, question, SRS record, and '
            'favorite. Content cannot be recovered. Re-import packs from '
            'the Content Packs screen afterwards.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Wipe'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    await widget.db.wipeAllContent();
    await SrsService().resetAll();
    await FavoritesService().clearAll();
    await QuestionService().refresh();

    messenger.showSnackBar(
      const SnackBar(content: Text('All content wiped.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      // Not a lazy ListView: on Windows, children being built and disposed
      // while scrolling trips the accessibility bridge ("Failed to update
      // ui::AXTree ... Nodes left pending"). The page is short enough to
      // build in one go.
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Language ──────────────────────────────────────────
                DropdownButtonFormField<String?>(
                  initialValue: _settings.languageCode,
                  decoration: InputDecoration(
                    labelText: l10n.settingsLanguage,
                    border: const OutlineInputBorder(),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: Text(l10n.settingsLanguageSystem),
                    ),
                    DropdownMenuItem(
                      value: 'en',
                      child: Text(l10n.settingsLanguageEnglish),
                    ),
                    DropdownMenuItem(
                      value: 'nl',
                      child: Text(l10n.settingsLanguageDutch),
                    ),
                  ],
                  onChanged: (code) async {
                    await _settings.setLanguageCode(code);
                    await _streak.refreshReminder();
                    if (mounted) setState(() {});
                  },
                ),
                const SizedBox(height: 16),

                // ── Theme ─────────────────────────────────────────────
                DropdownButtonFormField<ThemeMode>(
                  initialValue: _settings.themeMode,
                  decoration: InputDecoration(
                    labelText: l10n.settingsTheme,
                    border: const OutlineInputBorder(),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: ThemeMode.system,
                      child: Text(l10n.settingsThemeSystem),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.light,
                      child: Text(l10n.settingsThemeLight),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.dark,
                      child: Text(l10n.settingsThemeDark),
                    ),
                  ],
                  onChanged: (mode) async {
                    if (mode == null) return;
                    await _settings.setThemeMode(mode);
                    if (mounted) setState(() {});
                  },
                ),
                const SizedBox(height: 16),

                // ── Default quiz language ─────────────────────────────
                DropdownMenu<String>(
                  controller: _defaultLangController,
                  focusNode: _defaultLangFocusNode,
                  expandedInsets: EdgeInsets.zero,
                  menuHeight: MediaQuery.sizeOf(context).height * 0.4,
                  enableFilter: true,
                  requestFocusOnTap: true,
                  label: Text(l10n.settingsDefaultQuizLanguage),
                  inputDecorationTheme: const InputDecorationTheme(
                    border: OutlineInputBorder(),
                    isDense: false,
                  ),
                  dropdownMenuEntries: [
                    DropdownMenuEntry<String>(
                      value: '',
                      label: l10n.settingsDefaultQuizLanguageNone,
                    ),
                    ...kLanguages.map((l) => DropdownMenuEntry<String>(
                          value: l.code,
                          label: l.display,
                        )),
                  ],
                  onSelected: (code) async {
                    final effectiveCode = (code == null || code.isEmpty) ? null : code;
                    setState(() => _defaultLangCode = effectiveCode);
                    await _settings.setDefaultQuizLanguageCode(effectiveCode);
                    _defaultLangController.text = codeToDisplay(effectiveCode);
                  },
                ),
                const SizedBox(height: 12),

                // ── Sync ─────────────────────────────────────────────
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.sync_rounded),
                  title: Text(l10n.navSync),
                  subtitle: Text(l10n.navSyncSubtitle),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => SyncScreen(db: widget.db)),
                  ),
                ),

                // ── Content Library ───────────────────────────────────
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.perm_media_outlined),
                  title: Text(l10n.contentLibraryTitle),
                  subtitle: Text(l10n.contentLibrarySubtitle),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ContentManagementScreen(db: widget.db),
                    ),
                  ),
                ),
                const Divider(),
                const SizedBox(height: 8),

                // ── Dev: wipe all content ────────────────────────────
                if (kDebugMode) ...[
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.delete_forever),
                    label: const Text('Wipe all content (dev)'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      textStyle: const TextStyle(fontSize: 18),
                    ),
                    onPressed: _confirmWipe,
                  ),
                  const Divider(),
                ],

                // ── Typo tolerance ───────────────────────────────────
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  clipBehavior: Clip.hardEdge,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: SettingsSliderRow(
                      key: ValueKey('typo_$_typoTolerance'),
                      label: l10n.settingsTypoTolerance,
                      initialValue: _typoTolerance.toDouble(),
                      min: 0,
                      max: 5,
                      divisions: 5,
                      formatValue: (v) => v.round() == 0
                          ? l10n.settingsTypoToleranceOff
                          : l10n.settingsTypoToleranceValue(v.round()),
                      description: l10n.settingsTypoToleranceDesc,
                      onChangeEnd: (v) async {
                        setState(() => _typoTolerance = v.round());
                        await _settings.setTypoTolerance(_typoTolerance);
                      },
                    ),
                  ),
                ),

                // ── Quick review ─────────────────────────────────────
                // Deliberately outside the SRS Algorithm ExpansionTile below:
                // that tile is collapsed by default and full of ease-factor knobs,
                // while this is a setting users are meant to find and change.
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  clipBehavior: Clip.hardEdge,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: SettingsSliderRow(
                      key: ValueKey('batch_$_batchSize'),
                      label: l10n.settingsQuickReviewSize,
                      // The rightmost stop (55) is "Unlimited", stored as 0.
                      initialValue: (_batchSize == 0 ? 55 : _batchSize).toDouble(),
                      min: 5,
                      max: 55,
                      divisions: 10,
                      formatValue: (v) => v.round() > 50
                          ? l10n.settingsQuickReviewSizeUnlimited
                          : l10n.srsQuestionCount(v.round()),
                      description: l10n.settingsQuickReviewSizeDesc,
                      onChangeEnd: (v) async {
                        setState(() => _batchSize = v.round() > 50 ? 0 : v.round());
                        await _settings.setSrsBatchSize(_batchSize);
                      },
                    ),
                  ),
                ),

                // ── New-question limit ───────────────────────────────
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  clipBehavior: Clip.hardEdge,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      children: [
                        SwitchListTile(
                          title: Text(l10n.settingsNewCardLimitToggle),
                          subtitle: Text(l10n.settingsNewCardLimitToggleDesc),
                          value: _newCardLimitEnabled,
                          onChanged: (v) async {
                            setState(() => _newCardLimitEnabled = v);
                            await _settings.setNewCardLimitEnabled(v);
                            // Off releases the whole queue; on starts queueing
                            // only for cards enrolled from now on.
                            await SrsService().releaseNewCards();
                          },
                        ),
                        if (_newCardLimitEnabled)
                          SettingsSliderRow(
                            key: ValueKey('newcards_$_newCardLimit'),
                            label: l10n.settingsNewCardLimit,
                            initialValue: _newCardLimit.toDouble(),
                            min: 1,
                            max: 50,
                            divisions: 49,
                            formatValue: (v) => l10n.srsQuestionCount(v.round()),
                            description: l10n.settingsNewCardLimitDesc,
                            onChangeEnd: (v) async {
                              setState(() => _newCardLimit = v.round());
                              await _settings.setSrsNewCardLimit(_newCardLimit);
                              await SrsService().releaseNewCards();
                            },
                          ),
                      ],
                    ),
                  ),
                ),

                // ── Leech threshold ──────────────────────────────────
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  clipBehavior: Clip.hardEdge,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: SettingsSliderRow(
                      key: ValueKey('leech_$_leechThreshold'),
                      label: l10n.settingsLeechThreshold,
                      // The leftmost stop (0) turns leech detection off.
                      initialValue: _leechThreshold.toDouble(),
                      min: 0,
                      max: 20,
                      divisions: 20,
                      formatValue: (v) => v.round() == 0
                          ? l10n.settingsLeechThresholdOff
                          : l10n.settingsLeechThresholdValue(v.round()),
                      description: l10n.settingsLeechThresholdDesc,
                      onChangeEnd: (v) async {
                        setState(() => _leechThreshold = v.round());
                        await _settings.setLeechThreshold(_leechThreshold);
                      },
                    ),
                  ),
                ),

                // ── Map background ───────────────────────────────────
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                      '${l10n.settingsMapBackground}: ${_mapOnline ? l10n.mapBackgroundOnline : l10n.mapBackgroundOffline}'),
                  subtitle: Text(l10n.settingsMapBackgroundDesc),
                  value: _mapOnline,
                  onChanged: (v) async {
                    await _settings.setMapOnline(v);
                    setState(() => _mapOnline = v);
                  },
                ),
                const SizedBox(height: 8),

                // ── Map borders in SRS ───────────────────────────────
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  clipBehavior: Clip.hardEdge,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          child: DropdownButtonFormField<MapBorderMode>(
                            initialValue: _mapBorderMode,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: l10n.settingsMapBorders,
                              helperText: _mapBorderMode == MapBorderMode.mixed
                                  ? l10n.mapBordersMixedDesc
                                  : l10n.settingsMapBordersDesc,
                              helperMaxLines: 3,
                              border: const OutlineInputBorder(),
                            ),
                            items: [
                              DropdownMenuItem(
                                value: MapBorderMode.mixed,
                                child: Text(l10n.mapBordersMixed),
                              ),
                              DropdownMenuItem(
                                value: MapBorderMode.always,
                                child: Text(l10n.mapBordersAlways),
                              ),
                              DropdownMenuItem(
                                value: MapBorderMode.never,
                                child: Text(l10n.mapBordersNever),
                              ),
                            ],
                            onChanged: (v) async {
                              if (v == null) return;
                              setState(() => _mapBorderMode = v);
                              await _settings.setMapBorderMode(v);
                            },
                          ),
                        ),
                        if (_mapBorderMode == MapBorderMode.mixed)
                          SettingsSliderRow(
                            key: ValueKey('mapmisses_$_mapBorderMisses'),
                            label: l10n.settingsMapBorderMisses,
                            initialValue: _mapBorderMisses.toDouble(),
                            min: 1,
                            max: 5,
                            divisions: 4,
                            formatValue: (v) =>
                                l10n.settingsMapBorderMissesValue(v.round()),
                            description: l10n.settingsMapBorderMissesDesc,
                            onChangeEnd: (v) async {
                              setState(() => _mapBorderMisses = v.round());
                              await _settings
                                  .setMapBorderMisses(_mapBorderMisses);
                            },
                          ),
                      ],
                    ),
                  ),
                ),

                // ── Effects ──────────────────────────────────────────
                DropdownButtonFormField<EffectsLevel>(
                  initialValue: _effectsLevel,
                  decoration: InputDecoration(
                    labelText: l10n.settingsEffects,
                    helperText: effectsLevelDescription(_effectsLevel, l10n),
                    helperMaxLines: 2,
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.info_outline, size: 20),
                      tooltip: l10n.effectsInfoTitle,
                      onPressed: () => _showEffectsInfo(l10n),
                    ),
                  ),
                  items: [
                    for (final level in EffectsLevel.values)
                      DropdownMenuItem(
                        value: level,
                        child: Text(effectsLevelName(level, l10n)),
                      ),
                  ],
                  onChanged: (level) async {
                    if (level == null) return;
                    await _settings.setEffectsLevel(level);
                    if (mounted) setState(() => _effectsLevel = level);
                  },
                ),
                const SizedBox(height: 16),

                // ── Session progress indicator ────────────────────────
                DropdownButtonFormField<SessionProgressStyle>(
                  initialValue: _progressStyle,
                  decoration: InputDecoration(
                    labelText: l10n.settingsSessionProgress,
                    helperText: l10n.settingsSessionProgressSubtitle,
                    border: const OutlineInputBorder(),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: SessionProgressStyle.bar,
                      child: Text(l10n.settingsSessionProgressBar),
                    ),
                    DropdownMenuItem(
                      value: SessionProgressStyle.number,
                      child: Text(l10n.settingsSessionProgressNumber),
                    ),
                    DropdownMenuItem(
                      value: SessionProgressStyle.none,
                      child: Text(l10n.settingsSessionProgressNone),
                    ),
                  ],
                  onChanged: (style) async {
                    if (style == null) return;
                    await _settings.setSessionProgressStyle(style);
                    if (mounted) setState(() => _progressStyle = style);
                  },
                ),
                const SizedBox(height: 16),

                // ── Streak ───────────────────────────────────────────
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  clipBehavior: Clip.hardEdge,
                  child: ExpansionTile(
                    leading: const Icon(Icons.local_fire_department),
                    title: Text(l10n.streakSectionTitle),
                    subtitle: ValueListenableBuilder<StreakState>(
                      valueListenable: _streak.streakNotifier,
                      builder: (context, state, _) => Text(
                        state.streakEnabled && state.streakCount > 0
                            ? l10n.streakCount(state.streakCount)
                            : l10n.streakEnabledSubtitle,
                      ),
                    ),
                    childrenPadding: const EdgeInsets.only(bottom: 12),
                    children: [
                      SwitchListTile(
                        title: Text(l10n.streakEnabledToggle),
                        value: _streakEnabled,
                        onChanged: (v) async {
                          await _streak.setStreakEnabled(v);
                          setState(() => _streakEnabled = v);
                        },
                      ),
                      if (_streakEnabled) ...[
                        if (_notifs.isSupported) ...[
                          SwitchListTile(
                            title: Text(l10n.streakNotifsToggle),
                            subtitle: Text(l10n.streakNotifsSubtitle),
                            value: _notifsEnabled,
                            onChanged: (v) async {
                              if (v) {
                                final result = await _notifs.ensurePermission();
                                if (!context.mounted) return;
                                if (result == NotifPermission.permanentlyDenied) {
                                  await _showNotifBlockedDialog();
                                  return;
                                }
                                if (result != NotifPermission.granted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content:
                                          Text(l10n.streakNotifsPermissionDenied),
                                    ),
                                  );
                                  return;
                                }
                              }
                              await _streak.setNotifsEnabled(v);
                              if (mounted) {
                                setState(() {
                                  _notifsEnabled = v;
                                  _notifsBlocked = false;
                                });
                              }
                            },
                          ),
                          if (_notifsEnabled && _notifsBlocked)
                            ListTile(
                              leading: Icon(
                                Icons.warning_amber_rounded,
                                color: Theme.of(context).colorScheme.error,
                              ),
                              title: Text(l10n.streakNotifsBlockedWarning),
                              onTap: _showNotifBlockedDialog,
                            ),
                          if (_notifsEnabled)
                            ListTile(
                              title: Text(l10n.streakNotifsTime),
                              trailing: Text(
                                _notifTime.format(context),
                                style: Theme.of(context).textTheme.bodyLarge,
                              ),
                              onTap: () async {
                                final picked = await showTimePicker(
                                  context: context,
                                  initialTime: _notifTime,
                                );
                                if (picked == null || !mounted) return;
                                await _streak.setNotifTime(picked.hour, picked.minute);
                                setState(() => _notifTime = picked);
                              },
                            ),
                          if (_notifsEnabled)
                            Theme(
                              data: Theme.of(context)
                                  .copyWith(dividerColor: Colors.transparent),
                              child: ExpansionTile(
                                tilePadding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                leading: const Icon(Icons.notifications_outlined),
                                title: Text(l10n.streakNotifsOptions),
                                childrenPadding:
                                    const EdgeInsets.only(bottom: 8),
                                children: [
                                  SwitchListTile(
                                    title: Text(l10n.streakNotifsSound),
                                    subtitle: Text(l10n.streakNotifsSoundSubtitle),
                                    value: _notifsSound,
                                    onChanged: (v) async {
                                      await _streak.setNotifsSound(v);
                                      if (mounted) {
                                        setState(() => _notifsSound = v);
                                      }
                                    },
                                  ),
                                  SwitchListTile(
                                    title: Text(l10n.streakNotifsVibration),
                                    subtitle:
                                        Text(l10n.streakNotifsVibrationSubtitle),
                                    value: _notifsVibration,
                                    onChanged: (v) async {
                                      await _streak.setNotifsVibration(v);
                                      if (mounted) {
                                        setState(() => _notifsVibration = v);
                                      }
                                    },
                                  ),
                                  ListTile(
                                    leading: const Icon(
                                        Icons.notification_add_outlined),
                                    title: Text(l10n.streakNotifsTest),
                                    subtitle: Text(l10n.streakNotifsTestSubtitle),
                                    onTap: () async {
                                      final messenger =
                                          ScaffoldMessenger.of(context);
                                      final error =
                                          await _notifs.sendTestNotification(
                                        title: 'Leerlus',
                                        body: l10n.streakNotifsTestBody,
                                        sound: _notifsSound,
                                        vibration: _notifsVibration,
                                      );
                                      messenger.showSnackBar(SnackBar(
                                        content: Text(error == null
                                            ? l10n.streakNotifsTestSent
                                            : l10n.streakNotifsTestFailed(error)),
                                      ));
                                    },
                                  ),
                                ],
                              ),
                            ),
                          const Divider(indent: 16, endIndent: 16),
                        ],
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.restart_alt),
                            label: Text(l10n.streakResetButton),
                            onPressed: () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: Text(l10n.streakResetDialogTitle),
                                  content: Text(l10n.streakResetDialogContent),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.of(ctx).pop(false),
                                      child: Text(l10n.cancel),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.of(ctx).pop(true),
                                      child: Text(l10n.reset),
                                    ),
                                  ],
                                ),
                              );
                              if (confirm == true) await _streak.resetStreak();
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // ── SRS Algorithm ────────────────────────────────────
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  clipBehavior: Clip.hardEdge,
                  child: ExpansionTile(
                    leading: const Icon(Icons.tune),
                    title: Text(l10n.srsAlgoSectionTitle),
                    subtitle: Text(l10n.srsAlgoSectionSubtitle),
                    childrenPadding: const EdgeInsets.only(bottom: 12),
                    children: [
                      _algorithmPicker(l10n),
                      if (_algorithm == SrsAlgorithm.fsrs)
                        const FsrsSettingsPanel()
                      else ...[
                        ..._sm2Sliders(l10n),
                        SettingsSliderRow(
                          key: ValueKey('maxInterval_${_srs.maxIntervalDays}'),
                          label: l10n.srsAlgoMaxInterval,
                          initialValue:
                              (_srs.maxIntervalDays / 365.0 * 4).round() / 4.0,
                          min: 0.25,
                          max: 3.0,
                          divisions: 11,
                          formatValue: (v) => formatIntervalYears(v, l10n),
                          description: l10n.srsAlgoMaxIntervalDesc,
                          onChangeEnd: (v) => _saveSrs(
                              _srs.copyWith(maxIntervalDays: (v * 365).round())),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.restore),
                            label: Text(l10n.srsAlgoResetDefaults),
                            onPressed: _resetSrs,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // ── Backups and review history ───────────────────────
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  clipBehavior: Clip.hardEdge,
                  child: const SrsDataCard(),
                ),

                // ── Reset SRS ────────────────────────────────────────
                ElevatedButton.icon(
                  icon: const Icon(Icons.restart_alt),
                  label: Text(l10n.settingsResetSrs),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    textStyle: const TextStyle(fontSize: 18),
                  ),
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text(l10n.settingsResetSrsDialogTitle),
                        content: Text(l10n.settingsResetSrsDialogContent),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: Text(l10n.cancel),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(true),
                            child: Text(l10n.reset),
                          ),
                        ],
                      ),
                    );

                    if (confirm == true) {
                      await _srsService.resetAll();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l10n.settingsResetSrsSuccess)),
                        );
                      }
                    }
                  },
                ),

                // ── Version ──────────────────────────────────────────
                if (_version != null) ...[
                  const SizedBox(height: 24),
                  Text(
                    l10n.settingsVersion(_version!),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
