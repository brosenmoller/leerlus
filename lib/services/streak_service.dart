import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:leerlus/services/notification_service.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/services/statistics_service.dart';
import 'package:leerlus/utils/hive_safe_open.dart';

enum StreakEvent {
  disabled,

  /// Already counted today.
  sameDay,

  /// Extended by one day, or started.
  continued,

  /// Freezes bridged the missed days.
  freezeUsed,

  /// Restarted at 1.
  reset,
}

class StreakState {
  final int streakCount;
  final int highestStreak;
  final int freezesRemaining;
  final bool streakEnabled;
  final bool completedToday;
  final bool usedFreezeYesterday;

  const StreakState({
    required this.streakCount,
    required this.highestStreak,
    required this.freezesRemaining,
    required this.streakEnabled,
    required this.completedToday,
    this.usedFreezeYesterday = false,
  });
}

/// A streak derived from a set of studied days. See [StreakService._calc].
class _StreakCalc {
  /// Streak as of today; 0 when [lapsed].
  final int current;

  /// Length of the run ending at [last], also when [lapsed].
  final int run;

  /// Most recent studied day; null without history.
  final DateTime? last;

  /// Freeze days inside the run, as 'YYYY-MM-DD'.
  final List<String> bridged;

  /// Whether the gap between [last] and today is more than the freezes can
  /// bridge.
  final bool lapsed;

  /// Freezes used in the current week (Mon to Sun).
  final int freezesUsedThisWeek;

  const _StreakCalc({
    required this.current,
    required this.run,
    required this.last,
    required this.bridged,
    required this.lapsed,
    required this.freezesUsedThisWeek,
  });
}

class StreakService {
  StreakService._internal();
  static final StreakService _instance = StreakService._internal();
  factory StreakService() => _instance;

  late Box _box;
  bool _initialized = false;

  static const _kStreakCount = 'streak_count';
  static const _kHighestStreak = 'streak_highest';
  static const _kLastActivity = 'streak_last_activity';
  static const _kFreezesUsed = 'streak_freezes_used';
  static const _kWeekAnchor = 'streak_week_anchor';
  static const _kStreakEnabled = 'streak_enabled';
  static const _kStreakEnabledAt = 'streak_enabled_updated_at';
  static const _kFreezeDates = 'streak_freeze_dates';
  static const _kNotifsEnabled = 'streak_notifs_enabled';
  static const _kNotifsHour = 'streak_notifs_hour';
  static const _kNotifsMinute = 'streak_notifs_minute';
  static const _kNotifsSound = 'streak_notifs_sound';
  static const _kNotifsVibration = 'streak_notifs_vibration';
  static const _kLapseNotified = 'streak_lapse_notified';

  /// Length of a run that just lapsed, for a one-time notice. Set by
  /// [reconcileOnOpen], cleared by the UI.
  int? pendingLapseNotice;

  static const _notifTitle = 'Leerlus';

  static const maxFreezesPerWeek = 2;

  final ValueNotifier<StreakState> streakNotifier = ValueNotifier(
    const StreakState(streakCount: 0, highestStreak: 0, freezesRemaining: 2, streakEnabled: true, completedToday: false),
  );

  bool get streakEnabled => (_box.get(_kStreakEnabled) as bool?) ?? true;
  int get currentStreak => (_box.get(_kStreakCount) as int?) ?? 0;
  int get highestStreak => (_box.get(_kHighestStreak) as int?) ?? currentStreak;
  String? get lastActivityDate => _box.get(_kLastActivity) as String?;
  String? get weekAnchor => _box.get(_kWeekAnchor) as String?;
  int get freezesUsedThisWeek => (_box.get(_kFreezesUsed) as int?) ?? 0;
  int get freezesRemainingThisWeek =>
      (maxFreezesPerWeek - freezesUsedThisWeek).clamp(0, maxFreezesPerWeek);
  bool get notifsEnabled => (_box.get(_kNotifsEnabled) as bool?) ?? false;
  int get notifsHour => (_box.get(_kNotifsHour) as int?) ?? 20;
  int get notifsMinute => (_box.get(_kNotifsMinute) as int?) ?? 0;
  bool get notifsSound => (_box.get(_kNotifsSound) as bool?) ?? false;
  bool get notifsVibration => (_box.get(_kNotifsVibration) as bool?) ?? false;

