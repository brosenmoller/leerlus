import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/models/effects_level.dart';
import 'package:leerlus/services/settings_service.dart';

String effectsLevelName(EffectsLevel level, AppLocalizations l10n) =>
    switch (level) {
      EffectsLevel.off => l10n.effectsOff,
      EffectsLevel.subtle => l10n.effectsSubtle,
      EffectsLevel.lively => l10n.effectsLively,
      EffectsLevel.full => l10n.effectsFull,
    };

String effectsLevelDescription(EffectsLevel level, AppLocalizations l10n) =>
    switch (level) {
      EffectsLevel.off => l10n.effectsOffDesc,
      EffectsLevel.subtle => l10n.effectsSubtleDesc,
      EffectsLevel.lively => l10n.effectsLivelyDesc,
      EffectsLevel.full => l10n.effectsFullDesc,
    };

/// The setting, capped at [EffectsLevel.subtle] under the system's reduced
/// motion.
EffectsLevel effectsLevelOf(BuildContext context) {
  final level = SettingsService().effectsLevel;
  final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  if (reduced && level.atLeast(EffectsLevel.lively)) return EffectsLevel.subtle;
  return level;
}

/// Phones only, at [EffectsLevel.full].
void effectsHaptic(EffectsLevel level, {bool strong = false}) {
  if (level != EffectsLevel.full) return;
  if (defaultTargetPlatform != TargetPlatform.android &&
      defaultTargetPlatform != TargetPlatform.iOS) {
    return;
  }
  strong ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact();
}

/// Warms as the combo grows. Readable on both themes.
Color comboColor(int combo) {
  if (combo >= 50) return Colors.deepPurpleAccent;
  if (combo >= 25) return Colors.deepOrange;
  if (combo >= 10) return Colors.orange.shade700;
  return Colors.amber.shade700;
}
