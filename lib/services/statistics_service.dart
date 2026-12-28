import 'dart:math';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';
import 'package:leerlus/models/user_question_data.dart' show SrsQuality;
import 'package:leerlus/utils/hive_safe_open.dart';

/// Study statistics, stored as grow-only counters: `{originId: count}` maps.
///
/// A device increments only its own origin, reads sum across origins, and
/// [mergeFromSync] takes the max per origin, so syncing is additive and
/// idempotent. Counts that predate this scheme belong to the shared
/// [legacyOrigin].
class StatisticsService {
  StatisticsService._internal();
  static final StatisticsService _instance = StatisticsService._internal();
  factory StatisticsService() => _instance;

  static const String boxName = 'statistics';

  static const _kAnswered = 'answered';
  static const _kCorrect = 'correct';
  static const _kSrsRevisions = 'srs_revisions';
  static const _kSessions = 'sessions';
  static const _kPerfectSessions = 'perfect_sessions';

  static const _kAnswerTypeCounts = 'stats_answer_type_counts';
  static const _kSrsQuality = 'stats_srs_quality';
  static const _kTotalPerfectSessions = 'stats_total_perfect_sessions';

  /// Written by older builds; deleted on init.
  static const _kLegacyBestCombo = 'stats_best_combo';

  /// Never exported: a hard sync must not replace this device's identity.
  static const _kOriginId = 'stats_origin_id';

  /// Origin of counts that predate per-device counters.
  static const String legacyOrigin = 'legacy';

  late Box _box;
  bool _initialized = false;
  String? _originId;

  Future<void> init() async {
    if (_initialized) return;
    _box = await openBoxSafely<dynamic>(boxName);
    _initialized = true;
    _originId ??= _resolveOriginId();
    if (_box.containsKey(_kLegacyBestCombo)) await _box.delete(_kLegacyBestCombo);
  }

  String get _originKey => _originId ??= _resolveOriginId();

  String _resolveOriginId() {
    final stored = _box.get(_kOriginId);
    if (stored is String && stored.isNotEmpty) return stored;
    final generated = const Uuid().v4();
    _box.put(_kOriginId, generated);
    return generated;
  }

  /// Simulates another device against the same box.
  @visibleForTesting
  Future<void> debugUseOrigin(String originId) async {
    _originId = originId;
    await _box.put(_kOriginId, originId);
  }

  static String _todayKey() => _dateKey(DateTime.now());

