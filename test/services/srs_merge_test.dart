import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/services/srs_service.dart';

/// The merge of [SrsService.upsertUserData]. Disabling SRS does not advance
/// lastReviewed, and must still propagate.
void main() {
  late Directory tempDir;
  final srs = SrsService();

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('srs_merge_test');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(UserQuestionDataAdapter());
    }
    await srs.init();
  });

  setUp(() async {
    await Hive.box<UserQuestionData>(SrsService.boxName).clear();
  });

  tearDownAll(() async {
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  final t0 = DateTime(2026, 6, 1, 12);

  UserQuestionData stored(String id) =>
      Hive.box<UserQuestionData>(SrsService.boxName).get(id)!;

  test('incoming disable with newer enrollmentChangedAt wins over equal '
      'lastReviewed', () async {
    // Local: enrolled and reviewed at t0.
    await srs.upsertUserData(UserQuestionData(
      questionId: 'q1',
      streak: 3,
      intervalSeconds: 600,
      spacedRepetitionEnabled: true,
      enrollmentChangedAt: t0,
      lastReviewed: t0,
      nextReview: t0.add(const Duration(minutes: 10)),
    ));

    // Peer: same review history, disabled later.
    final changed = await srs.upsertUserData(UserQuestionData(
      questionId: 'q1',
      streak: 3,
      intervalSeconds: 600,
      spacedRepetitionEnabled: false,
      enrollmentChangedAt: t0.add(const Duration(minutes: 5)),
      lastReviewed: t0,
      nextReview: t0.add(const Duration(minutes: 10)),
    ));

    expect(changed, isTrue);
    expect(stored('q1').spacedRepetitionEnabled, isFalse,
        reason: 'a later disable must propagate even with equal lastReviewed');
  });

  test('older incoming enrollmentChangedAt does not override a newer local '
      'toggle', () async {
    await srs.upsertUserData(UserQuestionData(
      questionId: 'q2',
      spacedRepetitionEnabled: true,
      enrollmentChangedAt: t0.add(const Duration(minutes: 5)),
      lastReviewed: t0,
    ));

    await srs.upsertUserData(UserQuestionData(
      questionId: 'q2',
      spacedRepetitionEnabled: false,
      enrollmentChangedAt: t0, // older toggle
      lastReviewed: t0,
    ));

    expect(stored('q2').spacedRepetitionEnabled, isTrue);
  });

  test('legacy entries (no enrollmentChangedAt) fall back to lastReviewed',
      () async {
    await srs.upsertUserData(UserQuestionData(
      questionId: 'q3',
      spacedRepetitionEnabled: true,
      lastReviewed: t0,
    ));

    // Newer lastReviewed and no enrollmentChangedAt: last-write-wins.
    await srs.upsertUserData(UserQuestionData(
      questionId: 'q3',
      spacedRepetitionEnabled: false,
      lastReviewed: t0.add(const Duration(minutes: 5)),
    ));

    expect(stored('q3').spacedRepetitionEnabled, isFalse);
  });

  test('an entry that carries enrollmentChangedAt beats a legacy one that '
      'does not', () async {
    // Local entry without an enrollment timestamp.
    await srs.upsertUserData(UserQuestionData(
      questionId: 'q4',
      spacedRepetitionEnabled: true,
      lastReviewed: t0.add(const Duration(minutes: 10)),
    ));

    // An explicit disable wins despite an older lastReviewed.
    await srs.upsertUserData(UserQuestionData(
      questionId: 'q4',
      spacedRepetitionEnabled: false,
      enrollmentChangedAt: t0,
      lastReviewed: t0,
    ));

    expect(stored('q4').spacedRepetitionEnabled, isFalse,
        reason: 'an explicit toggle should beat a legacy write with no marker');
  });
}
