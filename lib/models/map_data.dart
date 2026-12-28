import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// A tappable region. Its rings (outlines and holes) fill even-odd, in grid
/// coordinates.
class MapRegion {
  final String id;
  final String name;
  final List<Float32List> rings;

  /// See [MapData.forLayer]. Null on a map without layers.
  final String? layer;
  final Rect bounds;
  final Path path;

  MapRegion(
      {required this.id, required this.name, required this.rings, this.layer})
      : bounds = _boundsOf(rings),
        path = _pathOf(rings);

  /// Even-odd over all rings, so a point in an enclave is outside.
  bool contains(Offset p) {
    if (!bounds.contains(p)) return false;
    var inside = false;
    for (final r in rings) {
      final n = r.length ~/ 2;
      for (var i = 0, j = n - 1; i < n; j = i++) {
        final xi = r[2 * i], yi = r[2 * i + 1];
        final xj = r[2 * j], yj = r[2 * j + 1];
        if ((yi > p.dy) != (yj > p.dy) &&
            p.dx < (xj - xi) * (p.dy - yi) / (yj - yi) + xi) {
          inside = !inside;
        }
      }
    }
    return inside;
  }

  double distanceTo(Offset p) {
    var best = double.infinity;
    for (final r in rings) {
      final n = r.length ~/ 2;
      for (var i = 0, j = n - 1; i < n; j = i++) {
        final d = _segmentDistance(
            p, r[2 * j], r[2 * j + 1], r[2 * i], r[2 * i + 1]);
        if (d < best) best = d;
      }
    }
    return best;
  }

  static double _segmentDistance(
      Offset p, double x1, double y1, double x2, double y2) {
    final dx = x2 - x1, dy = y2 - y1;
    final len2 = dx * dx + dy * dy;
    var t = len2 == 0 ? 0.0 : ((p.dx - x1) * dx + (p.dy - y1) * dy) / len2;
    t = t.clamp(0.0, 1.0);
    final cx = x1 + t * dx - p.dx, cy = y1 + t * dy - p.dy;
    return math.sqrt(cx * cx + cy * cy);
  }

  static Rect _boundsOf(List<Float32List> rings) {
    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    for (final r in rings) {
      for (var i = 0; i < r.length; i += 2) {
        minX = math.min(minX, r[i]);
        maxX = math.max(maxX, r[i]);
        minY = math.min(minY, r[i + 1]);
        maxY = math.max(maxY, r[i + 1]);
      }
    }
    if (minX > maxX) return Rect.zero;
    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }

  static Path _pathOf(List<Float32List> rings) {
    final path = Path()..fillType = PathFillType.evenOdd;
    for (final r in rings) {
      _addRing(path, r);
    }
    return path;
  }
}

void _addRing(Path path, Float32List r) {
  if (r.length < 6) return;
  path.moveTo(r[0], r[1]);
  for (var i = 2; i < r.length; i += 2) {
    path.lineTo(r[i], r[i + 1]);
  }
  path.close();
}

/// A landmark. Lower [rank] is more important (Natural Earth scalerank: 0 is a
/// capital, 10 a small town).
class MapPlace {
  final String name;
  final Offset position;
  final int rank;

  const MapPlace(this.name, this.position, this.rank);
}

/// Places the grid on the Web Mercator plane: grid point `g` is Mercator `g /
/// scale + (x0, y0)`, in radians with y down.
class MapGeo {
  final double x0;
  final double y0;
  final double scale;

  const MapGeo(this.x0, this.y0, this.scale);

  Offset toGrid(double mx, double my) =>
      Offset((mx - x0) * scale, (my - y0) * scale);

  (double, double) toMercator(Offset g) => (g.dx / scale + x0, g.dy / scale + y0);
}

/// Options of one layer (the `.lmap`'s `layers` map).
class MapLayerOptions {
  /// Off where the place labels would give the answers away.
  final bool places;

  /// The regions are places on the land. They show only with borders on.
  final bool points;

  /// [water] or [relief], drawn on the land with borders off too. Null =
  /// ordinary regions.
  final String? style;

