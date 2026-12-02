import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/services/review_log_service.dart';

/// Tests for [ReviewLogService]: per-device sequence numbers, heads-based
/// delta sync and union merging. A device switch is `debugClear`, after which
/// the next record mints a new origin, like a second install.
void main() {
  late Directory tempDir;
  final log = ReviewLogService();

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('review_log_test');
    Hive.init(tempDir.path);
    await log.init();
  });

  setUp(() => log.debugClear());

  tearDownAll(() async {
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  /// Entries cross the wire as JSON, so round-trip them.
  List<Map> wire(List<Map<String, dynamic>> entries) =>
      (jsonDecode(jsonEncode(entries)) as List).cast<Map>();

  Future<void> answer(String q, SrsQuality quality, {int prior = 2}) =>
      log.record(
        questionId: q,
        quality: quality,
        priorState: prior,
        algorithm: 'fsrs',
        reviewedAt: DateTime.utc(2026, 6, 1, 12),
      );

  test('records number entries per device and advance the head', () async {
    await answer('q1', SrsQuality.good);
    await answer('q1', SrsQuality.again);
    expect(log.length, 2);
    final heads = log.heads;
    expect(heads.values.single, 2);
    final entries = log.entries.toList()..sort((a, b) => a.seq - b.seq);
    expect(entries.map((e) => e.quality),
        [SrsQuality.good, SrsQuality.again]);
    expect(entries.first.origin, heads.keys.single);
  });

  test('two devices sync only what the other lacks, and merging is '
      'idempotent', () async {
    await answer('q1', SrsQuality.good);
    await answer('q2', SrsQuality.hard);
    await answer('q3', SrsQuality.easy);
    final fromA = wire(log.exportSince(const {}));
    final originA = log.heads.keys.single;

    await log.debugClear(); // device B
    await answer('q1', SrsQuality.again);
    await answer('q4', SrsQuality.good);
    final originB = log.heads.keys.single;
    expect(originB, isNot(originA));

    expect(await log.merge(fromA), 3);
    expect(log.length, 5);
    expect(log.heads, {originA: 3, originB: 2});

    // Receiving the same entries again, or our own back, adds nothing.
    expect(await log.merge(fromA), 0);
    expect(await log.merge(wire(log.exportSince(const {}))), 0);
    expect(log.length, 5);

    // A holds A:3, so B only owes it its own two.
    final forA = log.exportSince({originA: 3});
    expect(forA, hasLength(2));
    expect(forA.every((e) => e['o'] == originB), isTrue);
    expect(log.exportSince(log.heads), isEmpty);

    // B keeps numbering its own entries after the merge.
    await answer('q5', SrsQuality.good);
    expect(log.heads[originB], 3);
  });

  test('malformed incoming entries are skipped', () async {
    expect(
        await log.merge([
          {'o': 'x', 'n': 1, 'q': 'q1', 't': 0, 'r': 9},
          {'garbage': true},
          {'o': 'x', 'n': 2, 'q': 'q1', 't': 0, 'r': 3, 's': 0, 'a': 'sm2'},
        ]),
        1);
    expect(log.heads, {'x': 2});
  });

  test('CSV export lists answers oldest first', () async {
    await log.merge([
      {'o': 'x', 'n': 2, 'q': 'b', 't': 2000, 'r': 1, 's': 2, 'a': 'fsrs'},
      {'o': 'x', 'n': 1, 'q': 'a', 't': 1000, 'r': 3, 's': 0, 'a': 'sm2'},
    ]);
    expect(
        log.toCsv(),
        'question_id,reviewed_at_ms,rating,prior_state,algorithm\n'
        'a,1000,3,0,sm2\n'
        'b,2000,1,2,fsrs\n');
  });

  test('priorStateOf maps both schedulers onto the FSRS states', () {
    UserQuestionData card({int streak = 0, double interval = 0}) =>
        UserQuestionData(
            questionId: 'q', streak: streak, intervalSeconds: interval);
    expect(ReviewLogEntry.priorStateOf(card()), ReviewLogEntry.stateNew);
    expect(ReviewLogEntry.priorStateOf(card(interval: 60)),
        ReviewLogEntry.stateLearning);
    expect(ReviewLogEntry.priorStateOf(card(interval: 3 * 86400.0)),
        ReviewLogEntry.stateRelearning);
    expect(ReviewLogEntry.priorStateOf(card(streak: 2, interval: 86400)),
        ReviewLogEntry.stateReview);
    expect(ReviewLogEntry.priorStateOf(card()..fsrsState = 3), 3);
  });
}
