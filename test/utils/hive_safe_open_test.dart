import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/src/hive_impl.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/utils/hive_safe_open.dart';
import 'package:path/path.dart' as p;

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

    // An unknown type id makes the file unreadable. Hive also reports the error
    // on an internal future, which the zone catches.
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