  static const water = 'water';
  static const relief = 'relief';

  const MapLayerOptions({this.places = true, this.points = false, this.style});
}

/// A parsed `.lmap` file: gzipped JSON written by lus_builder's Mapquizdata.
///
/// `{v: 1, w, h, regions: [{id, name, layer, rings: [[x0, y0, ...]]}], context:
/// [[...]], geo: [x0, y0, scale], lines: [{k, pts}], places: [{n, x, y, r}],
/// layers: {name: {places, points, style}}}`
///
/// Coordinates are projected and quantized into a `w` x `h` grid. `context` is
/// non-tappable neighbouring land, `lines` (roads, rivers) and `places` are
/// offline landmarks, `geo` positions online tiles. All keys but `regions` are
/// optional.
class MapData {
  final double width;
  final double height;
  final List<MapRegion> regions;
  final Path context;
  final Path roads;
  final Path rivers;
  final List<MapPlace> places;
  final MapGeo? geo;

  /// See [MapLayerOptions.points].
  final bool points;

  /// See [MapLayerOptions.style].
  final String? style;

  /// The regions of all layers.
  final List<MapRegion> land;
  final Map<String, MapLayerOptions> layerOptions;
  final Map<String, MapRegion> _byId;
  final Map<String, MapData> _layers = {};

  MapData({
    required this.width,
    required this.height,
    required this.regions,
    required this.context,
    Path? roads,
    Path? rivers,
    this.places = const [],
    this.geo,
    this.points = false,
    this.style,
    List<MapRegion>? land,
    this.layerOptions = const {},
  })  : roads = roads ?? Path(),
        rivers = rivers ?? Path(),
        land = land ?? regions,
        _byId = {for (final r in regions) r.id: r};

  MapRegion? region(String id) => _byId[id];

  /// The map with only the regions and options of [layer]; null is the whole
  /// map. Cached, so the paths are built once.
  MapData forLayer(String? layer) {
    if (layer == null || layer.isEmpty) return this;
    return _layers.putIfAbsent(layer, () {
      final options = layerOptions[layer] ?? const MapLayerOptions();
      return MapData(
        width: width,
        height: height,
        regions: [for (final r in regions) if (r.layer == layer) r],
        context: context,
        roads: roads,
        rivers: rivers,
        places: options.places ? places : const [],
        geo: geo,
        points: options.points,
        style: options.style,
        land: land,
        layerOptions: layerOptions,
      );
    });
  }

  /// Whether [p] is on the context or any region. A tap there is a miss; a tap
  /// at sea is ignored.
  bool onLand(Offset p) =>
      context.contains(p) || land.any((r) => r.contains(p));

  /// Not isolate-safe, since it builds [Path]s; see [decodeRaw].
  factory MapData.fromBytes(List<int> bytes) => MapData.fromRaw(decodeRaw(bytes));

  /// The isolate-safe half of parsing.
  static RawMapData decodeRaw(List<int> bytes) {
    final json = jsonDecode(utf8.decode(gzip.decode(bytes))) as Map<String, dynamic>;
    final version = json['v'];
    if (version != 1) {
      throw FormatException('Unsupported .lmap version $version');
    }
    Float32List ring(dynamic flat) =>
        Float32List.fromList([for (final v in flat as List) (v as num).toDouble()]);
    return RawMapData(
      width: (json['w'] as num).toDouble(),
      height: (json['h'] as num).toDouble(),
      regions: [
        for (final r in json['regions'] as List)
          (
            id: (r['id']).toString(),
            name: (r['name'] ?? '').toString(),
            rings: [for (final q in r['rings'] as List) ring(q)],
            layer: r['layer']?.toString(),
          ),
      ],
      layers: {
        for (final e in ((json['layers'] as Map?) ?? const {}).entries)
          e.key.toString(): (
            places: (e.value as Map?)?['places'] != false,
            points: (e.value as Map?)?['points'] == true,
            style: switch ((e.value as Map?)?['style']) {
              final String s
                  when s == MapLayerOptions.water || s == MapLayerOptions.relief =>
                s,
              _ => null,
            },
          ),
      },
      context: [for (final q in (json['context'] as List?) ?? const []) ring(q)],
      lines: [
        for (final l in (json['lines'] as List?) ?? const [])
          (kind: (l['k'] ?? '').toString(), points: ring(l['pts'])),
      ],
      places: [
        for (final p in (json['places'] as List?) ?? const [])
          (
            name: (p['n'] ?? '').toString(),
            x: (p['x'] as num).toDouble(),
            y: (p['y'] as num).toDouble(),
            rank: (p['r'] as num?)?.toInt() ?? 10,
          ),
      ],
      geo: switch (json['geo']) {
        [final num x0, final num y0, final num scale] when scale > 0 =>
          (x0: x0.toDouble(), y0: y0.toDouble(), scale: scale.toDouble()),
        _ => null,
      },
    );
  }

