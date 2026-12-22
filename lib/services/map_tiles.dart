import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// One map tile: zoom level and column/row in the Web Mercator tile grid.
@immutable
class TileKey {
  final int z, x, y;

  const TileKey(this.z, this.x, this.y);

  TileKey? get parent => z == 0 ? null : TileKey(z - 1, x >> 1, y >> 1);

  @override
  bool operator ==(Object other) =>
      other is TileKey && other.z == z && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(z, x, y);

  @override
  String toString() => '$z/$x/$y';
}

/// Web Mercator tile maths, with Mercator coordinates in radians and y
/// pointing down (as `.lmap` files store them, see [MapGeo]).
abstract final class TileMath {
  static const maxZoom = 18;

  /// Logical pixels a tile is drawn at (OSM tiles are 256 px images).
  static const tileSize = 256.0;

  /// Mercator units per tile at zoom [z].
  static double tileSpan(int z) => 2 * math.pi / (1 << z);

  /// The zoom whose tiles show at about [tileSize] logical pixels when one
  /// Mercator radian is [pxPerRadian] logical pixels on screen.
  static int zoomFor(double pxPerRadian) {
    final z = (math.log(pxPerRadian * 2 * math.pi / tileSize) / math.ln2).round();
    return z.clamp(0, maxZoom);
  }

  /// The tile at zoom [z] containing Mercator point ([mx], [my]).
  static TileKey tileAt(int z, double mx, double my) {
    final n = 1 << z;
    final x = ((mx + math.pi) / tileSpan(z)).floor().clamp(0, n - 1);
    final y = ((my + math.pi) / tileSpan(z)).floor().clamp(0, n - 1);
    return TileKey(z, x, y);
  }

  /// The tile's top-left corner in Mercator coordinates.
  static (double, double) origin(TileKey t) =>
      (t.x * tileSpan(t.z) - math.pi, t.y * tileSpan(t.z) - math.pi);
}

/// Online map tiles for map questions: the OpenStreetMap standard style from
/// tile.openstreetmap.org, which needs no API key. Tiles once seen are kept on
/// disk, so a map looked at online also works offline afterwards.
///
/// Follows the OSM tile usage policy: an identifying User-Agent, at most
/// [_maxConcurrent] requests at a time, only for tiles the view still wants,
/// tiles cached locally, no bulk prefetching, and a failed tile is not asked
/// again for [_retryAfter]. Notifies listeners when a tile becomes available.
///
/// [reachable] turns false when a download fails for lack of a connection, and
/// the map then draws its offline style. While a map is open ([watch]), one
/// tile is tried again every [_retryAfter] until the server answers, and at
/// once when a map opens or the app returns to the foreground.
///
/// A network failure also throws the HTTP client away: on Android its pooled
/// connections go stale after the app is suspended or the phone switches
/// networks, and a request on such a client can keep failing until the app
/// restarts. The next request builds a new one.
///
/// (CARTO's basemaps, used before, now need an API key and answer without one
/// with a 200 "API key required" watermark image. Such placeholders are
/// refused rather than cached, see [_isPlaceholder].)
class MapTiles extends ChangeNotifier {
  static final MapTiles _instance = MapTiles._();
  factory MapTiles() => _instance;
  MapTiles._();

  static const attribution = '© OpenStreetMap contributors';

  static const _maxConcurrent = 2;
  static const _memoryCapacity = 64;
  static const _retryAfter = Duration(seconds: 30);
  static const _cacheFolder = 'osm';
  // Earlier tile caches to delete: 'voyager' holds CARTO watermark tiles.
  static const _oldCacheFolders = ['voyager'];

  http.Client Function() _clientFactory = _defaultClient;
  http.Client? _client;

  http.Client get _http => _client ??= _clientFactory();

  /// Short connect and idle timeouts, so a dead connection fails fast and an
  /// idle one is not reused after a long suspend.
  static http.Client _defaultClient() => IOClient(HttpClient()
    ..connectionTimeout = const Duration(seconds: 10)
    ..idleTimeout = const Duration(seconds: 10));

  /// Builds the HTTP client (tests). Setting it drops the current client.
  @visibleForTesting
  http.Client Function() get clientFactory => _clientFactory;
  @visibleForTesting
  set clientFactory(http.Client Function() factory) {
    _clientFactory = factory;
    _dropClient(_client);
  }

  /// Closes [client] (aborting its connections) and, if it is still the
  /// current one, lets the next request build a new one.
  void _dropClient(http.Client? client) {
    if (client == null) return;
    if (identical(_client, client)) _client = null;
    client.close();
  }

  // Insertion order is recency order: a hit is moved to the end.
  final _memory = <TileKey, ui.Image>{};
  final _inFlight = <TileKey>{};
  final _failedAt = <TileKey, DateTime>{};
  // Wanted but not started, most recently wanted last.
  final _queue = <TileKey>[];
  Directory? _dir;

  /// False after a download failed for lack of a connection, until one
  /// succeeds again. Tiles already on disk keep loading either way.
  final reachable = ValueNotifier<bool>(true);

  // The tile the view wanted most, used to probe the connection.
  TileKey? _lastWanted;
  int _watchers = 0;
  Timer? _probeTimer;
  bool _probing = false;
  AppLifecycleListener? _lifecycle;

  /// Points the disk cache at [dir] (tests).
  @visibleForTesting
  set cacheDir(Directory dir) => _dir = dir;

