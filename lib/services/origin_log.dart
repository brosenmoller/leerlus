import 'dart:math' as math;

import 'package:hive/hive.dart';
import 'package:leerlus/utils/hive_safe_open.dart';
import 'package:uuid/uuid.dart';

/// Identified by the recording device and its sequence number there.
abstract class OriginLogEntry {
  const OriginLogEntry();

  String get origin;
  int get seq;
  Map<String, dynamic> toJson();

  String get key => '$origin:$seq';
}

/// An append-only, synced log in its own Hive box.
///
/// Each device numbers its entries under a random origin id, keyed
/// `origin:seq`. Sync exchanges the highest seq per origin ("heads") and sends
/// what the other side lacks. Merging is an idempotent union, in a hard sync
/// too.
abstract class OriginLog<E extends OriginLogEntry> {
  OriginLog(this._boxName);

  final String _boxName;

  /// Null when unparseable, so one bad row cannot abort a sync.
  E? parse(Map raw);

  // Entry keys start with a uuid, so never with '_'.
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

  /// Highest seq held per origin.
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

  /// [build] receives this device's origin and the next seq.
  Future<E> append(E Function(String origin, int seq) build) async {
    final origin = _origin;
    final h = heads;
    final entry = build(origin, (h[origin] ?? 0) + 1);
    await _b.put(entry.key, entry.toJson());
    await _b.put(_kHeads, {...h, origin: entry.seq});
    return entry;
  }

  /// Deletes an entry of this device. The head is not rewound: a gap is
  /// harmless, but a peer would skip an entry with a reused seq. A peer that
  /// already synced keeps its copy.
  Future<void> removeOwn(String key) async {
    if (!key.startsWith('$_origin:')) return;
    await _b.delete(key);
  }

  /// Entries past [theirHeads]. An empty map (older peer) gets everything.
  List<Map<String, dynamic>> exportSince(Map<String, int> theirHeads) => [
        for (final e in entries)
          if (e.seq > (theirHeads[e.origin] ?? 0)) e.toJson(),
      ];

  /// Returns how many entries were new.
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

  Future<void> debugClear() => _b.clear();
}
