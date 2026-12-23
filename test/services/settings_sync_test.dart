import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:hive/hive.dart';
import 'package:leerlus/models/effects_level.dart';
import 'package:leerlus/models/fsrs_settings.dart';
import 'package:leerlus/models/session_progress_style.dart';
import 'package:leerlus/models/srs_settings.dart';
import 'package:leerlus/services/settings_service.dart';

/// Tests for [SettingsService.exportForSync] / [SettingsService.mergeFromSync]:
/// per-key last-write-wins on the change time [SettingsService] stamps.
///
/// Both "devices" share one Hive box; a device switch is `resetDevice`, which
/// clears the box. The clock is fixed per write so ordering is deterministic.
void main() {
  late Directory tempDir;
  late Box box;
  final svc = SettingsService();
  var now = DateTime.utc(2026, 1, 1);

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('settings_sync_test');
    Hive.init(tempDir.path);
    await svc.init();
    box = Hive.box('settings');
    svc.clock = () => now;
  });

  tearDownAll(() async {
    svc.clock = DateTime.now;
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  Future<void> resetDevice() async {
    await box.clear();
    svc.localeNotifier.value = null;
    svc.themeModeNotifier.value = ThemeMode.system;
  }

  setUp(resetDevice);

  void tick() => now = now.add(const Duration(minutes: 1));

  /// Payloads cross the wire as JSON, so round-trip them.
  Map<String, dynamic> wire(Map<String, dynamic> payload) =>
      Map<String, dynamic>.from(jsonDecode(jsonEncode(payload)) as Map);

  test('the map background is online unless chosen offline', () async {
    expect(svc.mapOnline, isTrue);
    await svc.setMapOnline(false);
    expect(svc.mapOnline, isFalse);
    await svc.setMapOnline(true);
    expect(svc.mapOnline, isTrue);
  });

  test('the effects level falls back to the old animations switch', () async {
    expect(svc.effectsLevel, EffectsLevel.subtle);
    await box.put('animations_enabled', false);
    expect(svc.effectsLevel, EffectsLevel.off);
    await box.put('animations_enabled', true);
    expect(svc.effectsLevel, EffectsLevel.subtle);
  });

  test('the effects level syncs and keeps the old switch in step', () async {
    await svc.setEffectsLevel(EffectsLevel.full);
    expect(box.get('animations_enabled'), isTrue);
    final fromA = wire(svc.exportForSync());

    await resetDevice();
    expect(await svc.mergeFromSync(fromA, overwrite: false), isTrue);
    expect(svc.effectsLevel, EffectsLevel.full);

    // An older peer only turns the switch off: that wins, and turning it
    // back on restores the level it could not see.
    await box.put('animations_enabled', false);
    expect(svc.effectsLevel, EffectsLevel.off);
    expect(svc.animationsEnabled, isFalse);
    await box.put('animations_enabled', true);
    expect(svc.effectsLevel, EffectsLevel.full);
  });

  test('a newer change on the peer wins', () async {
    final earlier = now;
    tick();
    await svc.setSrsBatchSize(35);
    final fromA = wire(svc.exportForSync());

    await resetDevice();
    now = earlier;
    await svc.setSrsBatchSize(10);

    expect(await svc.mergeFromSync(fromA, overwrite: false), isTrue);
    expect(svc.srsBatchSize, 35);
  });

  test('an older change on the peer loses', () async {
    await svc.setSrsBatchSize(35);
    final fromA = wire(svc.exportForSync());

    await resetDevice();
    tick();
    await svc.setSrsBatchSize(5);

    expect(await svc.mergeFromSync(fromA, overwrite: false), isFalse);
    expect(svc.srsBatchSize, 5);
  });

  test('a value that was never stamped does not win a normal merge', () async {
    await box.put('srs_batch_size', 35); // set before settings synced
    final fromA = wire(svc.exportForSync());

    await resetDevice();
    expect(await svc.mergeFromSync(fromA, overwrite: false), isFalse);
    expect(svc.srsBatchSize, SettingsService.defaultSrsBatchSize);
  });

  test('overwrite mirrors the peer, stamped or not, and copies its stamps',
      () async {
    await box.put('srs_batch_size', 35); // unstamped
    await svc.setEffectsLevel(EffectsLevel.off); // stamped
    final fromA = wire(svc.exportForSync());

    await resetDevice();
    tick();
    await svc.setSrsBatchSize(5); // newer, but hard sync ignores that
    await svc.setSrsNewCardLimit(3); // peer never set it: back to default

    expect(await svc.mergeFromSync(fromA, overwrite: true), isTrue);
    expect(svc.srsBatchSize, 35);
    expect(svc.animationsEnabled, isFalse);
    expect(svc.srsNewCardLimit, SettingsService.defaultNewCardLimit);
    expect(wire(svc.exportForSync())['updatedAt'], fromA['updatedAt']);
  });

  test('a reset to defaults propagates', () async {
    await svc.setSrsSettings(
        const SrsSettings(hardMultiplier: 0.8));
    final fromA = wire(svc.exportForSync());

    await resetDevice();
    await svc.mergeFromSync(fromA, overwrite: false);
    expect(svc.srsSettings.hardMultiplier, 0.8);

    tick();
    await svc.resetSrsSettings();
    final reset = wire(svc.exportForSync());
    await resetDevice();
    await svc.mergeFromSync(fromA, overwrite: false);
    expect(await svc.mergeFromSync(reset, overwrite: false), isTrue);
    expect(svc.srsSettings.hardMultiplier, SrsSettings.defaultHardMultiplier);
  });

  test('whole-number doubles survive the JSON round trip as doubles',
      () async {
    await svc.setSrsSettings(const SrsSettings(easyBonus: 2.0));
    // Simulate a JSON encoder that writes 2.0 as 2.
    final fromA = wire(svc.exportForSync());
    (fromA['values'] as Map)['srs_easy_bonus'] = 2;

    await resetDevice();
    await svc.mergeFromSync(fromA, overwrite: false);
    expect(svc.srsSettings.easyBonus, 2.0);
  });

  test('language and progress style sync and update the locale', () async {
    await svc.setLanguageCode('nl');
    await svc.setSessionProgressStyle(SessionProgressStyle.values.last);
    final fromA = wire(svc.exportForSync());

    await resetDevice();
    await svc.mergeFromSync(fromA, overwrite: false);
    expect(svc.languageCode, 'nl');
    expect(svc.localeNotifier.value?.languageCode, 'nl');
    expect(svc.sessionProgressStyle, SessionProgressStyle.values.last);
  });

  test('the theme mode defaults to system, syncs and updates the notifier',
      () async {
    expect(svc.themeMode, ThemeMode.system);
    await svc.setThemeMode(ThemeMode.dark);
    final fromA = wire(svc.exportForSync());

    await resetDevice();
    expect(svc.themeMode, ThemeMode.system);
    await svc.mergeFromSync(fromA, overwrite: false);
    expect(svc.themeMode, ThemeMode.dark);
    expect(svc.themeModeNotifier.value, ThemeMode.dark);

    // Back to system is a stamped reset, so a newer one propagates too.
    await resetDevice();
    await svc.setThemeMode(ThemeMode.light);
    final olderLight = wire(svc.exportForSync());
    tick();
    await svc.setThemeMode(ThemeMode.system);
    final newerReset = wire(svc.exportForSync());

    await resetDevice();
    await svc.mergeFromSync(olderLight, overwrite: false);
    expect(svc.themeMode, ThemeMode.light);
    await svc.mergeFromSync(newerReset, overwrite: false);
    expect(svc.themeMode, ThemeMode.system);
    expect(svc.themeModeNotifier.value, ThemeMode.system);
  });

  test('the algorithm and FSRS settings sync, and a reset keeps the weights',
      () async {
    final weights = List<double>.of(fsrs.defaultParameters)..[0] = 0.5;
    await svc.setSrsAlgorithm(SrsAlgorithm.fsrs);
    await svc.setFsrsSettings(const FsrsSettings(
      desiredRetention: 0.85,
      learningStepsMinutes: [2, 15],
      relearningStepsMinutes: [],
      maxIntervalDays: 730,
    ));
    await svc.setFsrsParameters(weights);
    final fromA = wire(svc.exportForSync());

    await resetDevice();
    expect(svc.srsAlgorithm, SrsAlgorithm.sm2, reason: 'SM-2 by default');
    expect(await svc.mergeFromSync(fromA, overwrite: false), isTrue);
    expect(svc.srsAlgorithm, SrsAlgorithm.fsrs);
    final f = svc.fsrsSettings;
    expect(f.desiredRetention, 0.85);
    expect(f.learningStepsMinutes, [2, 15]);
    expect(f.relearningStepsMinutes, isEmpty);
    expect(f.maxIntervalDays, 730);
    expect(f.parameters![0], 0.5);
    expect(f.parameters!.sublist(1), fsrs.defaultParameters.sublist(1));

    // A second identical merge changes nothing: the text encoding compares
    // equal, unlike a list read back from Hive.
    expect(await svc.mergeFromSync(fromA, overwrite: false), isFalse);

    tick();
    await svc.resetFsrsSettings();
    expect(svc.fsrsSettings.desiredRetention,
        FsrsSettings.defaultDesiredRetention);
    expect(svc.fsrsSettings.learningStepsMinutes,
        FsrsSettings.defaultLearningStepsMinutes);
    expect(svc.fsrsSettings.maxIntervalDays, isNull, reason: 'no limit');
    expect(svc.fsrsSettings.parameters, isNotNull);
  });

  test('a first run seeds FSRS, unstamped, and it never overrides a peer',
      () async {
    await svc.init(firstRun: true);
    expect(svc.srsAlgorithm, SrsAlgorithm.fsrs);
    final fresh = wire(svc.exportForSync());
    expect((fresh['updatedAt'] as Map).containsKey('srs_algorithm'), isFalse);

    // An upgraded install (no value) and one that explicitly chose SM-2 both
    // stay on SM-2.
    await resetDevice();
    expect(await svc.mergeFromSync(fresh, overwrite: false), isFalse);
    expect(svc.srsAlgorithm, SrsAlgorithm.sm2);
    await svc.setSrsAlgorithm(SrsAlgorithm.sm2);
    await svc.mergeFromSync(fresh, overwrite: false);
    expect(svc.srsAlgorithm, SrsAlgorithm.sm2);

    // A later launch (not a first run) leaves the stored choice alone.
    await svc.init();
    expect(svc.srsAlgorithm, SrsAlgorithm.sm2);
  });

  test('a whole-number retention survives the JSON round trip', () async {
    await svc.setFsrsSettings(const FsrsSettings(desiredRetention: 0.9));
    final fromA = wire(svc.exportForSync());
    (fromA['values'] as Map)['fsrs_desired_retention'] = 1;

    await resetDevice();
    await svc.mergeFromSync(fromA, overwrite: false);
    expect(svc.fsrsSettings.desiredRetention, isA<double>());
  });

  test('local settings are never exported', () async {
    await svc.setLastExportDirectory('/some/path');
    await svc.addNewCardsReleasedToday(4);
    final exported = svc.exportForSync();
    final values = exported['values'] as Map;
    for (final key in SettingsService.localKeys) {
      expect(values.containsKey(key), isFalse, reason: key);
      expect((exported['updatedAt'] as Map).containsKey(key), isFalse,
          reason: key);
    }
  });
}
