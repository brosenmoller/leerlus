import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:leerlus/models/fsrs_settings.dart';
import 'package:leerlus/models/map_border_mode.dart';
import 'package:leerlus/models/effects_level.dart';
import 'package:leerlus/models/session_progress_style.dart';
import 'package:leerlus/models/srs_settings.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/utils/hive_safe_open.dart';

class SettingsService {
  SettingsService._internal();
  static final SettingsService _instance = SettingsService._internal();
  factory SettingsService() => _instance;

  late Box _box;

  // ── Sync ─────────────────────────────────────────────────────────────────
  //
  // Every setting is either synced to peers or kept on this device, and every
  // write goes through [_set], which asserts the key is classified. When you add
  // a setting, put its key in [syncedKeys] (the default: study preferences the
  // user expects on every device) or [localKeys] (paths, per-day counters,
  // anything that only makes sense on this machine). Synced keys are merged
  // last-write-wins on the per-key timestamp [_set] records under [_kUpdatedAt].

  static const _kLanguageCode = 'languageCode';
  static const _kUpdatedAt = 'settings_updated_at';

  static const _kThemeMode = 'theme_mode';

  static const syncedKeys = {
    _kLanguageCode,
    _kThemeMode,
    _kLapseMult,
    _kEaseAgain,
    _kEaseHard,
    _kEaseGood,
    _kEaseEasy,
    _kInitialEase,
    _kMaxDays,
    _kHardMult,
    _kEasyBonus,
    _kHardStartMin,
    _kGoodStartDays,
    _kEasyStartDays,
    _kDefaultQuizLang,
    _kAnimationsEnabled,
    _kEffectsLevel,
    _kTypoTolerance,
    _kSrsBatchSize,
    _kNewCardLimit,
    _kNewCardLimitEnabled,
    _kSessionProgressStyle,
    _kSrsAlgorithm,
    _kFsrsRetention,
    _kFsrsLearningSteps,
    _kFsrsRelearningSteps,
    _kFsrsParameters,
    _kFsrsMaxDays,
    _kPracticeMapBorders,
    _kMapBorderMode,
    _kMapBorderMisses,
    _kLeechThreshold,
  };

  static const localKeys = {
    _kMapBackground,
    _kLastExportDir,
    _kNewReleaseDay,
    _kNewReleasedToday,
  };

  /// Stored as doubles; JSON may hand back an int for a whole number.
  static const _doubleKeys = {
    _kLapseMult,
    _kEaseAgain,
    _kEaseHard,
    _kEaseGood,
    _kEaseEasy,
    _kInitialEase,
    _kHardMult,
    _kEasyBonus,
    _kFsrsRetention,
  };

  /// Source of the change times; tests swap it for a fixed clock.
  DateTime Function() clock = DateTime.now;

  Map<String, String> _stamps() =>
      ((_box.get(_kUpdatedAt) as Map?) ?? const {}).cast<String, String>();

  /// Writes [value] (null deletes it) and, for a synced key, stamps the time.
  Future<void> _set(String key, Object? value) async {
    assert(syncedKeys.contains(key) || localKeys.contains(key),
        'Setting "$key" is in neither syncedKeys nor localKeys');
    if (value == null) {
      await _box.delete(key);
    } else {
      await _box.put(key, value);
    }
    if (syncedKeys.contains(key)) {
      final stamps = Map<String, String>.of(_stamps())
        ..[key] = clock().toUtc().toIso8601String();
      await _box.put(_kUpdatedAt, stamps);
    }
  }

  /// The synced settings with their change times. Unset keys are included as
  /// null so a hard sync can reset them on the receiver.
  Map<String, dynamic> exportForSync() => {
        'values': {for (final k in syncedKeys) k: _box.get(k)},
        'updatedAt': _stamps(),
      };

