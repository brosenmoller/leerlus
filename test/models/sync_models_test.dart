import 'package:flutter_test/flutter_test.dart';
import 'package:leerlus/models/sync_models.dart';

/// Sync timestamps travel in UTC, so last-write-wins compares instants no
/// matter the time zone of either device, and older payloads still parse.
void main() {
  test('timestamps are sent in UTC and read back as the same instant', () {
    final local = DateTime(2026, 3, 29, 2, 30);
    final wire = encodeSyncTime(local);
    expect(wire, endsWith('Z'));
    final back = decodeSyncTime(wire);
    expect(back.isUtc, isFalse);
    expect(back, local);
  });

  test('a peer in another time zone compares by instant', () {
    // 12:00 at UTC+2 is 10:00 UTC: earlier than 11:00 UTC.
    final peer = DateTime.parse('2026-06-01T12:00:00+02:00');
    final ours = DateTime.utc(2026, 6, 1, 11);
    final tomb = SyncTombstone.fromJson(SyncTombstone(
            entityId: 'q', entityType: 'question', deletedAt: peer)
        .toJson());
    expect(tomb.deletedAt.isBefore(ours), isTrue);
  });

  test('an older payload without an offset still parses as local time', () {
    final entry = SyncEntry.fromJson({
      'id': 'f',
      'createdAt': '2026-06-01T12:00:00.000',
      'updatedAt': '2026-06-01T12:30:00.000',
    });
    expect(entry.createdAt, DateTime(2026, 6, 1, 12));
    expect(entry.updatedAt, DateTime(2026, 6, 1, 12, 30));
  });
}
