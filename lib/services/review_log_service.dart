import 'dart:math' as math;

import 'package:hive/hive.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:uuid/uuid.dart';

/// One SRS answer. Kept forever: it is what the FSRS optimizer trains on and
/// what the retention statistics are computed from.
class ReviewLogEntry {
  /// The device that recorded it, and its sequence number there. Together
  /// they are the entry's identity.
  final String origin;
  final int seq;
  final String questionId;
  final DateTime reviewedAt;
  final SrsQuality quality;

  /// The card's state before this answer (`fsrs.State` numbering, plus 0 for
  /// a card that was never studied). The optimizer only trains on cards whose
  /// history starts at 0.
  final int priorState;

  /// The scheduler that handled the answer (`SrsAlgorithm.name`).
  final String algorithm;

  const ReviewLogEntry({
    required this.origin,
    required this.seq,
    required this.questionId,
    required this.reviewedAt,
    required this.quality,
    required this.priorState,
    required this.algorithm,
  });

  static const int stateNew = 0;
  static const int stateLearning = 1;
  static const int stateReview = 2;
  static const int stateRelearning = 3;

  /// The state of [d] before an answer, for either scheduler.
  static int priorStateOf(UserQuestionData d) {
    if (d.fsrsState != null) return d.fsrsState!;
    if (!d.hasProgress) return stateNew;
    if (d.streak > 0) return stateReview;
    return d.intervalSeconds >= 24 * 3600 ? stateRelearning : stateLearning;
  }

  String get key => '$origin:$seq';

  Map<String, dynamic> toJson() => {
        'o': origin,
        'n': seq,
        'q': questionId,
        't': reviewedAt.toUtc().millisecondsSinceEpoch,
        'r': quality.index + 1,
        's': priorState,
        'a': algorithm,
      };

  /// Null for an entry that does not parse, so one bad row from a peer cannot
  /// abort a sync.
  static ReviewLogEntry? tryParse(Map raw) {
    try {
      final rating = (raw['r'] as num).toInt();
      if (rating < 1 || rating > 4) return null;
      return ReviewLogEntry(
        origin: raw['o'] as String,
        seq: (raw['n'] as num).toInt(),
        questionId: raw['q'] as String,
        reviewedAt: DateTime.fromMillisecondsSinceEpoch(
            (raw['t'] as num).toInt(),
            isUtc: true),
        quality: SrsQuality.values[rating - 1],
        priorState: (raw['s'] as num?)?.toInt() ?? stateNew,
        algorithm: raw['a'] as String? ?? 'sm2',
      );
    } catch (_) {
      return null;
    }
  }
}

/// Append-only log of every SRS answer, in the Hive box [boxName].
///
/// Entries are keyed `origin:seq`: each device numbers its own entries 1, 2,
/// 3, ... under a random origin id. Sync therefore only has to exchange
/// "heads" (the highest seq seen per origin) and send what the other side is
/// missing, and merging is a plain union: idempotent, never double counted.
/// Hard sync unions too, since the log is history, not state.
class ReviewLogService {
  static final ReviewLogService _instance = ReviewLogService._internal();
  factory ReviewLogService() => _instance;
  ReviewLogService._internal();

  static const String boxName = 'reviewLogs';

  // Meta keys share the box; entry keys always contain a ':' after a uuid, so
  // they never start with '_'.
  static const _kOrigin = '_origin';
  static const _kHeads = '_heads';

  Box? _box;

  Future<void> init() async {
    if (_box != null && _box!.isOpen) return;
    try {
      _box = await Hive.openBox(boxName);
    } catch (_) {
      await Hive.deleteBoxFromDisk(boxName);
      _box = await Hive.openBox(boxName);
    }
  }

  Box get _b {
    final box = _box;
    if (box == null) throw StateError('ReviewLogService not initialized');
    return box;
  }

  String get _origin {
    var origin = _b.get(_kOrigin) as String?;
    if (origin == null) {
      origin = const Uuid().v4();
      _b.put(_kOrigin, origin);
    }
    return origin;
  }

  /// Highest sequence number held per origin.
  Map<String, int> get heads =>
      ((_b.get(_kHeads) as Map?) ?? const {}).map(
          (k, v) => MapEntry(k as String, (v as num).toInt()));

  int get length => _b.keys.where((k) => !(k as String).startsWith('_')).length;

  Iterable<ReviewLogEntry> get entries sync* {
    for (final key in _b.keys) {
      if ((key as String).startsWith('_')) continue;
      final e = ReviewLogEntry.tryParse(_b.get(key) as Map);
      if (e != null) yield e;
    }
  }

  /// Records an answer to [questionId]. [priorState] is the card's state
  /// before the answer ([ReviewLogEntry.priorStateOf]).
  Future<void> record({
    required String questionId,
    required SrsQuality quality,
    required int priorState,
    required String algorithm,
    DateTime? reviewedAt,
  }) async {
    final origin = _origin;
    final h = heads;
    final seq = (h[origin] ?? 0) + 1;
    final entry = ReviewLogEntry(
      origin: origin,
      seq: seq,
      questionId: questionId,
      reviewedAt: (reviewedAt ?? DateTime.now()).toUtc(),
      quality: quality,
      priorState: priorState,
      algorithm: algorithm,
    );
    await _b.put(entry.key, entry.toJson());
    await _b.put(_kHeads, {...h, origin: seq});
  }

  /// Entries the holder of [theirHeads] lacks: those past its head for their
  /// origin. An empty map (older peer) gets everything.
  List<Map<String, dynamic>> exportSince(Map<String, int> theirHeads) => [
        for (final e in entries)
          if (e.seq > (theirHeads[e.origin] ?? 0)) e.toJson(),
      ];

  /// Adds [incoming] entries not held yet. Returns how many were new.
  Future<int> merge(Iterable<Map> incoming) async {
    final h = heads;
    final toPut = <String, Map<String, dynamic>>{};
    for (final raw in incoming) {
      final e = ReviewLogEntry.tryParse(raw);
      if (e == null || _b.containsKey(e.key)) continue;
      toPut[e.key] = e.toJson();
      h[e.origin] = math.max(h[e.origin] ?? 0, e.seq);
    }
    if (toPut.isEmpty) return 0;
    await _b.putAll(toPut);
    await _b.put(_kHeads, h);
    return toPut.length;
  }

  /// The log as CSV for `tool/fsrs_optimize.py`, oldest first.
  String toCsv() {
    final rows = entries.toList()
      ..sort((a, b) => a.reviewedAt.compareTo(b.reviewedAt));
    final buf = StringBuffer(
        'question_id,reviewed_at_ms,rating,prior_state,algorithm\n');
    for (final e in rows) {
      buf.writeln('${e.questionId},${e.reviewedAt.millisecondsSinceEpoch},'
          '${e.quality.index + 1},${e.priorState},${e.algorithm}');
    }
    return buf.toString();
  }

  /// Wipes the log (tests only).
  Future<void> debugClear() => _b.clear();
}
