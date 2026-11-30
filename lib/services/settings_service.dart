import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:leerlus/models/session_progress_style.dart';
import 'package:leerlus/models/srs_settings.dart';
import 'package:leerlus/l10n/app_localizations.dart';

class SettingsService {
  SettingsService._internal();
  static final SettingsService _instance = SettingsService._internal();
  factory SettingsService() => _instance;

  late Box _box;

  /// Notifier for the currently active locale. null = follow system locale.
  final ValueNotifier<Locale?> localeNotifier = ValueNotifier(null);

  Future<void> init() async {
    try {
      _box = await Hive.openBox('settings');
    } catch (_) {
      await Hive.deleteBoxFromDisk('settings');
      _box = await Hive.openBox('settings');
    }
    final code = _box.get('languageCode') as String?;
    if (code != null) {
      localeNotifier.value = Locale(code);
    }
  }

  // ── Language ──────────────────────────────────────────────────────────────

  /// The stored language code, or null for system default.
  String? get languageCode => _box.get('languageCode') as String?;

  Future<void> setLanguageCode(String? code) async {
    if (code == null) {
      await _box.delete('languageCode');
      localeNotifier.value = null;
    } else {
      await _box.put('languageCode', code);
      localeNotifier.value = Locale(code);
    }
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
    await _box.put(_kLapseMult, s.lapseMultiplier);
    await _box.put(_kEaseAgain, s.easeAgain);
    await _box.put(_kEaseHard, s.easeHard);
    await _box.put(_kEaseGood, s.easeGood);
    await _box.put(_kEaseEasy, s.easeEasy);
    await _box.put(_kInitialEase, s.initialEase);
    await _box.put(_kMaxDays, s.maxIntervalDays);
    await _box.put(_kHardMult, s.hardMultiplier);
    await _box.put(_kEasyBonus, s.easyBonus);
    await _box.put(_kHardStartMin, s.hardStartMinutes);
    await _box.put(_kGoodStartDays, s.goodStartDays);
    await _box.put(_kEasyStartDays, s.easyStartDays);
  }

  // ── Default quiz language ─────────────────────────────────────────────────

  static const _kDefaultQuizLang = 'default_quiz_language_code';

  String? get defaultQuizLanguageCode =>
      _box.get(_kDefaultQuizLang) as String?;

  Future<void> setDefaultQuizLanguageCode(String? code) async {
    if (code == null) {
      await _box.delete(_kDefaultQuizLang);
    } else {
      await _box.put(_kDefaultQuizLang, code);
    }
  }

  // ── Last export directory (desktop save dialog) ───────────────────────────

  static const _kLastExportDir = 'last_export_directory';

  /// The directory last chosen in the desktop "save export" dialog, or null.
  String? get lastExportDirectory => _box.get(_kLastExportDir) as String?;

  Future<void> setLastExportDirectory(String? path) async {
    if (path == null) {
      await _box.delete(_kLastExportDir);
    } else {
      await _box.put(_kLastExportDir, path);
    }
  }

  // ── Animations ───────────────────────────────────────────────────────────

  static const _kAnimationsEnabled = 'animations_enabled';

  bool get animationsEnabled =>
      (_box.get(_kAnimationsEnabled) as bool?) ?? true;

  Future<void> setAnimationsEnabled(bool value) =>
      _box.put(_kAnimationsEnabled, value);

  // ── Quick review (bite-size SRS sessions) ────────────────────────────────

  static const _kSrsBatchSize = 'srs_batch_size';
  static const defaultSrsBatchSize = 20;

  /// Questions per quick session. `0` means unlimited — quick review is off
  /// and every SRS surface behaves as it did before the feature existed.
  int get srsBatchSize =>
      (_box.get(_kSrsBatchSize) as int?) ?? defaultSrsBatchSize;

  Future<void> setSrsBatchSize(int value) => _box.put(_kSrsBatchSize, value);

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

  Future<void> setSrsNewCardLimit(int value) => _box.put(_kNewCardLimit, value);

  /// Kept apart from [srsNewCardLimit] so switching the limit off and back on
  /// remembers the chosen number.
  bool get newCardLimitEnabled =>
      (_box.get(_kNewCardLimitEnabled) as bool?) ?? true;

  Future<void> setNewCardLimitEnabled(bool value) =>
      _box.put(_kNewCardLimitEnabled, value);

  /// Cards auto-released today. Local on purpose: the synced `queued` flag
  /// already caps the active pool across devices.
  int get newCardsReleasedToday =>
      _box.get(_kNewReleaseDay) == _dayKey(DateTime.now())
          ? (_box.get(_kNewReleasedToday) as int?) ?? 0
          : 0;

  Future<void> addNewCardsReleasedToday(int count) async {
    final total = newCardsReleasedToday + count;
    await _box.put(_kNewReleaseDay, _dayKey(DateTime.now()));
    await _box.put(_kNewReleasedToday, total);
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
      _box.put(_kSessionProgressStyle, value.name);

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
      // Retired setting (replaced by the easy start interval).
      'srs_easy_min_days',
    ]) {
      await _box.delete(key);
    }
  }
}