  /// A map showing online tiles is open: while [reachable] is false, keep
  /// checking whether the connection is back. Pair with [unwatch].
  void watch() {
    _watchers++;
    _lifecycle ??= AppLifecycleListener(onResume: _onResume);
    _updateProbe();
    if (!reachable.value) unawaited(probe());
  }

  /// Back from the background: the old connections may be dead, so start
  /// with a new client, and check at once if the map was offline.
  void _onResume() {
    if (_inFlight.isEmpty) _dropClient(_client);
    if (!reachable.value && _watchers > 0) unawaited(probe());
  }

  void unwatch() {
    if (_watchers > 0) _watchers--;
    _updateProbe();
  }

  void _setReachable(bool value) {
    if (reachable.value == value) return;
    // Tiles that failed while offline are worth asking for again at once.
    if (value) _failedAt.clear();
    reachable.value = value;
    _updateProbe();
  }

  void _updateProbe() {
    final needed = !reachable.value && _watchers > 0;
    if (!needed) {
      _probeTimer?.cancel();
      _probeTimer = null;
    } else {
      _probeTimer ??= Timer.periodic(_retryAfter, (_) => unawaited(probe()));
    }
  }

  /// Tries one tile to learn whether the server can be reached again.
  @visibleForTesting
  Future<void> probe() async {
    if (_probing) return;
    _probing = true;
    try {
      await _download(_lastWanted ?? const TileKey(0, 0, 0));
    } catch (_) {
      // Still offline: [_download] has already said so.
    } finally {
      _probing = false;
    }
  }

  /// The decoded tile if it is in memory; null otherwise. Does not load.
  ui.Image? peek(TileKey key) {
    final img = _memory.remove(key);
    if (img != null) _memory[key] = img;
    return img;
  }

  /// Replaces the wanted tiles with [keys], in priority order. Tiles already
  /// loading keep loading; queued ones no longer wanted are dropped, so
  /// panning across a map does not leave a backlog of stale requests.
  void want(List<TileKey> keys) {
    if (keys.isNotEmpty) _lastWanted = keys.first;
    _queue
      ..clear()
      ..addAll(keys.reversed.where((k) =>
          !_memory.containsKey(k) && !_inFlight.contains(k) && !_failedRecently(k)));
    _pump();
  }

  bool _failedRecently(TileKey k) {
    final at = _failedAt[k];
    return at != null && DateTime.now().difference(at) < _retryAfter;
  }

  void _pump() {
    while (_inFlight.length < _maxConcurrent && _queue.isNotEmpty) {
      final key = _queue.removeLast();
      _inFlight.add(key);
      unawaited(_load(key));
    }
  }

  Future<void> _load(TileKey key) async {
    try {
      final bytes = await _readDisk(key) ?? await _download(key);
      if (bytes == null) {
        _failedAt[key] = DateTime.now();
        return;
      }
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      _memory[key] = frame.image;
      while (_memory.length > _memoryCapacity) {
        _memory.remove(_memory.keys.first)!.dispose();
      }
      _failedAt.remove(key);
      notifyListeners();
    } catch (e) {
      debugPrint('MapTiles: $key failed: $e');
      _failedAt[key] = DateTime.now();
    } finally {
      _inFlight.remove(key);
      _pump();
    }
  }

  Future<File> _file(TileKey key) async {
    _dir ??= await _openCacheDir();
    return File(p.join(_dir!.path, '${key.z}', '${key.x}', '${key.y}.png'));
  }

  static Future<Directory> _openCacheDir() async {
    final root = p.join((await getApplicationCacheDirectory()).path, 'map_tiles');
    for (final old in _oldCacheFolders) {
      final dir = Directory(p.join(root, old));
      try {
        if (await dir.exists()) await dir.delete(recursive: true);
      } catch (e) {
        debugPrint('MapTiles: could not remove old cache $old: $e');
      }
    }
    return Directory(p.join(root, _cacheFolder));
  }

  /// A tile server's stand-in image (a watermark served with status 200),
  /// recognised by its `wm-` ETag. Never cached or shown.
  static bool _isPlaceholder(http.Response res) =>
      (res.headers['etag'] ?? '').replaceAll('"', '').startsWith('wm-');

  Future<Uint8List?> _readDisk(TileKey key) async {
    final f = await _file(key);
    return await f.exists() ? await f.readAsBytes() : null;
  }

  Future<Uint8List?> _download(TileKey key) async {
    final url = Uri.parse(
        'https://tile.openstreetmap.org/${key.z}/${key.x}/${key.y}.png');
    final client = _http;
    final http.Response res;
    try {
      res = await client.get(url, headers: const {
        'User-Agent': 'leerlus/1.0 (personal study app; map quizzes)',
      }).timeout(const Duration(seconds: 15));
    } catch (e) {
      if (e is SocketException ||
          e is TimeoutException ||
          e is http.ClientException ||
          e is TlsException) {
        _dropClient(client);
        _setReachable(false);
      }
      rethrow;
    }
    // Any answer at all means the server is reachable; a 404 is about the tile.
    _setReachable(true);
    if (res.statusCode != 200 || res.bodyBytes.isEmpty) return null;
    if (_isPlaceholder(res)) {
      debugPrint('MapTiles: $key: the server sent a placeholder image');
      return null;
    }
    final f = await _file(key);
    await f.parent.create(recursive: true);
    await f.writeAsBytes(res.bodyBytes, flush: false);
    return res.bodyBytes;
  }
}
