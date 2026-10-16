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
  static const _kEasyMin = 'srs_easy_min_days';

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
    easyMinIntervalDays: (_box.get(_kEasyMin) as int?) ??
        SrsSettings.defaultEasyMinIntervalDays,
  );

  Future<void> setSrsSettings(SrsSettings s) async {
    await _box.put(_kLapseMult, s.lapseMultiplier);
    await _box.put(_kEaseAgain, s.easeAgain);
    await _box.put(_kEaseHard, s.easeHard);
    await _box.put(_kEaseGood, s.easeGood);
    await _box.put(_kEaseEasy, s.easeEasy);
    await _box.put(_kInitialEase, s.initialEase);
    await _box.put(_kMaxDays, s.maxIntervalDays);
    await _box.put(_kEasyMin, s.easyMinIntervalDays);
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
      _kEasyMin,
    ]) {
      await _box.delete(key);
    }
  }
}