  factory MapData.fromRaw(RawMapData raw) {
    final context = Path();
    for (final r in raw.context) {
      _addRing(context, r);
    }
    final roads = Path();
    final rivers = Path();
    for (final l in raw.lines) {
      final pts = l.points;
      if (pts.length < 4) continue;
      final path = l.kind == 'river' ? rivers : roads;
      path.moveTo(pts[0], pts[1]);
      for (var i = 2; i < pts.length; i += 2) {
        path.lineTo(pts[i], pts[i + 1]);
      }
    }
    final geo = raw.geo;
    return MapData(
      width: raw.width,
      height: raw.height,
      regions: [
        for (final r in raw.regions)
          MapRegion(id: r.id, name: r.name, rings: r.rings, layer: r.layer),
      ],
      context: context,
      roads: roads,
      rivers: rivers,
      places: [
        for (final p in raw.places)
          if (p.name.isNotEmpty) MapPlace(p.name, Offset(p.x, p.y), p.rank),
      ]..sort((a, b) => a.rank.compareTo(b.rank)),
      geo: geo == null ? null : MapGeo(geo.x0, geo.y0, geo.scale),
      layerOptions: {
        for (final e in raw.layers.entries)
          e.key: MapLayerOptions(
              places: e.value.places,
              points: e.value.points,
              style: e.value.style),
      },
    );
  }

  /// The region containing [p], else a [markerRegions] region whose
  /// [markerRadius] circle contains it, else the nearest outline within
  /// [tolerance]. Distances are in grid units.
  MapRegion? hitTest(
    Offset p, {
    double tolerance = 0,
    Iterable<MapRegion> markerRegions = const [],
    double markerRadius = 0,
  }) {
    for (final r in regions) {
      if (r.contains(p)) return r;
    }
    MapRegion? best;
    var bestDistance = double.infinity;
    for (final r in markerRegions) {
      final d = (r.bounds.center - p).distance;
      if (d <= markerRadius && d < bestDistance) {
        best = r;
        bestDistance = d;
      }
    }
    if (best != null) return best;
    if (tolerance <= 0) return null;
    for (final r in regions) {
      if (!r.bounds.inflate(tolerance).contains(p)) continue;
      final d = r.distanceTo(p);
      if (d <= tolerance && d < bestDistance) {
        best = r;
        bestDistance = d;
      }
    }
    return best;
  }
}

typedef RawRegion = ({
  String id,
  String name,
  List<Float32List> rings,
  String? layer,
});
typedef RawLayer = ({bool places, bool points, String? style});
typedef RawLine = ({String kind, Float32List points});
typedef RawPlace = ({String name, double x, double y, int rank});
typedef RawGeo = ({double x0, double y0, double scale});

/// A map before its [Path]s are built, so it can cross isolates.
class RawMapData {
  final double width;
  final double height;
  final List<RawRegion> regions;
  final List<Float32List> context;
  final List<RawLine> lines;
  final List<RawPlace> places;
  final RawGeo? geo;
  final Map<String, RawLayer> layers;

  const RawMapData({
    required this.width,
    required this.height,
    required this.regions,
    required this.context,
    this.lines = const [],
    this.places = const [],
    this.geo,
    this.layers = const {},
  });
}
