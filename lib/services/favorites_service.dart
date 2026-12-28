import 'package:hive/hive.dart';
import 'package:leerlus/utils/hive_safe_open.dart';

class FavoritesService {
  static const String boxName = 'favoritesBox';
  static const String tombstoneBoxName = 'favoriteTombstones';

  static final FavoritesService _instance = FavoritesService._internal();
  factory FavoritesService() => _instance;
  FavoritesService._internal();

  // quizId -> addedAt ISO. Legacy rows hold the quizId as value (see
  // [favoriteAddedAt]).
  late Box<String> _box;
  // quizId -> deletedAt ISO, so unfavorites propagate in a sync.
  late Box<String> _tombstoneBox;
  bool _initialized = false;

  static final DateTime _epoch = DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> init() async {
    if (_initialized) return;
    _box = await _open(boxName);
    _tombstoneBox = await _open(tombstoneBoxName);
    _initialized = true;
  }

  Future<Box<String>> _open(String name) => openBoxSafely<String>(name);

  List<String> get allFavorites => _box.keys.cast<String>().toList();
  bool isFavorite(String quizId) => _box.containsKey(quizId);

  Future<void> addFavorite(String quizId) async {
    await _box.put(quizId, DateTime.now().toIso8601String());
    await _tombstoneBox.delete(quizId);
  }

  Future<void> removeFavorite(String quizId) async {
    await _box.delete(quizId);
    await _tombstoneBox.put(quizId, DateTime.now().toIso8601String());
  }

  List<String> getAllFavoriteIds() => _box.keys.cast<String>().toList();

  /// Epoch 0 for legacy entries, so any newer unfavorite or re-favorite wins.
  DateTime favoriteAddedAt(String quizId) {
    final v = _box.get(quizId);
    return (v != null ? DateTime.tryParse(v) : null) ?? _epoch;
  }

  /// quizId -> deletedAt.
  Map<String, DateTime> getFavoriteTombstones() {
    final out = <String, DateTime>{};
    for (final key in _tombstoneBox.keys.cast<String>()) {
      final v = _tombstoneBox.get(key);
      final ts = v != null ? DateTime.tryParse(v) : null;
      if (ts != null) out[key] = ts;
    }
    return out;
  }

  /// Adds a favorite from sync, unless a newer local unfavorite overrides it.
  Future<void> applyFavoriteAdd(String quizId, DateTime addedAt) async {
    final t = _tombstoneBox.get(quizId);
    final tts = t != null ? DateTime.tryParse(t) : null;
    if (tts != null && tts.isAfter(addedAt)) return; // unfavorite wins
    if (tts != null) await _tombstoneBox.delete(quizId);
    if (isFavorite(quizId) && favoriteAddedAt(quizId).isAfter(addedAt)) return;
    await _box.put(quizId, addedAt.toIso8601String());
  }

  /// Applies an unfavorite from sync, unless the favorite is newer.
  Future<void> applyFavoriteTombstone(String quizId, DateTime deletedAt) async {
    final existing = _tombstoneBox.get(quizId);
    final ex = existing != null ? DateTime.tryParse(existing) : null;
    if (ex == null || deletedAt.isAfter(ex)) {
      await _tombstoneBox.put(quizId, deletedAt.toIso8601String());
    }
    if (isFavorite(quizId) && !favoriteAddedAt(quizId).isAfter(deletedAt)) {
      await _box.delete(quizId);
    }
  }

  Future<void> clearAll() async {
    await _box.clear();
    await _tombstoneBox.clear();
  }
}
