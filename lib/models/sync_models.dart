/// UTC, so devices in different time zones compare the same instant. Older
/// builds send local time without an offset, which still parses.
String encodeSyncTime(DateTime t) => t.toUtc().toIso8601String();

DateTime decodeSyncTime(String s) => DateTime.parse(s).toLocal();

DateTime? tryDecodeSyncTime(String? s) =>
    s == null ? null : DateTime.tryParse(s)?.toLocal();

class SyncPeer {
  final String deviceName;
  final String host;
  final int port;

  const SyncPeer({
    required this.deviceName,
    required this.host,
    required this.port,
  });

  @override
  bool operator ==(Object other) =>
      other is SyncPeer && other.host == host && other.port == port;

  @override
  int get hashCode => Object.hash(host, port);

  @override
  String toString() => '$deviceName ($host:$port)';
}

class SyncEntry {
  final String id;
  final DateTime createdAt;
  final String? contentHash;

  /// For last-write-wins. Null from an older peer.
  final DateTime? updatedAt;

  const SyncEntry({
    required this.id,
    required this.createdAt,
    this.contentHash,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'createdAt': encodeSyncTime(createdAt),
        if (contentHash != null) 'contentHash': contentHash,
        if (updatedAt != null) 'updatedAt': encodeSyncTime(updatedAt!),
      };

  factory SyncEntry.fromJson(Map<String, dynamic> json) => SyncEntry(
        id: json['id'] as String,
        createdAt: decodeSyncTime(json['createdAt'] as String),
        contentHash: json['contentHash'] as String?,
        updatedAt: json['updatedAt'] != null
            ? tryDecodeSyncTime(json['updatedAt'] as String)
            : null,
      );
}

/// A deletion to propagate. [entityType] is 'folder', 'quiz', 'question' or
/// 'favorite'.
class SyncTombstone {
  final String entityId;
  final String entityType;
  final DateTime deletedAt;

  const SyncTombstone({
    required this.entityId,
    required this.entityType,
    required this.deletedAt,
  });

  Map<String, dynamic> toJson() => {
        'entityId': entityId,
        'entityType': entityType,
        'deletedAt': encodeSyncTime(deletedAt),
      };