  /// Applies a peer's [exportForSync]. A key is taken when the peer's stamp is
  /// strictly newer than ours (no stamp never wins), or always when
  /// [overwrite] (hard sync), which also copies the peer's stamps verbatim so
  /// both devices end up identical. Returns whether any value changed.
  Future<bool> mergeFromSync(Map<String, dynamic> data,
      {required bool overwrite}) async {
    final values = (data['values'] as Map?) ?? const {};
    final theirStamps = (data['updatedAt'] as Map?) ?? const {};
    final stamps = Map<String, String>.of(_stamps());
    final oldLanguage = languageCode;
    var changed = false;
    for (final key in syncedKeys) {
      final theirStamp = theirStamps[key] as String?;
      final theirs = DateTime.tryParse(theirStamp ?? '');
      if (!overwrite) {
        if (theirs == null) continue;
        final ours = DateTime.tryParse(stamps[key] ?? '');
        if (ours != null && !theirs.isAfter(ours)) continue;
      }
      var value = values[key];
      if (value is num && _doubleKeys.contains(key)) value = value.toDouble();
      if (_box.get(key) != value) {
        changed = true;
        if (value == null) {
          await _box.delete(key);
        } else {
          await _box.put(key, value);
        }
      }
      if (theirStamp == null) {
        stamps.remove(key);
      } else {
        stamps[key] = theirStamp;
      }
    }
    await _box.put(_kUpdatedAt, stamps);
    final language = languageCode;
    if (language != oldLanguage) {
      localeNotifier.value = language == null ? null : Locale(language);
    }
    themeModeNotifier.value = themeMode;
    return changed;
  }

  /// Notifier for the currently active locale. null = follow system locale.
  final ValueNotifier<Locale?> localeNotifier = ValueNotifier(null);

  /// [firstRun] (no settings box on disk yet) seeds FSRS as the algorithm.
  Future<void> init({bool firstRun = false}) async {
    _box = await openBoxSafely<dynamic>('settings');
    if (firstRun && !_box.containsKey(_kSrsAlgorithm)) {
      // Unstamped on purpose: a missing stamp never wins a merge, so this
      // default cannot switch an older peer off SM-2 (and past its pre-FSRS
      // backup). Any explicit choice on a peer still wins over it.
      await _box.put(_kSrsAlgorithm, SrsAlgorithm.fsrs.name);
    }
    final code = _box.get(_kLanguageCode) as String?;
    if (code != null) {
      localeNotifier.value = Locale(code);
    }
    themeModeNotifier.value = themeMode;
  }

  // ── Theme ─────────────────────────────────────────────────────────────────

  /// Drives [MaterialApp.themeMode]. System (the default) is stored as absent.
  final ValueNotifier<ThemeMode> themeModeNotifier =
      ValueNotifier(ThemeMode.system);