  /// As 'YYYY-MM-DD'.
  List<String> get freezeDates =>
      (_box.get(_kFreezeDates) as List?)?.cast<String>() ?? const [];

  Set<DateTime> freezeDaySet() => freezeDates
      .map(DateTime.tryParse)
      .whereType<DateTime>()
      .map((d) => DateTime(d.year, d.month, d.day))
      .toSet();

  Future<void> init() async {
    if (_initialized) return;
    _box = await openBoxSafely<dynamic>('streak');
    _initialized = true;
    _refreshNotifier();
  }

  /// Call when a quiz or SRS session completes. Derives the streak from the
  /// full practice history, so partial-session days count and freezes are
  /// charged to the week of the missed day.
  Future<StreakEvent> recordActivity() async {
    if (!streakEnabled) return StreakEvent.disabled;

    final today = DateTime.now();
    final todayD = DateTime(today.year, today.month, today.day);
    final todayStr = _dateStr(todayD);
    final prevLast = lastActivityDate;

    final studied = <DateTime>{...StatisticsService().getActiveDays(), todayD};
    await recomputeFromHistory(studied);

    if (prevLast == todayStr) return StreakEvent.sameDay;

    StreakEvent event;
    if (prevLast == null) {
      event = StreakEvent.continued;
    } else {
      final lastDt = DateTime.parse(prevLast);
      final gap = todayD
          .difference(DateTime(lastDt.year, lastDt.month, lastDt.day))
          .inDays -
          1;
      if (gap <= 0) {
        event = StreakEvent.continued;
      } else {
        final frozen = freezeDaySet();
        var allBridged = true;
        for (var i = 1; i <= gap; i++) {
          final m = lastDt.add(Duration(days: i));
          if (!frozen.contains(DateTime(m.year, m.month, m.day))) {
            allBridged = false;
            break;
          }
        }
        event = allBridged ? StreakEvent.freezeUsed : StreakEvent.reset;
      }
    }

    // recomputeFromHistory already dropped today's reminder.
    return event;
  }

  /// Recomputes the streak when the app opens, and sets [pendingLapseNotice]
  /// once if it has just lapsed.
  Future<void> reconcileOnOpen(Set<DateTime> studiedDays, {DateTime? now}) async {
    if (!streakEnabled) return;
    final today = now ?? DateTime.now();
    final calc = _calc(studiedDays, today);
    await _persist(calc, now: today);
    if (calc.lapsed && calc.run > 1 && calc.last != null) {
      final marker = _dateStr(calc.last!);
      if ((_box.get(_kLapseNotified) as String?) != marker) {
        pendingLapseNotice = calc.run;
        await _box.put(_kLapseNotified, marker);
      }
    }
  }

  Future<void> setStreakEnabled(bool v) async {
    await _box.put(_kStreakEnabledAt,
        SettingsService().clock().toUtc().toIso8601String());
    await _applyStreakEnabled(v);
  }

  /// The toggle syncs last-write-wins on its change time. Reminder settings
  /// stay on this device.
  Map<String, dynamic> exportEnabledForSync() => {
        'value': streakEnabled,
        'updatedAt': _box.get(_kStreakEnabledAt) as String?,
      };

