import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:leerlus/models/map_data.dart';
import 'package:leerlus/services/map_tiles.dart';

/// Tile maths for the online map background, checked against the standard
/// slippy-map formulas (OpenStreetMap wiki).
void main() {
  // Mercator as `.lmap` files store it: radians, y pointing down.
  (double, double) mercator(double lon, double lat) {
    final phi = lat * math.pi / 180;
    return (lon * math.pi / 180, -math.log(math.tan(math.pi / 4 + phi / 2)));
  }

  test('the tile containing a place', () {
    final (ax, ay) = mercator(4.9, 52.37); // Amsterdam
    expect(TileMath.tileAt(10, ax, ay), const TileKey(10, 525, 336));
    final (rx, ry) = mercator(-43.2, -22.9); // Rio de Janeiro
    expect(TileMath.tileAt(12, rx, ry), const TileKey(12, 1556, 2315));
  });

  test('a tile origin maps back into the same tile', () {
    const t = TileKey(10, 525, 336);
    final (ox, oy) = TileMath.origin(t);
    final span = TileMath.tileSpan(10);
    expect(TileMath.tileAt(10, ox + span / 2, oy + span / 2), t);
  });

  test('the zoom shows tiles at about 256 px', () {
    // At zoom z the world (2 pi radians) is 256 * 2^z pixels.
    for (final z in [3, 8, 14]) {
      final pxPerRadian = 256 * (1 << z) / (2 * math.pi);
      expect(TileMath.zoomFor(pxPerRadian), z);
    }
    expect(TileMath.zoomFor(1e12), TileMath.maxZoom);
    expect(TileMath.zoomFor(1e-6), 0);
  });

  test('a parent covers its four children', () {
    expect(const TileKey(5, 11, 20).parent, const TileKey(4, 5, 10));
    expect(const TileKey(0, 0, 0).parent, isNull);
  });

  test('grid and Mercator convert both ways', () {
    const geo = MapGeo(1.65, -0.10, 287610.5);
    final g = geo.toGrid(1.66, -0.09);
    expect(g.dx, closeTo(2876.105, 1e-6));
    final (mx, my) = geo.toMercator(g);
    expect(mx, closeTo(1.66, 1e-12));
    expect(my, closeTo(-0.09, 1e-12));
  });
}