  factory SyncTombstone.fromJson(Map<String, dynamic> json) => SyncTombstone(
        entityId: json['entityId'] as String,
        entityType: json['entityType'] as String,
        deletedAt: decodeSyncTime(json['deletedAt'] as String),
      );
}

/// Empty when absent (older peer).
List<SyncTombstone> _tombstonesFromJson(dynamic raw) =>
    (raw as List?)
        ?.map((e) => SyncTombstone.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList() ??
    const [];

/// {origin: seq}
Map<String, int> _headsFromJson(dynamic raw) =>
    (raw as Map?)?.map((k, v) => MapEntry(k as String, (v as num).toInt())) ??
    const {};

/// {id: ISO timestamp}
Map<String, String> _strMapFromJson(dynamic raw) =>
    (raw as Map?)?.map((k, v) => MapEntry(k as String, v as String)) ??
    const {};

class SyncManifest {
  final List<SyncEntry> folders;
  final List<SyncEntry> quizzes;
  final List<SyncEntry> questions;
  final List<String> srsKeys;
  final List<String> favoriteSyncIds;

  /// Content and favorites. Empty from an older peer.
  final List<SyncTombstone> tombstones;

  /// quizId -> addedAt ISO. Empty from an older peer.
  final Map<String, String> favoriteAddedAt;

  /// What the sender already holds ([ReviewLogService.heads]). An older peer
  /// sends none and gets the whole log.
  final Map<String, int> reviewLogHeads;

  /// Same as [reviewLogHeads], for [ExternalScoreService].
  final Map<String, int> externalScoreHeads;

  const SyncManifest({
    required this.folders,
    required this.quizzes,
    required this.questions,
    required this.srsKeys,
    required this.favoriteSyncIds,
    this.tombstones = const [],
    this.favoriteAddedAt = const {},
    this.reviewLogHeads = const {},
    this.externalScoreHeads = const {},
  });

  Map<String, dynamic> toJson() => {
        'folders': folders.map((e) => e.toJson()).toList(),
        'quizzes': quizzes.map((e) => e.toJson()).toList(),
        'questions': questions.map((e) => e.toJson()).toList(),
        'srsKeys': srsKeys,
        'favoriteSyncIds': favoriteSyncIds,
        'tombstones': tombstones.map((e) => e.toJson()).toList(),
        'favoriteAddedAt': favoriteAddedAt,
        'reviewLogHeads': reviewLogHeads,
        'externalScoreHeads': externalScoreHeads,
      };

  factory SyncManifest.fromJson(Map<String, dynamic> json) => SyncManifest(
        folders: (json['folders'] as List)
            .map((e) => SyncEntry.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        quizzes: (json['quizzes'] as List)
            .map((e) => SyncEntry.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        questions: (json['questions'] as List)
            .map((e) => SyncEntry.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        srsKeys: (json['srsKeys'] as List).map((e) => e as String).toList(),
        favoriteSyncIds:
            (json['favoriteSyncIds'] as List).map((e) => e as String).toList(),
        tombstones: _tombstonesFromJson(json['tombstones']),
        favoriteAddedAt: _strMapFromJson(json['favoriteAddedAt']),
        reviewLogHeads: _headsFromJson(json['reviewLogHeads']),
        externalScoreHeads: _headsFromJson(json['externalScoreHeads']),
      );
}

class SyncPayload {
  final List<Map<String, dynamic>> folders;
  final List<Map<String, dynamic>> quizzes;
  final List<Map<String, dynamic>> questions;
  final List<Map<String, dynamic>> srsData;
  final List<String> favoriteSyncIds;
  final List<String> imageFilenames;
  /// Null from an older peer.
  final Map<String, dynamic>? streakData;
  /// Null from an older peer.
  final Map<String, dynamic>? statisticsData;
  /// [SettingsService.exportForSync] plus the streak toggle under `streak`.
  /// Null from an older peer.
  final Map<String, dynamic>? settingsData;

  /// Empty from an older peer.
  final List<SyncTombstone> tombstones;

  /// quizId -> addedAt ISO. Empty from an older peer.
  final Map<String, String> favoriteAddedAt;

  /// Entries the receiver lacks ([ReviewLogService.exportSince]). Empty from an
  /// older peer.
  final List<Map<String, dynamic>> reviewLogs;

  /// Lets the receiver answer with only what the sender lacks.
  final Map<String, int> reviewLogHeads;

  /// Scores the receiver lacks ([ExternalScoreService.exportSince]). Empty from
  /// an older peer.
  final List<Map<String, dynamic>> externalScores;

  final Map<String, int> externalScoreHeads;

  const SyncPayload({
    required this.folders,
    required this.quizzes,
    required this.questions,
    required this.srsData,
    required this.favoriteSyncIds,
    required this.imageFilenames,
    this.streakData,
    this.statisticsData,
    this.settingsData,
    this.tombstones = const [],
    this.favoriteAddedAt = const {},
    this.reviewLogs = const [],
    this.reviewLogHeads = const {},
    this.externalScores = const [],
    this.externalScoreHeads = const {},
  });

  Map<String, dynamic> toJson() => {
        'folders': folders,
        'quizzes': quizzes,
        'questions': questions,
        'srsData': srsData,
        'favoriteSyncIds': favoriteSyncIds,
        'imageFilenames': imageFilenames,
        if (streakData != null) 'streakData': streakData,
        if (statisticsData != null) 'statisticsData': statisticsData,
        if (settingsData != null) 'settingsData': settingsData,
        'tombstones': tombstones.map((e) => e.toJson()).toList(),
        'favoriteAddedAt': favoriteAddedAt,
        'reviewLogs': reviewLogs,
        'reviewLogHeads': reviewLogHeads,
        'externalScores': externalScores,
        'externalScoreHeads': externalScoreHeads,
      };

  factory SyncPayload.fromJson(Map<String, dynamic> json) => SyncPayload(
        folders: (json['folders'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
        quizzes: (json['quizzes'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
        questions: (json['questions'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
        srsData: (json['srsData'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
        favoriteSyncIds:
            (json['favoriteSyncIds'] as List).map((e) => e as String).toList(),
        imageFilenames:
            (json['imageFilenames'] as List).map((e) => e as String).toList(),
        streakData: json['streakData'] != null
            ? Map<String, dynamic>.from(json['streakData'] as Map)
            : null,
        statisticsData: json['statisticsData'] != null
            ? Map<String, dynamic>.from(json['statisticsData'] as Map)
            : null,
        settingsData: json['settingsData'] != null
            ? Map<String, dynamic>.from(json['settingsData'] as Map)
            : null,
        tombstones: _tombstonesFromJson(json['tombstones']),
        favoriteAddedAt: _strMapFromJson(json['favoriteAddedAt']),
        reviewLogs: (json['reviewLogs'] as List?)
                ?.map((e) => Map<String, dynamic>.from(e as Map))
                .toList() ??
            const [],
        reviewLogHeads: _headsFromJson(json['reviewLogHeads']),
        externalScores: (json['externalScores'] as List?)
                ?.map((e) => Map<String, dynamic>.from(e as Map))
                .toList() ??
            const [],
        externalScoreHeads: _headsFromJson(json['externalScoreHeads']),
      );
}

class SyncResult {
  final int foldersAdded;
  final int quizzesAdded;
  final int questionsAdded;
  final int foldersUpdated;
  final int quizzesUpdated;
  final int questionsUpdated;
  final int srsUpdated;
  final int favoritesAdded;
  final int foldersDeleted;
  final int quizzesDeleted;
  final int questionsDeleted;
  final int favoritesRemoved;
  final int imagesFailedCount;
  /// Set for the initiator of a hard sync. The deletions happened on the other
  /// device, so the UI leaves them out.
  final bool isHardSync;
  final bool statisticsUpdated;
  final bool settingsUpdated;

  const SyncResult({
    this.foldersAdded = 0,
    this.quizzesAdded = 0,
    this.questionsAdded = 0,
    this.foldersUpdated = 0,
    this.quizzesUpdated = 0,
    this.questionsUpdated = 0,
    this.srsUpdated = 0,
    this.favoritesAdded = 0,
    this.foldersDeleted = 0,
    this.quizzesDeleted = 0,
    this.questionsDeleted = 0,
    this.favoritesRemoved = 0,
    this.imagesFailedCount = 0,
    this.isHardSync = false,
    this.statisticsUpdated = false,
    this.settingsUpdated = false,
  });

  SyncResult copyWith({
    int? srsUpdated,
    bool? statisticsUpdated,
    bool? settingsUpdated,
    int? foldersDeleted,
    int? quizzesDeleted,
    int? questionsDeleted,
    int? favoritesRemoved,
  }) =>
      SyncResult(
        foldersAdded: foldersAdded,
        quizzesAdded: quizzesAdded,
        questionsAdded: questionsAdded,
        foldersUpdated: foldersUpdated,
        quizzesUpdated: quizzesUpdated,
        questionsUpdated: questionsUpdated,
        srsUpdated: srsUpdated ?? this.srsUpdated,
        favoritesAdded: favoritesAdded,
        foldersDeleted: foldersDeleted ?? this.foldersDeleted,
        quizzesDeleted: quizzesDeleted ?? this.quizzesDeleted,
        questionsDeleted: questionsDeleted ?? this.questionsDeleted,
        favoritesRemoved: favoritesRemoved ?? this.favoritesRemoved,
        imagesFailedCount: imagesFailedCount,
        isHardSync: isHardSync,
        statisticsUpdated: statisticsUpdated ?? this.statisticsUpdated,
        settingsUpdated: settingsUpdated ?? this.settingsUpdated,
      );

  SyncResult withImagesFailed(int count) => SyncResult(
    foldersAdded: foldersAdded,
    quizzesAdded: quizzesAdded,
    questionsAdded: questionsAdded,
    foldersUpdated: foldersUpdated,
    quizzesUpdated: quizzesUpdated,
    questionsUpdated: questionsUpdated,
    srsUpdated: srsUpdated,
    favoritesAdded: favoritesAdded,
    foldersDeleted: foldersDeleted,
    quizzesDeleted: quizzesDeleted,
    questionsDeleted: questionsDeleted,
    favoritesRemoved: favoritesRemoved,
    imagesFailedCount: count,
    isHardSync: isHardSync,
    statisticsUpdated: statisticsUpdated,
    settingsUpdated: settingsUpdated,
  );

  bool get isEmpty =>
      foldersAdded == 0 &&
      quizzesAdded == 0 &&
      questionsAdded == 0 &&
      foldersUpdated == 0 &&
      quizzesUpdated == 0 &&
      questionsUpdated == 0 &&
      srsUpdated == 0 &&
      favoritesAdded == 0 &&
      foldersDeleted == 0 &&
      quizzesDeleted == 0 &&
      questionsDeleted == 0 &&
      favoritesRemoved == 0 &&
      !settingsUpdated;
}