  /// Same rules as [SettingsService.mergeFromSync]. Returns whether the toggle
  /// changed.
  Future<bool> mergeEnabledFromSync(Map<String, dynamic>? data,
      {required bool overwrite}) async {
    final value = data?['value'] as bool?;
    if (value == null) return false;
    final theirStamp = data!['updatedAt'] as String?;
    final theirs = DateTime.tryParse(theirStamp ?? '');
    if (!overwrite) {
      if (theirs == null) return false;
      final ours =
          DateTime.tryParse(_box.get(_kStreakEnabledAt) as String? ?? '');
      if (ours != null && !theirs.isAfter(ours)) return false;
    }
    if (theirStamp == null) {
      await _box.delete(_kStreakEnabledAt);
    } else {
      await _box.put(_kStreakEnabledAt, theirStamp);
    }
    if (value == streakEnabled) return false;
    await _applyStreakEnabled(value);
    return true;
  }

  Future<void> _applyStreakEnabled(bool v) async {
    await _box.put(_kStreakEnabled, v);
    _refreshNotifier();
    if (!v) {
      await NotificationService().cancelReminder();
    } else if (notifsEnabled) {
      await _reschedule();
    }
  }

  Future<void> setNotifsEnabled(bool v) async {
    await _box.put(_kNotifsEnabled, v);
    if (v && streakEnabled) {
      await _reschedule();
    } else {
      await NotificationService().cancelReminder();
    }
  }

  Future<void> setNotifTime(int hour, int minute) async {
    await _box.put(_kNotifsHour, hour);
    await _box.put(_kNotifsMinute, minute);
    if (notifsEnabled && streakEnabled) await _reschedule();
  }

  Future<void> setNotifsSound(bool v) async {
    await _box.put(_kNotifsSound, v);
    if (notifsEnabled && streakEnabled) await _reschedule();
  }

  Future<void> setNotifsVibration(bool v) async {
    await _box.put(_kNotifsVibration, v);
    if (notifsEnabled && streakEnabled) await _reschedule();
  }

  /// Call on app start and after a language change: the reminder text is fixed
  /// when it is scheduled.
  Future<void> refreshReminder() async {
    if (notifsEnabled && streakEnabled) await _reschedule();
  }

  /// Normal sync: only ever raises the highest streak.
  Future<void> mergeHighestStreak(int remoteHighest) async {
    if (remoteHighest > highestStreak) {
      await _box.put(_kHighestStreak, remoteHighest);
      _refreshNotifier();
    }
  }

  /// Hard sync: may also lower the highest streak.
  Future<void> setHighestStreak(int value) async {
    await _box.put(_kHighestStreak, value);
    _refreshNotifier();
  }

  /// Rebuilds the streak from [studiedDays] and re-registers the reminder.
  ///
  /// After a sync merges both histories, both devices reach the same streak in
  /// any sync order. The run is anchored at the most recent studied day, not at
  /// today.
  Future<void> recomputeFromHistory(Set<DateTime> studiedDays,
      {DateTime? now}) async {
    final today = now ?? DateTime.now();
    await _persist(_calc(studiedDays, today), now: today);
    await refreshReminder();
  }