  static String _dateKey(DateTime dt) {
    return 'stats_day_${dt.year.toString().padLeft(4, '0')}-'
        '${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')}';
  }

  // ── Counter primitives ───────────────────────────────────────

  /// Accepts a bare int (older data, attributed to [legacyOrigin]) or a
  /// `{originId: count}` map.
  static Map<String, int> _counter(dynamic raw) {
    if (raw == null) return {};
    if (raw is num) return {legacyOrigin: raw.toInt()};
    return Map<String, int>.from(
        (raw as Map).map((k, v) => MapEntry(k as String, (v as num).toInt())));
  }

  static int _total(Map<String, int> counter) =>
      counter.values.fold(0, (a, b) => a + b);

  /// Per-origin max.
  static Map<String, int> _mergeCounters(
      Map<String, int> local, Map<String, int> remote) {
    final out = Map<String, int>.from(local);
    for (final e in remote.entries) {
      out[e.key] = max(out[e.key] ?? 0, e.value);
    }
    return out;
  }

  Map<String, int> _bump(Map<String, int> counter) {
    final out = Map<String, int>.from(counter);
    out[_originKey] = (out[_originKey] ?? 0) + 1;
    return out;
  }

  // ── Stored-shape readers ─────────────────────────────────────

  /// metric → {origin: count}
  Map<String, Map<String, int>> _readDayCounters(String key) {
    final raw = _box.get(key);
    if (raw == null) return {};
    return (raw as Map).map((k, v) => MapEntry(k as String, _counter(v)));
  }

  /// metric → total across origins
  Map<String, int> _readDay(String key) =>
      _readDayCounters(key).map((k, v) => MapEntry(k, _total(v)));

  /// type → metric → {origin: count}
  Map<String, Map<String, Map<String, int>>> _readAnswerTypeCounters() {
    final raw = _box.get(_kAnswerTypeCounts);
    if (raw == null) return {};
    return (raw as Map).map((type, bucket) => MapEntry(type as String,
        (bucket as Map).map((m, v) => MapEntry(m as String, _counter(v)))));
  }

  /// quality → {origin: count}
  Map<String, Map<String, int>> _readSrsQualityCounters() {
    final raw = _box.get(_kSrsQuality);
    if (raw == null) return {};
    return (raw as Map).map((k, v) => MapEntry(k as String, _counter(v)));
  }

  Map<String, int> _readPerfectSessionCounter() =>
      _counter(_box.get(_kTotalPerfectSessions));

  // ── Recording ────────────────────────────────────────────────

  void recordAnswer(String answerType, bool wasCorrect, bool isSrsMode) {
    final key = _todayKey();
    final day = _readDayCounters(key);
    day[_kAnswered] = _bump(day[_kAnswered] ?? {});
    if (wasCorrect) day[_kCorrect] = _bump(day[_kCorrect] ?? {});
    if (isSrsMode) day[_kSrsRevisions] = _bump(day[_kSrsRevisions] ?? {});
    _box.put(key, day);

    final atCounts = _readAnswerTypeCounters();
    final bucket = atCounts[answerType] ?? {};
    bucket['answered'] = _bump(bucket['answered'] ?? {});
    if (wasCorrect) bucket['correct'] = _bump(bucket['correct'] ?? {});
    atCounts[answerType] = bucket;
    _box.put(_kAnswerTypeCounts, atCounts);
  }

  Future<void> recordSrsQuality(SrsQuality quality) async {
    final counters = _readSrsQualityCounters();
    counters[quality.name] = _bump(counters[quality.name] ?? {});
    await _box.put(_kSrsQuality, counters);
  }

  Future<void> recordSessionComplete(bool isSrsSession) async {
    final key = _todayKey();
    final day = _readDayCounters(key);
    day[_kSessions] = _bump(day[_kSessions] ?? {});
    await _box.put(key, day);
  }

  Future<void> recordPerfectSession() async {
    final key = _todayKey();
    final day = _readDayCounters(key);
    day[_kPerfectSessions] = _bump(day[_kPerfectSessions] ?? {});
    await _box.put(key, day);

    await _box.put(
        _kTotalPerfectSessions, _bump(_readPerfectSessionCounter()));
  }

  // ── Computed getters ─────────────────────────────────────────

  Map<String, int>? getTodayData() {
    final day = _readDay(_todayKey());
    return day.isEmpty ? null : day;
  }

  List<String> _allDayKeysSorted() {
    return _box.keys
        .whereType<String>()
        .where((k) => k.startsWith('stats_day_'))
        .toList()
      ..sort();
  }

  int getTotalAnswered() => _allDayKeysSorted().fold(0,
      (s, k) => s + (_readDay(k)[_kAnswered] ?? 0));

  int getTotalCorrect() => _allDayKeysSorted().fold(0,
      (s, k) => s + (_readDay(k)[_kCorrect] ?? 0));

  int getTotalSrsRevisions() => _allDayKeysSorted().fold(0,
      (s, k) => s + (_readDay(k)[_kSrsRevisions] ?? 0));

  int getTotalSessions() => _allDayKeysSorted().fold(0,
      (s, k) => s + (_readDay(k)[_kSessions] ?? 0));

  /// From [from]'s day onwards.
  ({int answered, int correct}) totalsSince(DateTime from) {
    final first = _dateKey(from);
    var answered = 0, correct = 0;
    for (final k in _allDayKeysSorted()) {
      if (k.compareTo(first) < 0) continue;
      final day = _readDay(k);
      answered += day[_kAnswered] ?? 0;
      correct += day[_kCorrect] ?? 0;
    }
    return (answered: answered, correct: correct);
  }

  int getBestDayCount() {
    int best = 0;
    for (final k in _allDayKeysSorted()) {
      final count = _readDay(k)[_kAnswered] ?? 0;
      if (count > best) best = count;
    }
    return best;
  }

  String? getBestDayKey() {
    String? bestKey;
    int best = 0;
    for (final k in _allDayKeysSorted()) {
      final count = _readDay(k)[_kAnswered] ?? 0;
      if (count > best) {
        best = count;
        bestKey = k;
      }
    }
    return bestKey;
  }

  // 1 = Mon, 7 = Sun; null without data.
  int? getMostActiveWeekday() {
    final totals = List<int>.filled(8, 0);
    for (final k in _allDayKeysSorted()) {
      final dateStr = k.substring('stats_day_'.length);
      final dt = DateTime.tryParse(dateStr);
      if (dt == null) continue;
      totals[dt.weekday] += _readDay(k)[_kAnswered] ?? 0;
    }
    int best = 0, bestDay = 0;
    for (int i = 1; i <= 7; i++) {
      if (totals[i] > best) {
        best = totals[i];
        bestDay = i;
      }
    }
    return bestDay == 0 ? null : bestDay;
  }

  /// Date-only days with at least one answered question.
  Set<DateTime> getActiveDays() {
    final out = <DateTime>{};
    for (final k in _allDayKeysSorted()) {
      if ((_readDay(k)[_kAnswered] ?? 0) > 0) {
        final dt = DateTime.tryParse(k.substring('stats_day_'.length));
        if (dt != null) out.add(DateTime(dt.year, dt.month, dt.day));
      }
    }
    return out;
  }

  /// Date-only keys; days without data are absent.
  Map<DateTime, int> answeredPerDay() {
    final out = <DateTime, int>{};
    for (final k in _allDayKeysSorted()) {
      final dt = DateTime.tryParse(k.substring('stats_day_'.length));
      if (dt == null) continue;
      out[DateTime(dt.year, dt.month, dt.day)] = _readDay(k)[_kAnswered] ?? 0;
    }
    return out;
  }

  Map<String, Map<String, int>> getAnswerTypeCounts() {
    return _readAnswerTypeCounters().map((type, bucket) =>
        MapEntry(type, bucket.map((m, c) => MapEntry(m, _total(c)))));
  }

  Map<String, int> getSrsQuality() {
    return _readSrsQualityCounters().map((q, c) => MapEntry(q, _total(c)));
  }

  int getTotalPerfectSessions() => _total(_readPerfectSessionCounter());

  // ── Sync ─────────────────────────────────────────────────────

  /// Exports two shapes: per-origin counters under `*V2`, and plain totals
  /// under the original keys for peers on older builds.
  Map<String, dynamic> exportForSync() {
    final dailyV2 = <String, dynamic>{};
    final dailyV1 = <String, dynamic>{};
    for (final key in _box.keys.whereType<String>()) {
      if (!key.startsWith('stats_day_')) continue;
      final counters = _readDayCounters(key);
      dailyV2[key] = counters;
      dailyV1[key] = counters.map((m, c) => MapEntry(m, _total(c)));
    }

    final atV2 = _readAnswerTypeCounters();
    final srsV2 = _readSrsQualityCounters();
    final perfectV2 = _readPerfectSessionCounter();

    return {
      'dailyData': dailyV1,
      'answerTypeCounts': atV2.map((type, bucket) =>
          MapEntry(type, bucket.map((m, c) => MapEntry(m, _total(c))))),
      'srsQuality': srsV2.map((q, c) => MapEntry(q, _total(c))),
      'totalPerfectSessions': _total(perfectV2),
      'dailyDataV2': dailyV2,
      'answerTypeCountsV2': atV2,
      'srsQualityV2': srsV2,
      'totalPerfectSessionsV2': perfectV2,
    };
  }

  /// Prefers the per-origin payload. Flat totals from an older peer land on
  /// [legacyOrigin].
  static dynamic _remoteSection(
          Map<String, dynamic> remote, String v1Key, String v2Key) =>
      remote[v2Key] ?? remote[v1Key];

  /// Returns whether any total grew.
  Future<bool> mergeFromSync(Map<String, dynamic> remote) async {
    bool changed = false;

    final remoteDailyRaw =
        (_remoteSection(remote, 'dailyData', 'dailyDataV2') as Map?) ?? {};
    for (final entry in remoteDailyRaw.entries) {
      final dayKey = entry.key as String;
      final remoteDay = (entry.value as Map)
          .map((k, v) => MapEntry(k as String, _counter(v)));
      final localDay = _readDayCounters(dayKey);
      final merged = <String, Map<String, int>>{};
      bool dayChanged = false;
      for (final metric in {...localDay.keys, ...remoteDay.keys}) {
        final local = localDay[metric] ?? {};
        final m = _mergeCounters(local, remoteDay[metric] ?? {});
        merged[metric] = m;
        // A missing metric equals a stored 0, so only growth counts as a
        // change.
        if (_total(m) != _total(local)) dayChanged = true;
      }
      if (dayChanged) {
        await _box.put(dayKey, merged);
        changed = true;
      }
    }

    final remoteAt = (_remoteSection(
            remote, 'answerTypeCounts', 'answerTypeCountsV2') as Map?) ??
        {};
    final localAt = _readAnswerTypeCounters();
    bool atChanged = false;
    for (final typeKey in {...localAt.keys, ...remoteAt.keys}) {
      final type = typeKey as String;
      final lb = localAt[type] ?? {};
      final rawRb = remoteAt[type];
      final rb = rawRb != null
          ? (rawRb as Map).map((k, v) => MapEntry(k as String, _counter(v)))
          : <String, Map<String, int>>{};
      final mergedBucket = <String, Map<String, int>>{};
      for (final metric in {'answered', 'correct', ...lb.keys, ...rb.keys}) {
        final local = lb[metric] ?? {};
        final m = _mergeCounters(local, rb[metric] ?? {});
        mergedBucket[metric] = m;
        if (_total(m) != _total(local)) atChanged = true;
      }
      localAt[type] = mergedBucket;
    }
    if (atChanged) {
      await _box.put(_kAnswerTypeCounts, localAt);
      changed = true;
    }

    final rawRemoteSrs =
        _remoteSection(remote, 'srsQuality', 'srsQualityV2') as Map?;
    final remoteSrs = rawRemoteSrs != null
        ? rawRemoteSrs.map((k, v) => MapEntry(k as String, _counter(v)))
        : <String, Map<String, int>>{};
    final localSrs = _readSrsQualityCounters();
    final mergedSrs = Map<String, Map<String, int>>.from(localSrs);
    bool srsChanged = false;
    for (final q in {'again', 'hard', 'good', 'easy', ...remoteSrs.keys}) {
      final local = localSrs[q] ?? {};
      final m = _mergeCounters(local, remoteSrs[q] ?? {});
      mergedSrs[q] = m;
      if (_total(m) != _total(local)) srsChanged = true;
    }
    if (srsChanged) {
      await _box.put(_kSrsQuality, mergedSrs);
      changed = true;
    }

    final localPerfect = _readPerfectSessionCounter();
    final mergedPerfect = _mergeCounters(
        localPerfect,
        _counter(_remoteSection(
            remote, 'totalPerfectSessions', 'totalPerfectSessionsV2')));
    if (_total(mergedPerfect) != _total(localPerfect)) {
      await _box.put(_kTotalPerfectSessions, mergedPerfect);
      changed = true;
    }

    return changed;
  }

  /// Mirrors [remote] exactly (hard sync), keeping this device's origin id so
  /// later counts still merge additively.
  Future<void> replaceFromSync(Map<String, dynamic> remote) async {
    // Written before anything is removed, so an interruption never leaves the
    // box empty.
    final next = <String, dynamic>{};
    final remoteDailyRaw =
        (_remoteSection(remote, 'dailyData', 'dailyDataV2') as Map?) ?? {};
    for (final entry in remoteDailyRaw.entries) {
      next[entry.key as String] = (entry.value as Map)
          .map((k, v) => MapEntry(k as String, _counter(v)));
    }

    final rawAt =
        _remoteSection(remote, 'answerTypeCounts', 'answerTypeCountsV2') as Map?;
    if (rawAt != null) {
      next[_kAnswerTypeCounts] = rawAt.map((type, bucket) => MapEntry(
          type as String,
          (bucket as Map).map((m, v) => MapEntry(m as String, _counter(v)))));
    }

    final rawSrs = _remoteSection(remote, 'srsQuality', 'srsQualityV2') as Map?;
    if (rawSrs != null) {
      next[_kSrsQuality] =
          rawSrs.map((k, v) => MapEntry(k as String, _counter(v)));
    }

    final rawPerfect = _remoteSection(
        remote, 'totalPerfectSessions', 'totalPerfectSessionsV2');
    if (rawPerfect != null) {
      next[_kTotalPerfectSessions] = _counter(rawPerfect);
    }

    await _box.putAll(next);

    final stale = _box.keys
        .whereType<String>()
        .where((k) =>
            (k.startsWith('stats_day_') ||
                k == _kAnswerTypeCounts ||
                k == _kSrsQuality ||
                k == _kTotalPerfectSessions) &&
            !next.containsKey(k))
        .toList();
    await _box.deleteAll(stale);
  }
}