  ThemeMode get themeMode => switch (_box.get(_kThemeMode)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  Future<void> setThemeMode(ThemeMode mode) async {
    await _set(_kThemeMode, mode == ThemeMode.system ? null : mode.name);
    themeModeNotifier.value = mode;
  }

  // ── Language ──────────────────────────────────────────────────────────────

  /// The stored language code, or null for system default.
  String? get languageCode => _box.get(_kLanguageCode) as String?;

  Future<void> setLanguageCode(String? code) async {
    await _set(_kLanguageCode, code);
    localeNotifier.value = code == null ? null : Locale(code);
  }

  /// Strings for code that runs without a BuildContext (notifications).
  /// Resolves the locale the way MaterialApp does: the saved choice, else
  /// the system language when it is supported, else English.
  AppLocalizations get l10n {
    final locale = localeNotifier.value ?? PlatformDispatcher.instance.locale;
    final supported = AppLocalizations.supportedLocales
        .any((l) => l.languageCode == locale.languageCode);
    return lookupAppLocalizations(
        supported ? Locale(locale.languageCode) : const Locale('en'));
  }

  // ── SRS settings ──────────────────────────────────────────────────────────

  static const _kLapseMult = 'srs_lapse_mult';
  static const _kEaseAgain = 'srs_ease_again';
  static const _kEaseHard = 'srs_ease_hard';
  static const _kEaseGood = 'srs_ease_good';
  static const _kEaseEasy = 'srs_ease_easy';
  static const _kInitialEase = 'srs_initial_ease';
  static const _kMaxDays = 'srs_max_days';
  static const _kHardMult = 'srs_hard_mult';
  static const _kEasyBonus = 'srs_easy_bonus';
  static const _kHardStartMin = 'srs_hard_start_min';
  static const _kGoodStartDays = 'srs_good_start_days';
  static const _kEasyStartDays = 'srs_easy_start_days';

  SrsSettings get srsSettings => SrsSettings(
    lapseMultiplier:
        (_box.get(_kLapseMult) as double?) ?? SrsSettings.defaultLapseMultiplier,
    easeAgain:
        (_box.get(_kEaseAgain) as double?) ?? SrsSettings.defaultEaseAgain,
    easeHard:
        (_box.get(_kEaseHard) as double?) ?? SrsSettings.defaultEaseHard,
    easeGood:
        (_box.get(_kEaseGood) as double?) ?? SrsSettings.defaultEaseGood,
    easeEasy:
        (_box.get(_kEaseEasy) as double?) ?? SrsSettings.defaultEaseEasy,
    initialEase:
        (_box.get(_kInitialEase) as double?) ?? SrsSettings.defaultInitialEase,
    maxIntervalDays:
        (_box.get(_kMaxDays) as int?) ?? SrsSettings.defaultMaxIntervalDays,
    hardMultiplier:
        (_box.get(_kHardMult) as double?) ?? SrsSettings.defaultHardMultiplier,
    easyBonus:
        (_box.get(_kEasyBonus) as double?) ?? SrsSettings.defaultEasyBonus,
    hardStartMinutes: (_box.get(_kHardStartMin) as int?) ??
        SrsSettings.defaultHardStartMinutes,
    goodStartDays:
        (_box.get(_kGoodStartDays) as int?) ?? SrsSettings.defaultGoodStartDays,
    easyStartDays:
        (_box.get(_kEasyStartDays) as int?) ?? SrsSettings.defaultEasyStartDays,
  );

  Future<void> setSrsSettings(SrsSettings s) async {
    await _set(_kLapseMult, s.lapseMultiplier);
    await _set(_kEaseAgain, s.easeAgain);
    await _set(_kEaseHard, s.easeHard);
    await _set(_kEaseGood, s.easeGood);
    await _set(_kEaseEasy, s.easeEasy);
    await _set(_kInitialEase, s.initialEase);
    await _set(_kMaxDays, s.maxIntervalDays);
    await _set(_kHardMult, s.hardMultiplier);
    await _set(_kEasyBonus, s.easyBonus);
    await _set(_kHardStartMin, s.hardStartMinutes);
    await _set(_kGoodStartDays, s.goodStartDays);
    await _set(_kEasyStartDays, s.easyStartDays);
  }

  // ── Scheduling algorithm and FSRS settings ───────────────────────────────

  static const _kSrsAlgorithm = 'srs_algorithm';
  static const _kFsrsRetention = 'fsrs_desired_retention';
  // Steps and weights are stored as text so the sync merge compares them by
  // value (a Hive list read back is a new object every time).
  static const _kFsrsLearningSteps = 'fsrs_learning_steps';
  static const _kFsrsRelearningSteps = 'fsrs_relearning_steps';
  static const _kFsrsParameters = 'fsrs_parameters';
  // Unset means no limit.
  static const _kFsrsMaxDays = 'fsrs_max_interval_days';

  /// New installs are seeded with FSRS in [init]; an install that predates it
  /// has no value and stays on SM-2 until the user opts in. Stored by enum
  /// name; an unknown value falls back to SM-2.
  SrsAlgorithm get srsAlgorithm {
    final name = _box.get(_kSrsAlgorithm) as String?;
    return SrsAlgorithm.values.firstWhere(
      (a) => a.name == name,
      orElse: () => SrsAlgorithm.sm2,
    );
  }

  Future<void> setSrsAlgorithm(SrsAlgorithm value) =>
      _set(_kSrsAlgorithm, value.name);

  FsrsSettings get fsrsSettings {
    List<int> steps(String key, List<int> fallback) {
      final text = _box.get(key) as String?;
      return (text == null ? null : FsrsSettings.parseSteps(text)) ?? fallback;
    }

    final params = _box.get(_kFsrsParameters) as String?;
    return FsrsSettings(
      desiredRetention: (_box.get(_kFsrsRetention) as double?) ??
          FsrsSettings.defaultDesiredRetention,
      learningStepsMinutes: steps(
          _kFsrsLearningSteps, FsrsSettings.defaultLearningStepsMinutes),
      relearningStepsMinutes: steps(
          _kFsrsRelearningSteps, FsrsSettings.defaultRelearningStepsMinutes),
      parameters: params == null ? null : FsrsSettings.parseParameters(params),
      maxIntervalDays: _box.get(_kFsrsMaxDays) as int?,
    );
  }

  Future<void> setFsrsSettings(FsrsSettings s) async {
    await _set(_kFsrsRetention, s.desiredRetention);
    await _set(_kFsrsLearningSteps,
        FsrsSettings.formatSteps(s.learningStepsMinutes));
    await _set(_kFsrsRelearningSteps,
        FsrsSettings.formatSteps(s.relearningStepsMinutes));
    await _set(_kFsrsMaxDays, s.maxIntervalDays);
  }

  /// Custom model weights from the optimizer, or null for the defaults.
  Future<void> setFsrsParameters(List<double>? w) => _set(
      _kFsrsParameters, w == null ? null : FsrsSettings.formatParameters(w));

  /// Resets the FSRS knobs. Custom weights are kept: they come from the
  /// user's own review history, not from a preference.
  Future<void> resetFsrsSettings() async {
    for (final key in [
      _kFsrsRetention,
      _kFsrsLearningSteps,
      _kFsrsRelearningSteps,
      _kFsrsMaxDays,
    ]) {
      await _set(key, null);
    }
  }

  // ── Default quiz language ─────────────────────────────────────────────────

  static const _kDefaultQuizLang = 'default_quiz_language_code';

  String? get defaultQuizLanguageCode =>
      _box.get(_kDefaultQuizLang) as String?;

  Future<void> setDefaultQuizLanguageCode(String? code) =>
      _set(_kDefaultQuizLang, code);

  // ── Last export directory (desktop save dialog) ───────────────────────────

  static const _kLastExportDir = 'last_export_directory';

  /// The directory last chosen in the desktop "save export" dialog, or null.
  String? get lastExportDirectory => _box.get(_kLastExportDir) as String?;

  Future<void> setLastExportDirectory(String? path) =>
      _set(_kLastExportDir, path);

  // ── Animations ───────────────────────────────────────────────────────────

  // The on/off switch older builds have; still written beside the level so a
  // peer on such a build keeps a matching on/off after a sync.
  static const _kAnimationsEnabled = 'animations_enabled';
  static const _kEffectsLevel = 'effects_level';

  /// Stored by enum name. Without one (an install from before the levels, or
  /// a change synced from an older peer) the old switch decides: off stays
  /// off, on is [EffectsLevel.subtle], which is what it used to show.
  EffectsLevel get effectsLevel {
    final name = _box.get(_kEffectsLevel) as String?;
    final legacyOn = (_box.get(_kAnimationsEnabled) as bool?) ?? true;
    final stored = EffectsLevel.values.where((l) => l.name == name).firstOrNull;
    if (stored == null) return legacyOn ? EffectsLevel.subtle : EffectsLevel.off;
    // An older peer only knows the switch: its "off" beats our level, and its
    // "on" brings back a level it cannot see when ours was off.
    if (!legacyOn) return EffectsLevel.off;
    if (stored == EffectsLevel.off) return EffectsLevel.subtle;
    return stored;
  }

  Future<void> setEffectsLevel(EffectsLevel level) async {
    await _set(_kEffectsLevel, level.name);
    await _set(_kAnimationsEnabled, level != EffectsLevel.off);
  }

  /// Whether any motion is shown at all (everything but [EffectsLevel.off]).
  bool get animationsEnabled => effectsLevel != EffectsLevel.off;

  // ── Typo tolerance ───────────────────────────────────────────────────────

  static const _kTypoTolerance = 'typo_tolerance';
  static const defaultTypoTolerance = 2;

  /// How many characters a typed, set or sorting answer may be off and still
  /// be offered as correct (the user confirms each such typo). 0 = exact only.
  int get typoTolerance =>
      (_box.get(_kTypoTolerance) as int?) ?? defaultTypoTolerance;

  Future<void> setTypoTolerance(int value) => _set(_kTypoTolerance, value);

  // ── Map questions ────────────────────────────────────────────────────────

  static const _kMapBackground = 'map_background';
  static const _kPracticeMapBorders = 'practice_map_borders';

  /// Whether map questions draw online map tiles (true) or only the offline
  /// outlines with landmarks. Per device: it depends on its connection.
  /// Online unless the user chose offline; without a connection the map falls
  /// back to the offline style by itself (see `MapTiles.reachable`).
  bool get mapOnline =>
      (_box.get(_kMapBackground) as String?) != 'offline';

  Future<void> setMapOnline(bool value) =>
      _set(_kMapBackground, value ? 'online' : 'offline');

  /// Whether map questions outside SRS show region borders. In SRS the card's
  /// border stage decides instead (see [SrsService.applyMapStage]).
  bool get practiceMapBorders =>
      (_box.get(_kPracticeMapBorders) as bool?) ?? true;

  Future<void> setPracticeMapBorders(bool value) =>
      _set(_kPracticeMapBorders, value);

  static const _kMapBorderMode = 'srs_map_border_mode';
  static const _kMapBorderMisses = 'srs_map_border_misses';
  static const defaultMapBorderMisses = 2;

  /// Whether map questions in SRS show borders: always, never, or by the
  /// card's border stage (mixed, the default). Stored by enum name; an
  /// unknown or missing value falls back to mixed.
  MapBorderMode get mapBorderMode {
    final name = _box.get(_kMapBorderMode) as String?;
    return MapBorderMode.values.firstWhere(
      (m) => m.name == name,
      orElse: () => MapBorderMode.mixed,
    );
  }

  Future<void> setMapBorderMode(MapBorderMode value) =>
      _set(_kMapBorderMode, value.name);

  /// In [MapBorderMode.mixed]: Again answers in a row without borders that
  /// send a map card back to the map with borders.
  int get mapBorderMisses =>
      (_box.get(_kMapBorderMisses) as int?) ?? defaultMapBorderMisses;

  Future<void> setMapBorderMisses(int value) => _set(_kMapBorderMisses, value);

  static const _kLeechThreshold = 'srs_leech_threshold';
  static const defaultLeechThreshold = 8;

  /// Lapses after which a card counts as a leech (see
  /// [SrsService.leeches]). `0` turns leech detection off.
  int get leechThreshold =>
      (_box.get(_kLeechThreshold) as int?) ?? defaultLeechThreshold;

  Future<void> setLeechThreshold(int value) => _set(_kLeechThreshold, value);

  // ── Quick review (bite-size SRS sessions) ────────────────────────────────

  static const _kSrsBatchSize = 'srs_batch_size';
  static const defaultSrsBatchSize = 20;

  /// Questions per quick session. `0` means unlimited — quick review is off
  /// and every SRS surface behaves as it did before the feature existed.
  int get srsBatchSize =>
      (_box.get(_kSrsBatchSize) as int?) ?? defaultSrsBatchSize;

  Future<void> setSrsBatchSize(int value) => _set(_kSrsBatchSize, value);

  /// The single gate every quick-review surface checks. Keeps the `0` sentinel
  /// from leaking into UI conditions, where a bare `dueCount > srsBatchSize`
  /// would be true for `0` and split every card.
  bool get quickReviewEnabled => srsBatchSize > 0;

  // ── New-question limit ───────────────────────────────────────────────────

  static const _kNewCardLimit = 'srs_new_card_limit';
  static const _kNewCardLimitEnabled = 'srs_new_card_limit_enabled';
  static const _kNewReleaseDay = 'srs_new_release_day';
  static const _kNewReleasedToday = 'srs_new_released_today';
  static const defaultNewCardLimit = 10;

  /// At most this many never-studied cards are released into rotation per
  /// day, and at most this many are active at once. See
  /// [SrsService.releaseNewCards].
  int get srsNewCardLimit =>
      (_box.get(_kNewCardLimit) as int?) ?? defaultNewCardLimit;

  Future<void> setSrsNewCardLimit(int value) => _set(_kNewCardLimit, value);

  /// Kept apart from [srsNewCardLimit] so switching the limit off and back on
  /// remembers the chosen number.
  bool get newCardLimitEnabled =>
      (_box.get(_kNewCardLimitEnabled) as bool?) ?? true;

  Future<void> setNewCardLimitEnabled(bool value) =>
      _set(_kNewCardLimitEnabled, value);

  /// Cards auto-released today. Local on purpose: the synced `queued` flag
  /// already caps the active pool across devices.
  int get newCardsReleasedToday =>
      _box.get(_kNewReleaseDay) == _dayKey(DateTime.now())
          ? (_box.get(_kNewReleasedToday) as int?) ?? 0
          : 0;

  Future<void> addNewCardsReleasedToday(int count) async {
    final total = newCardsReleasedToday + count;
    await _set(_kNewReleaseDay, _dayKey(DateTime.now()));
    await _set(_kNewReleasedToday, total);
  }

  static String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  // ── Session progress indicator ───────────────────────────────────────────

  static const _kSessionProgressStyle = 'session_progress_style';

  /// Stored by enum name; an unknown or missing value falls back to the
  /// default rather than throwing.
  SessionProgressStyle get sessionProgressStyle {
    final name = _box.get(_kSessionProgressStyle) as String?;
    return SessionProgressStyle.values.firstWhere(
      (s) => s.name == name,
      orElse: () => SessionProgressStyle.number,
    );
  }

  Future<void> setSessionProgressStyle(SessionProgressStyle value) =>
      _set(_kSessionProgressStyle, value.name);

  Future<void> resetSrsSettings() async {
    for (final key in [
      _kLapseMult,
      _kEaseAgain,
      _kEaseHard,
      _kEaseGood,
      _kEaseEasy,
      _kInitialEase,
      _kMaxDays,
      _kHardMult,
      _kEasyBonus,
      _kHardStartMin,
      _kGoodStartDays,
      _kEasyStartDays,
    ]) {
      // Stamped like any other change, so the reset reaches peers.
      await _set(key, null);
    }
    // Retired setting (replaced by the easy start interval).
    await _box.delete('srs_easy_min_days');
  }
}
