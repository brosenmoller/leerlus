import 'dart:math' as math;

import 'package:hive/hive.dart';
import 'package:leerlus/utils/hive_safe_open.dart';
import 'package:uuid/uuid.dart';

/// One entry of an [OriginLog]: identified by the device that recorded it
/// and its sequence number there.
abstract class OriginLogEntry {
  const OriginLogEntry();

  String get origin;
  int get seq;
  Map<String, dynamic> toJson();

  String get key => '$origin:$seq';
}

/// An append-only, synced log in its own Hive box.
///
/// Entries are keyed `origin:seq`: each device numbers its own entries 1, 2,
/// 3, ... under a random origin id. Sync therefore only has to exchange
/// "heads" (the highest seq seen per origin) and send what the other side is
/// missing, and merging is a plain union: idempotent, never double counted.
/// Hard sync unions too, since a log is history, not state.
abstract class OriginLog<E extends OriginLogEntry> {
  OriginLog(this._boxName);

  final String _boxName;

  /// Null for an entry that does not parse, so one bad row from a peer cannot
  /// abort a sync.
  E? parse(Map raw);

  // Meta keys share the box; entry keys always contain a ':' after a uuid, so
  // they never start with '_'.
  static const _kOrigin = '_origin';
  static const _kHeads = '_heads';

  Box? _box;

  Future<void> init() async {
    if (_box != null && _box!.isOpen) return;
    _box = await openBoxSafely<dynamic>(_boxName);
  }

  Box get _b {
    final box = _box;
    if (box == null) throw StateError('$runtimeType not initialized');
    return box;
  }

  String get _origin {
    var origin = _b.get(_kOrigin) as String?;
    if (origin == null) {
      origin = const Uuid().v4();
      _b.put(_kOrigin, origin);
    }
    return origin;
  }

  /// Highest sequence number held per origin.
  Map<String, int> get heads =>
      ((_b.get(_kHeads) as Map?) ?? const {}).map(
          (k, v) => MapEntry(k as String, (v as num).toInt()));

  int get length => _b.keys.where((k) => !(k as String).startsWith('_')).length;

  Iterable<E> get entries sync* {
    for (final key in _b.keys) {
      if ((key as String).startsWith('_')) continue;
      final e = parse(_b.get(key) as Map);
      if (e != null) yield e;
    }
  }

  /// Stores the entry [build] makes from this device's origin and next seq.
  Future<E> append(E Function(String origin, int seq) build) async {
    final origin = _origin;
    final h = heads;
    final entry = build(origin, (h[origin] ?? 0) + 1);
    await _b.put(entry.key, entry.toJson());
    await _b.put(_kHeads, {...h, origin: entry.seq});
    return entry;
  }

  /// Deletes this device's entry [key] (an undone answer). Entries of other
  /// origins are never removed. The head is deliberately not rewound: a seq
  /// gap is harmless (export compares against heads, merge is a union), while
  /// reusing a seq a peer may already hold would make it skip the new entry.
  /// If a sync ran since the entry was appended, the peer keeps its copy.
  Future<void> removeOwn(String key) async {
    if (!key.startsWith('$_origin:')) return;
    await _b.delete(key);
  }

  /// Entries the holder of [theirHeads] lacks: those past its head for their
  /// origin. An empty map (older peer) gets everything.
  List<Map<String, dynamic>> exportSince(Map<String, int> theirHeads) => [
        for (final e in entries)
          if (e.seq > (theirHeads[e.origin] ?? 0)) e.toJson(),
      ];

  /// Adds [incoming] entries not held yet. Returns how many were new.
  Future<int> merge(Iterable<Map> incoming) async {
    final h = heads;
    final toPut = <String, Map<String, dynamic>>{};
    for (final raw in incoming) {
      final e = parse(raw);
      if (e == null || _b.containsKey(e.key)) continue;
      toPut[e.key] = e.toJson();
      h[e.origin] = math.max(h[e.origin] ?? 0, e.seq);
    }
    if (toPut.isEmpty) return 0;
    await _b.putAll(toPut);
    await _b.put(_kHeads, h);
    return toPut.length;
  }

  /// Wipes the log (tests only).
  Future<void> debugClear() => _b.clear();
}
