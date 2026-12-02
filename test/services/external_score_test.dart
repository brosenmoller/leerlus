import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:leerlus/services/external_score_service.dart';

/// Tests for [ExternalScoreService]: same per-device numbering and union
/// merge as the review log. A device switch is `debugClear`, after which the
/// next record mints a new origin, like a second install.
void main() {
  late Directory tempDir;
  final scores = ExternalScoreService();

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('external_score_test');
    Hive.init(tempDir.path);
    await scores.init();
  });

  setUp(() => scores.debugClear());

  tearDownAll(() async {
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  List<Map> wire(List<Map<String, dynamic>> entries) =>
      (jsonDecode(jsonEncode(entries)) as List).cast<Map>();

  Future<void> play(String q, int correct, int total, int day) =>
      scores.record(
        questionId: q,
        correct: correct,
        total: total,
        playedAt: DateTime.utc(2026, 6, day, 12),
      );

  test('entriesFor returns one quiz oldest first', () async {
    await play('map', 30, 45, 3);
    await play('ecg', 8, 10, 1);
    await play('map', 38, 45, 1);
    final map = scores.entriesFor('map');
    expect(map.map((e) => e.correct), [38, 30]);
    expect(map.first.fraction, closeTo(38 / 45, 1e-9));
  });

  test('two devices exchange only what the other lacks, idempotently',
      () async {
    await play('map', 30, 45, 1);
    await play('map', 35, 45, 2);
    final fromA = wire(scores.exportSince(const {}));
    final originA = scores.heads.keys.single;

    await scores.debugClear(); // device B
    await play('map', 40, 45, 3);
    expect(await scores.merge(fromA), 2);
    expect(await scores.merge(fromA), 0);
    expect(scores.length, 3);

    // A holds its own two entries: only B's comes back.
    final back = scores.exportSince({originA: 2});
    expect(back.single['c'], 40);
  });

  test('malformed entries are skipped', () async {
    final added = await scores.merge(<Map>[
      {'o': 'x', 'n': 1, 'q': 'map', 't': 0, 'c': 5, 'm': 3},
      {'o': 'x', 'n': 2, 'q': 'map', 't': 0, 'c': 1, 'm': 0},
      {'o': 'x', 'n': 3, 'q': 'map'},
      {'o': 'x', 'n': 4, 'q': 'map', 't': 0, 'c': 2, 'm': 3},
    ]);
    expect(added, 1);
  });
}
