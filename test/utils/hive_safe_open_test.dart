import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/src/hive_impl.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/utils/hive_safe_open.dart';
import 'package:path/path.dart' as p;

/// [openBoxSafely] never silently loses a box: an unreadable file is copied
/// aside before the box is reset, and an already open box is never reset.
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('hive_safe_open_test');
    hiveHomePath = dir.path;
  });

  tearDown(() async {
    hiveHomePath = null;
    await dir.delete(recursive: true);
  });

  test('an unreadable box is quarantined before it is reset', () async {
    final writer = HiveImpl()..init(dir.path);
    writer.registerAdapter(UserQuestionDataAdapter());
    final box = await writer.openBox<UserQuestionData>('cards');
    await box.put('q1', UserQuestionData(questionId: 'q1', streak: 4));
    await writer.close();
    final original =
        await File(p.join(dir.path, 'cards.hive')).readAsBytes();

    // A build without the adapter cannot read the file (unknown type id).
    // Hive also reports the failed open on an internal future nobody
    // listens to, so keep that out of the test zone.
    final reader = HiveImpl()..init(dir.path);
    final reopened = await runZonedGuarded(
        () => openBoxSafely<dynamic>('cards', hive: reader), (_, _) {});
    expect(reopened!.isEmpty, isTrue);
    await reader.close();

    final quarantined =
        Directory(p.join(dir.path, 'backups', 'corrupt')).listSync();
    expect(quarantined, hasLength(1));
    expect(await (quarantined.single as File).readAsBytes(), original);
  });

  test('a box that is already open is never reset', () async {
    final hive = HiveImpl()..init(dir.path);
    final box = await hive.openBox<String>('names');
    await box.put('a', 'kept');

    await expectLater(
        openBoxSafely<int>('names', hive: hive), throwsA(anything));
    expect(box.get('a'), 'kept');
    expect(Directory(p.join(dir.path, 'backups')).existsSync(), isFalse);
    await hive.close();
  });
}
