import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Matrix4, Size;
import 'package:leerlus/models/map_data.dart';
import 'package:leerlus/utils/image_storage.dart';

/// Keeps the last few parsed `.lmap` files. Parsing runs in an isolate; only
/// the [Path] building is on the UI isolate.
class MapCache {
  static final MapCache _instance = MapCache._();
  factory MapCache() => _instance;
  MapCache._();

  static const _capacity = 3;

  // Insertion order is recency order.
  final _maps = <String, Future<MapData>>{};
  // The loaded maps of [_maps], for [peek].
  final _ready = <String, MapData>{};

  /// The view the last shown map was left at. Only the last map's, so a
  /// question on another map starts zoomed out.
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
    // A failed load is not cached, so a retry after a sync can succeed.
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

  /// Lets a widget draw an already loaded map in its first frame.
  MapData? peek(String name) => _maps.containsKey(name) ? _ready[name] : null;

  ({Matrix4 matrix, Size size})? viewFor(String name) {
    final v = _lastView;
    return v == null || v.name != name
        ? null
        : (matrix: v.matrix.clone(), size: v.size);
  }

  void rememberView(String name, Matrix4 view, Size size) =>
      _lastView = (name: name, matrix: view.clone(), size: size);

  /// Called when a session starts, since a view lasts one session only.
  void forgetView() => _lastView = null;

  @visibleForTesting
  void clear() {
    _maps.clear();
    _ready.clear();
    _lastView = null;
  }
}
