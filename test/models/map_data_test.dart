import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:leerlus/models/answer_configs.dart';
import 'package:leerlus/models/map_data.dart';

/// `.lmap` parsing and the tap hit test of mapRegion questions.
///
/// The test map is a 100x100 grid with:
///  - `big`: the square 0..60 x 0..60 with a hole 20..40 (an enclave),
///  - `enclave`: the square 20..40 filling that hole,
///  - `tiny`: a 1x1 island at 80..81,
/// and a context ring (grey land) at 90..100.
List<int> _lmapBytes({int version = 1}) {
  final doc = {
    'v': version,
    'w': 100,
    'h': 100,
    'regions': [
      {
        'id': 'big',
        'name': 'Big',
        'rings': [
          [0, 0, 60, 0, 60, 60, 0, 60],
          [20, 20, 40, 20, 40, 40, 20, 40],
        ],
      },
      {
        'id': 'enclave',
        'name': 'Enclave',
        'rings': [
          [20, 20, 40, 20, 40, 40, 20, 40],
        ],
      },
      {
        'id': 'tiny',
        'name': 'Tiny',
        'rings': [
          [80, 80, 81, 80, 81, 81, 80, 81],
        ],
      },
    ],
    'context': [
      [90, 90, 100, 90, 100, 100, 90, 100],
    ],
  };
  return gzip.encode(utf8.encode(jsonEncode(doc)));
}

void main() {
  late MapData map;

  setUp(() => map = MapData.fromBytes(_lmapBytes()));

  test('parses size, regions and bounds', () {
    expect(map.width, 100);
    expect(map.height, 100);
    expect(map.regions.map((r) => r.id), ['big', 'enclave', 'tiny']);
    expect(map.region('tiny')!.name, 'Tiny');
    expect(map.region('big')!.bounds, const Rect.fromLTRB(0, 0, 60, 60));
    expect(map.region('nope'), isNull);
  });

  test('rejects an unknown format version', () {
    expect(() => MapData.fromBytes(_lmapBytes(version: 2)),
        throwsFormatException);
  });

  test('a hole belongs to the enclave, not to the region around it', () {
    expect(map.hitTest(const Offset(10, 10))?.id, 'big');
    expect(map.hitTest(const Offset(30, 30))?.id, 'enclave');
    expect(map.region('big')!.contains(const Offset(30, 30)), isFalse);
  });

  test('a tap in the sea is no answer without tolerance', () {
    expect(map.hitTest(const Offset(70, 30)), isNull);
  });

  test('a tap just off the coast counts for the nearest region', () {
    expect(map.hitTest(const Offset(63, 30), tolerance: 5)?.id, 'big');
    expect(map.hitTest(const Offset(70, 30), tolerance: 5), isNull);
  });

  test('a tiny region is hit through its marker', () {
    final tiny = map.region('tiny')!;
    expect(map.hitTest(const Offset(84, 84)), isNull);
    expect(
      map
          .hitTest(const Offset(84, 84),
              markerRegions: [tiny], markerRadius: 6)
          ?.id,
      'tiny',
    );
  });

  test('a region wins over a nearby marker', () {
    final tiny = map.region('tiny')!;
    expect(
      map
          .hitTest(const Offset(59, 59),
              markerRegions: [tiny], markerRadius: 40)
          ?.id,
      'big',
    );
  });

  test('MapRegionConfig round trips', () {
    const config = MapRegionConfig(regionId: 'GM0363');
    expect(MapRegionConfig.fromJson(config.toJson()).regionId, 'GM0363');
    expect(MapRegionConfig.fromJson(const {}).regionId, '');
  });

  test('reads landmarks and the georeference', () {
    final bytes = gzip.encode(utf8.encode(jsonEncode({
      'v': 1,
      'w': 100,
      'h': 100,
      'regions': [
        {
          'id': 'a',
          'name': 'A',
          'rings': [
            [0, 0, 10, 0, 10, 10],
          ],
        },
      ],
      'geo': [1.5, -0.25, 1000],
      'lines': [
        {'k': 'road', 'pts': [0, 0, 50, 50]},
        {'k': 'river', 'pts': [10, 90, 90, 90, 90, 10]},
      ],
      'places': [
        {'n': 'Town', 'x': 30, 'y': 40, 'r': 8},
        {'n': 'Capital', 'x': 60, 'y': 60, 'r': 0},
        {'n': '', 'x': 1, 'y': 1, 'r': 0},
      ],
    })));
    final m = MapData.fromBytes(bytes);
    expect(m.geo!.x0, 1.5);
    expect(m.geo!.scale, 1000);
    expect(m.roads.getBounds(), const Rect.fromLTRB(0, 0, 50, 50));
    expect(m.rivers.getBounds(), const Rect.fromLTRB(10, 10, 90, 90));
    expect([for (final p in m.places) p.name], ['Capital', 'Town'],
        reason: 'most important first, nameless dropped');
    expect(m.places.last.position, const Offset(30, 40));
  });

  test('a map without the optional keys still loads', () {
    expect(map.geo, isNull);
    expect(map.places, isEmpty);
    expect(map.roads.getBounds(), Rect.zero);
  });
}
