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

  test('MapRegionConfig carries its layer, and writes it only when set', () {
    const layered = MapRegionConfig(regionId: 'berlin', layer: 'cities');
    expect(layered.toJson(), {'regionId': 'berlin', 'layer': 'cities'});
    expect(MapRegionConfig.fromJson(layered.toJson()).layer, 'cities');
    expect(const MapRegionConfig(regionId: 'x').toJson(), {'regionId': 'x'});
    expect(MapRegionConfig.fromJson(const {'regionId': 'x'}).layer, isNull);
  });

  group('layers', () {
    // One country map for two quizzes: `states` (the two halves 0..50 and
    // 50..100 of the land 0..100 x 0..50) and `cities` (two small squares
    // on that land, which is also the context).
    late MapData shared;

    setUp(() {
      shared = MapData.fromBytes(gzip.encode(utf8.encode(jsonEncode({
        'v': 1,
        'w': 100,
        'h': 100,
        'regions': [
          {
            'id': 'west',
            'name': 'West',
            'layer': 'states',
            'rings': [
              [0, 0, 50, 0, 50, 50, 0, 50],
            ],
          },
          {
            'id': 'east',
            'name': 'East',
            'layer': 'states',
            'rings': [
              [50, 0, 100, 0, 100, 50, 50, 50],
            ],
          },
          {
            'id': 'west',
            'name': 'Westtown',
            'layer': 'cities',
            'rings': [
              [10, 10, 14, 10, 14, 14, 10, 14],
            ],
          },
          {
            'id': 'port',
            'name': 'Port',
            'layer': 'cities',
            'rings': [
              [80, 10, 84, 10, 84, 14, 80, 14],
            ],
          },
        ],
        'context': [
          [0, 0, 100, 0, 100, 50, 0, 50],
        ],
        'places': [
          {'n': 'Westtown', 'x': 12, 'y': 12, 'r': 2},
        ],
        'layers': {
          'cities': {'places': false, 'points': true},
        },
      }))));
    });

    test('a layer shows only its own regions, ids unique per layer', () {
      final states = shared.forLayer('states');
      final cities = shared.forLayer('cities');
      expect(states.regions.map((r) => r.id), ['west', 'east']);
      expect(cities.regions.map((r) => r.id), ['west', 'port']);
      expect(states.region('west')!.name, 'West');
      expect(cities.region('west')!.name, 'Westtown');
      expect(cities.region('east'), isNull);
    });

    test('a tap only hits the layer of the question', () {
      final cities = shared.forLayer('cities');
      expect(cities.hitTest(const Offset(30, 30)), isNull,
          reason: 'inside the state West, but no city there');
      expect(cities.hitTest(const Offset(12, 12))?.name, 'Westtown');
      expect(shared.forLayer('states').hitTest(const Offset(12, 12))?.name,
          'West');
    });

    test('layer options: places hidden, regions drawn as points', () {
      final cities = shared.forLayer('cities');
      expect(cities.places, isEmpty);
      expect(cities.points, isTrue);
      final states = shared.forLayer('states');
      expect(states.places.map((p) => p.name), ['Westtown']);
      expect(states.points, isFalse);
    });

    test('layer style: water and relief read, anything else ignored', () {
      final raw = MapData.decodeRaw(gzip.encode(utf8.encode(jsonEncode({
        'v': 1,
        'w': 10,
        'h': 10,
        'regions': [
          {'id': 'a', 'name': 'A', 'layer': 'rivers', 'rings': [[0, 0, 1, 0, 1, 1]]},
          {'id': 'b', 'name': 'B', 'layer': 'ranges', 'rings': [[0, 0, 1, 0, 1, 1]]},
          {'id': 'c', 'name': 'C', 'layer': 'other', 'rings': [[0, 0, 1, 0, 1, 1]]},
        ],
        'layers': {
          'rivers': {'style': 'water'},
          'ranges': {'style': 'relief'},
          'other': {'style': 'lava'},
        },
      }))));
      final map = MapData.fromRaw(raw);
      expect(map.forLayer('rivers').style, MapLayerOptions.water);
      expect(map.forLayer('ranges').style, MapLayerOptions.relief);
      expect(map.forLayer('other').style, isNull);
      expect(map.forLayer('rivers').points, isFalse);
      expect(shared.forLayer('states').style, isNull);
    });

    test('land is the context and every region, in any layer', () {
      final cities = shared.forLayer('cities');
      expect(cities.onLand(const Offset(30, 30)), isTrue);
      expect(cities.onLand(const Offset(30, 80)), isFalse, reason: 'the sea');
    });

    test('views are cached; no layer, or a map without layers, is the map',
        () {
      expect(identical(shared.forLayer('cities'), shared.forLayer('cities')),
          isTrue);
      expect(identical(shared.forLayer(null), shared), isTrue);
      expect(map.forLayer(null).regions.length, 3);
      expect(map.regions.every((r) => r.layer == null), isTrue);
    });
  });
}
