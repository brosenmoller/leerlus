import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Matrix4, Size;
import 'package:leerlus/models/map_data.dart';
import 'package:leerlus/utils/image_storage.dart';

/// Loads `.lmap` files for mapRegion questions and keeps the last few parsed,
/// so a session over one quiz (whose questions all share one map) parses its
/// map once. Parsing runs in an isolate; only the [Path] building is on the UI
/// isolate.
class MapCache {
  static final MapCache _instance = MapCache._();
  factory MapCache() => _instance;
  MapCache._();

  static const _capacity = 3;

  // Insertion order is recency order: a hit is moved to the end.
  final _maps = <String, Future<MapData>>{};
  // The maps of [_maps] that finished loading, for [peek].
  final _ready = <String, MapData>{};

  /// The zoom/pan the last map shown was left at and the size of the view it
  /// was in, so the next question on the same map starts exactly where the
  /// last one ended. Only the last map's: a question on another map starts
  /// zoomed out, and so does returning to a map after one in between. Each
  /// session starts zoomed out too: the session screens call [forgetView].
  ({String name, Matrix4 matrix, Size size})? _lastView;

  Future<MapData> load(String name) {
    final cached = _maps.remove(name);
    if (cached != null) {
      _maps[name] = cached;
      return cached;
    }
    final future = _parse(name);
    _maps[name] = future;
    future.then<void>((map) {
      if (identical(_maps[name], future)) _ready[name] = map;
    }, onError: (Object _) {});
    // A failed load is not cached, so a later attempt (after a sync brought
    // the file in) can succeed.
    future.then<void>((_) {}, onError: (Object _) {
      if (identical(_maps[name], future)) _maps.remove(name);
    });
    while (_maps.length > _capacity) {
      _ready.remove(_maps.keys.first);
      _maps.remove(_maps.keys.first);
    }
    return future;
  }

  static Future<MapData> _parse(String name) async {
    final bytes = await mediaFileFor(name).readAsBytes();
    final raw = await compute(MapData.decodeRaw, bytes);
    return MapData.fromRaw(raw);
  }

  /// The map if it already finished loading, so a widget can draw it in its
  /// first frame instead of waiting a frame for the future.
  MapData? peek(String name) => _maps.containsKey(name) ? _ready[name] : null;

  ({Matrix4 matrix, Size size})? viewFor(String name) {
    final v = _lastView;
    return v == null || v.name != name
        ? null
        : (matrix: v.matrix.clone(), size: v.size);
  }

  void rememberView(String name, Matrix4 view, Size size) =>
      _lastView = (name: name, matrix: view.clone(), size: size);

  /// Drops the remembered view, so the next map shown starts zoomed out.
  /// Called when a quiz or SRS session starts: the view carries over between
  /// the questions of one session, never from one session to the next.
  void forgetView() => _lastView = null;

  @visibleForTesting
  void clear() {
    _maps.clear();
    _ready.clear();
    _lastView = null;
  }
}