  /// Pure; [_persist] stores the result.
  _StreakCalc _calc(Set<DateTime> studiedDays, DateTime today) {
    final todayD = DateTime(today.year, today.month, today.day);

    final days = studiedDays
        .map((d) => DateTime(d.year, d.month, d.day))
        .toSet()
        .toList()
      ..sort((a, b) => b.compareTo(a));

    if (days.isEmpty) {
      return const _StreakCalc(
        current: 0,
        run: 0,
        last: null,
        bridged: [],
        lapsed: false,
        freezesUsedThisWeek: 0,
      );
    }

    final latest = days.first;
    var run = 1;
    final bridged = <String>[];
    final weekUsed = <String, int>{}; // Monday 'YYYY-MM-DD' -> freezes used

    var prev = latest;
    for (var i = 1; i < days.length; i++) {
      final cur = days[i];
      final gap = prev.difference(cur).inDays - 1;

      if (gap == 0) {
        run++;
        prev = cur;
        continue;
      }

      final tentative = <String>[];
      final tentativeWeek = <String, int>{};
      var bridgeable = true;
      for (var d = 1; d <= gap; d++) {
        final missed = cur.add(Duration(days: d));
        final wk = _dateStr(_monday(missed));
        final used = (weekUsed[wk] ?? 0) + (tentativeWeek[wk] ?? 0);
        if (used < maxFreezesPerWeek) {
          tentativeWeek[wk] = (tentativeWeek[wk] ?? 0) + 1;
          tentative.add(_dateStr(missed));
        } else {
          bridgeable = false;
          break;
        }
      }
      if (!bridgeable) break; // The run ends at [prev].

      tentativeWeek.forEach((k, v) => weekUsed[k] = (weekUsed[k] ?? 0) + v);
      bridged.addAll(tentative);
      run++;
      prev = cur;
    }

    // Today itself does not count as missed, since it can still be practised.
    var lapsed = false;
    final trailingMissed = todayD.difference(latest).inDays - 1;
    for (var d = 1; d <= trailingMissed; d++) {
      final missed = latest.add(Duration(days: d));
      final wk = _dateStr(_monday(missed));
      if ((weekUsed[wk] ?? 0) < maxFreezesPerWeek) {
        weekUsed[wk] = (weekUsed[wk] ?? 0) + 1;
      } else {
        lapsed = true;
        break;
      }
    }

    final thisMonday = _dateStr(_monday(todayD));
    final freezesThisWeek = bridged
        .where((d) => _dateStr(_monday(DateTime.parse(d))) == thisMonday)
        .length;

    bridged.sort();
    return _StreakCalc(
      current: lapsed ? 0 : run,
      run: run,
      last: latest,
      bridged: bridged,
      lapsed: lapsed,
      freezesUsedThisWeek: freezesThisWeek,
    );
  }

  /// The highest streak is raised to [run], never lowered.
  Future<void> _persist(_StreakCalc calc, {DateTime? now}) async {
    final priorHighest = highestStreak;
    await _box.put(_kStreakCount, calc.current);
    if (calc.last != null) {
      await _box.put(_kLastActivity, _dateStr(calc.last!));
    } else {
      await _box.delete(_kLastActivity);
    }
    await _box.put(_kFreezeDates, calc.bridged);
    await _box.put(_kWeekAnchor, _dateStr(_monday(now ?? DateTime.now())));
    await _box.put(_kFreezesUsed, calc.freezesUsedThisWeek);
    await _box.put(
        _kHighestStreak, priorHighest > calc.run ? priorHighest : calc.run);
    _refreshNotifier();
  }

  Future<void> resetStreak() async {
    await _box.put(_kStreakCount, 0);
    await _box.delete(_kLastActivity);
    await _box.put(_kFreezesUsed, 0);
    _refreshNotifier();
  }

  static String _dateStr(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.day.toString().padLeft(2, '0')}';

  static DateTime _monday(DateTime dt) =>
      DateTime(dt.year, dt.month, dt.day)
          .subtract(Duration(days: dt.weekday - 1));

  /// Skips today once it has been studied, whatever caused the reschedule.
  Future<void> _reschedule() => NotificationService().rescheduleReminder(
        hour: notifsHour,
        minute: notifsMinute,
        title: _notifTitle,
        body: SettingsService().l10n.streakReminderBody,
        sound: notifsSound,
        vibration: notifsVibration,
        skipToday: lastActivityDate == _dateStr(DateTime.now()),
      );

  void _refreshNotifier() {
    final today = DateTime.now();
    final yesterday = DateTime(today.year, today.month, today.day)
        .subtract(const Duration(days: 1));
    streakNotifier.value = StreakState(
      streakCount: currentStreak,
      highestStreak: highestStreak,
      freezesRemaining: freezesRemainingThisWeek,
      streakEnabled: streakEnabled,
      completedToday: lastActivityDate == _dateStr(today),
      usedFreezeYesterday: freezeDaySet().contains(yesterday),
    );
  }
}
