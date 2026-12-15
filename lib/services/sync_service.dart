import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:leerlus/utils/image_storage.dart';
import 'package:leerlus/utils/media_paths.dart';
import 'package:leerlus/models/sync_models.dart';
import 'package:leerlus/models/user_question_data.dart';
import 'package:leerlus/services/external_score_service.dart';
import 'package:leerlus/services/favorites_service.dart';
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:leerlus/services/review_log_service.dart';
import 'package:leerlus/services/srs_service.dart';
import 'package:leerlus/services/statistics_service.dart';
import 'package:leerlus/services/streak_service.dart';
import 'package:leerlus/services/sync_discovery_service.dart';
import 'package:drift/drift.dart' show Value;

class SyncService {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();

  AppDatabase? _db;
  HttpServer? _server;
  int _httpPort = 0;
  bool _initialized = false;
  String _myDeviceName = '';

  Completer<bool>? _pendingAccept;
  SyncResult? _acceptorResult; // set by _handlePush, consumed by _handleSyncDone
  Timer? _acceptorFallbackTimer;
  // True from the moment a request is accepted (or we start initiating) until
  // the sync finishes / times out. Blocks a second concurrent sync that would
  // clobber _acceptorResult and the fallback timer.
  bool _syncInProgress = false;

  // The one host this device talks to during the current sync. Every data
  // route answers only that host (see [_sessionGuard]), so nobody else on the
  // network can push, pull or delete. Acceptor side: the device whose request
  // the user accepted. Initiator side: the peer we are syncing with.
  String? _sessionHost;
  // The requester of the request currently waiting for the user.
  String? _pendingHost;
  bool _pendingHardSync = false;
  // Whether the accepted request announced a hard sync. A push asking to
  // overwrite, or a hard delete, is refused without it.
  bool _acceptedHardSync = false;

  // Tracks peers we've already sent a reverse-advertisement to this session so
  // we don't spam the request on every peers-stream tick.
  final _advertisedPeers = <String>{};
  StreamSubscription<List<SyncPeer>>? _advertiseSub;

  final _incomingRequestController =
      StreamController<SyncRequest>.broadcast();
  final _syncProgressController = StreamController<SyncProgress>.broadcast();
  final _acceptorDoneController = StreamController<SyncResult>.broadcast();

  /// Emits when an incoming sync request arrives, so the user can accept it.
  Stream<SyncRequest> get incomingRequests => _incomingRequestController.stream;

  /// Emits progress steps during an active sync (initiator side).
  Stream<SyncProgress> get syncProgress => _syncProgressController.stream;

  /// Emits once when the initiator signals completion (acceptor side).
  Stream<SyncResult> get acceptorSyncComplete => _acceptorDoneController.stream;

  final SyncDiscoveryService discovery = SyncDiscoveryService();

  Future<void> init(AppDatabase db) async {
    if (_initialized) return;
    _db = db;
    await _startServer();
    _initialized = true;
  }

  /// Stop the HTTP server and reset so [init] can be called again next time
  /// the sync screen is opened.
  Future<void> shutdown() async {
    await _advertiseSub?.cancel();
    _advertiseSub = null;
    _advertisedPeers.clear();
    await discovery.stop();
    await _server?.close(force: true);
    _server = null;
    _httpPort = 0;
    _initialized = false;
    _myDeviceName = '';
    _pendingAccept?.complete(false);
    _pendingAccept = null;
    _acceptorFallbackTimer?.cancel();
    _acceptorFallbackTimer = null;
    _acceptorResult = null;
    _syncInProgress = false;
    _endSession();
  }

  void _endSession() {
    _sessionHost = null;
    _pendingHost = null;
    _pendingHardSync = false;
    _acceptedHardSync = false;
  }

  Future<void> _startServer() async {
    final router = Router();
    router.get('/ping', _handlePing);
    router.post('/sync/request', _handleSyncRequest);
    router.get('/sync/manifest', _handleManifest);
    router.post('/sync/push', _handlePush);
    router.post('/sync/pull', _handlePull);
    router.get('/sync/image', _handleImage);
    router.post('/sync/hard-delete', _handleHardDelete);
    router.post('/sync/done', _handleSyncDone);
    router.post('/sync/advertise', _handleAdvertise);

    final handler =
        const Pipeline().addMiddleware(_sessionGuard).addHandler(router.call);
    _server = await shelf_io.serve(handler, InternetAddress.anyIPv4, 0);
    _httpPort = _server!.port;
  }

  int get httpPort => _httpPort;

  Future<void> startDiscovery(String deviceName) async {
    _myDeviceName = deviceName;
    _advertisedPeers.clear();
    await discovery.start(deviceName: deviceName, httpPort: _httpPort);
    // When we discover a new peer via UDP, immediately send them an HTTP
    // advertisement so they can register us — this fixes one-way UDP scenarios
    // (e.g. Windows Firewall blocks inbound UDP from Android).
    _advertiseSub = discovery.peersStream.listen(_onPeersForAdvertise);
  }

  void _onPeersForAdvertise(List<SyncPeer> peers) {
    for (final peer in peers) {
      if (_advertisedPeers.contains(peer.host)) continue;
      _advertisedPeers.add(peer.host);
      _sendReverseAdvertise(peer);
    }
  }

  void _sendReverseAdvertise(SyncPeer peer) {
    final base = 'http://${peer.host}:${peer.port}';
    http
        .post(
          Uri.parse('$base/sync/advertise'),
          headers: {'content-type': 'application/json'},
          body: jsonEncode({'deviceName': _deviceName, 'httpPort': _httpPort}),
        )
        .timeout(const Duration(seconds: 5))
        .ignore(); // best-effort; failure is silent
  }

  Future<void> stopDiscovery() async {
    await _advertiseSub?.cancel();
    _advertiseSub = null;
    _advertisedPeers.clear();
    await discovery.stop();
  }

  // ── Server handlers ──────────────────────────────────────────

  /// Routes any device may call: discovery and asking for a sync.
  static const _openRoutes = {'ping', 'sync/request', 'sync/advertise'};

  static String? _remoteIp(Request req) =>
      (req.context['shelf.io.connection_info'] as HttpConnectionInfo?)
          ?.remoteAddress
          .address;

  /// Answers every data route with 403 unless it comes from [_sessionHost].
  /// While acting as acceptor it also holds the fallback timer off for as
  /// long as a request runs (a push that downloads many images can take
  /// longer than the timeout) and re-arms it afterwards.
  Handler _sessionGuard(Handler inner) => (Request req) async {
        if (_openRoutes.contains(req.url.path)) return inner(req);
        final ip = _remoteIp(req);
        if (ip == null || _sessionHost == null || ip != _sessionHost) {
          return Response.forbidden(
              jsonEncode({'ok': false, 'error': 'No accepted sync session'}),
              headers: {'content-type': 'application/json'});
        }
        final acceptor = _acceptorFallbackTimer != null;
        if (acceptor) _acceptorFallbackTimer!.cancel();
        final response = await inner(req);
        if (acceptor && _sessionHost != null && req.url.path != 'sync/done') {
          _scheduleAcceptorFallback();
        }
        return response;
      };

  Response _handlePing(Request req) => Response.ok(
        jsonEncode({'deviceName': _deviceName, 'version': '1'}),
        headers: {'content-type': 'application/json'},
      );

  Future<Response> _handleSyncRequest(Request req) async {
    final body = Map<String, dynamic>.from(
        jsonDecode(await req.readAsString()) as Map);
    final requesterName = body['deviceName'] as String? ?? 'Unknown Device';

    // Register the requester as a discovered peer so the acceptor can initiate
    // sync back even when UDP discovery is blocked (e.g. Windows Firewall).
    final requesterHttpPort = body['httpPort'] as int?;
    final requesterIp = _remoteIp(req);
    final hardSync = body['hardSync'] == true;
    if (requesterIp != null && requesterHttpPort != null) {
      discovery.registerPeer(SyncPeer(
        deviceName: requesterName,
        host: requesterIp,
        port: requesterHttpPort,
      ));
    }

    if (_pendingAccept != null || _syncInProgress) {
      return Response(503,
          body: jsonEncode({'accepted': false, 'reason': 'busy'}),
          headers: {'content-type': 'application/json'});
    }

    _pendingAccept = Completer<bool>();
    _pendingHost = requesterIp;
    _pendingHardSync = hardSync;
    _incomingRequestController
        .add(SyncRequest(deviceName: requesterName, hardSync: hardSync));

    final accepted = await _pendingAccept!.future
        .timeout(const Duration(seconds: 60), onTimeout: () => false);
    _pendingAccept = null;

    return Response.ok(
      jsonEncode({'accepted': accepted}),
      headers: {'content-type': 'application/json'},
    );
  }

  /// Called by the UI to accept or reject an incoming sync request.
  void respondToRequest(bool accepted) {
    if (accepted && _pendingHost != null) {
      _syncInProgress = true;
      _sessionHost = _pendingHost;
      _acceptedHardSync = _pendingHardSync;
      // Arm a watchdog so the acceptor UI never hangs if the initiator aborts
      // before pushing. The first push/hard-delete re-arms it to 30s; the
      // longer initial window covers the initiator's manifest fetch + payload
      // build. Arming here (even if the accept-completer already timed out)
      // also rescues the case where the user taps Accept after the 60s window.
      _scheduleAcceptorFallback(const Duration(seconds: 90));
    }
    _pendingAccept?.complete(accepted);
  }

  Future<Response> _handleManifest(Request req) async {
    final manifest = await _buildManifest();
    return Response.ok(
      jsonEncode(manifest.toJson()),
      headers: {'content-type': 'application/json'},
    );
  }

  // Limit applies to JSON metadata only — images are fetched separately via
  // /sync/image and are not subject to this cap.
  static const _maxPayloadBytes = 500 * 1024 * 1024; // 500 MB

  Future<String?> _readBodyWithLimit(Request req, [int maxBytes = _maxPayloadBytes]) async {
    final lengthHeader = req.headers['content-length'];
    if (lengthHeader != null) {
      final declared = int.tryParse(lengthHeader);
      if (declared != null && declared > maxBytes) return null;
    }
    final chunks = <int>[];
    await for (final chunk in req.read()) {
      chunks.addAll(chunk);
      if (chunks.length > maxBytes) return null;
    }
    return utf8.decode(chunks);
  }

  Future<Response> _handlePush(Request req) async {
    try {
      final bodyStr = await _readBodyWithLimit(req);
      if (bodyStr == null) {
        return Response(413,
            body: jsonEncode({'ok': false, 'error': 'Payload too large'}),
            headers: {'content-type': 'application/json'});
      }
      final data = Map<String, dynamic>.from(jsonDecode(bodyStr) as Map);
      final senderPort = data['senderPort'] as int?;
      // Hard sync: the initiator forces its state onto us, so overwrite our
      // streak / statistics / SRS instead of merging.
      final hardSync = data['hardSync'] as bool? ?? false;
      if (hardSync && !_acceptedHardSync) return _hardSyncNotAnnounced();
      final senderIp = _remoteIp(req);

      final payload = SyncPayload.fromJson(data);

      // Fetch images from sender before importing
      int imagesFailed = 0;
      if (senderIp != null && senderPort != null) {
        final senderBase = 'http://$senderIp:$senderPort';
        for (final imgName in payload.imageFilenames) {
          if (!await _fetchImage(senderBase, imgName)) imagesFailed++;
        }
      }

      // Folders whose incoming deletion we cancelled because we hold newer child
      // content. Reported back so the (deleting) initiator can pull them and
      // re-parent the content it is about to fetch instead of orphaning it.
      final revivedFolders = <String>[];
      _acceptorResult = (await _importPayload(payload,
              overwriteState: hardSync, revivedFoldersOut: revivedFolders))
          .withImagesFailed(imagesFailed);
      _scheduleAcceptorFallback();
      await _db!.rescueOrphans();
      await QuestionService().refresh();
      // Return our (post-merge) non-content state so the initiator can merge it
      // back in normal mode. Ignored by the initiator during a hard sync.
      return Response.ok(
        jsonEncode({
          'ok': true,
          'streakData': _buildStreakData(),
          'statisticsData': StatisticsService().exportForSync(),
          'settingsData': _buildSettingsData(),
          'srsData': _buildSrsData(),
          // Only what the initiator lacks; what it sent is merged already.
          'reviewLogs': ReviewLogService().exportSince(payload.reviewLogHeads),
          'externalScores': ExternalScoreService()
              .exportSince(payload.externalScoreHeads),
          'revivedFolderIds': revivedFolders,
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'ok': false, 'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  Future<Response> _handlePull(Request req) async {
    try {
      final bodyStr = await _readBodyWithLimit(req);
      if (bodyStr == null) {
        return Response(413,
            body: jsonEncode({'error': 'Payload too large'}),
            headers: {'content-type': 'application/json'});
      }
      final data = Map<String, dynamic>.from(jsonDecode(bodyStr) as Map);
      final folderIds =
          (data['folderIds'] as List).map((e) => e as String).toList();
      final quizIds =
          (data['quizIds'] as List).map((e) => e as String).toList();
      final questionIds =
          (data['questionIds'] as List).map((e) => e as String).toList();

      final payload = await _buildPayload(
        folderIds: folderIds,
        quizIds: quizIds,
        questionIds: questionIds,
      );
      return Response.ok(
        jsonEncode(payload.toJson()),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  Future<Response> _handleImage(Request req) async {
    final name = req.url.queryParameters['name'];
    if (name == null || name.isEmpty) return Response.badRequest();
    // Sanitize: only allow basenames, no path traversal
    final safeName = p.basename(name);
    if (safeName.isEmpty || safeName.contains('..')) return Response.badRequest();

    final file = File(p.join(contentDir.path, safeName));
    if (!await file.exists()) return Response.notFound('Image not found');
    final bytes = await file.readAsBytes();

    final ext = p.extension(safeName).toLowerCase();
    final contentType = switch (ext) {
      '.jpg' || '.jpeg' => 'image/jpeg',
      '.png' => 'image/png',
      '.webp' => 'image/webp',
      '.gif' => 'image/gif',
      '.bmp' => 'image/bmp',
      // Attachments are not only images any more. The receiver writes bytes
      // straight to disk either way, so this is about being honest on the
      // wire rather than something the transfer depends on.
      '.mp3' => 'audio/mpeg',
      '.m4a' || '.aac' => 'audio/mp4',
      '.wav' => 'audio/wav',
      '.ogg' || '.oga' => 'audio/ogg',
      '.opus' => 'audio/opus',
      '.flac' => 'audio/flac',
      '.mp4' || '.m4v' => 'video/mp4',
      '.mov' => 'video/quicktime',
      '.webm' => 'video/webm',
      '.mkv' => 'video/x-matroska',
      _ => 'application/octet-stream',
    };
    return Response.ok(bytes, headers: {'content-type': contentType});
  }

  Response _hardSyncNotAnnounced() => Response.forbidden(
      jsonEncode({'ok': false, 'error': 'Hard sync was not accepted'}),
      headers: {'content-type': 'application/json'});

  Future<Response> _handleHardDelete(Request req) async {
    if (!_acceptedHardSync) return _hardSyncNotAnnounced();
    try {
      final bodyStr = await _readBodyWithLimit(req);
      if (bodyStr == null) {
        return Response(413,
            body: jsonEncode({'ok': false, 'error': 'Payload too large'}),
            headers: {'content-type': 'application/json'});
      }
      final data = Map<String, dynamic>.from(jsonDecode(bodyStr) as Map);
      final folderIds =
          (data['folderIds'] as List).map((e) => e as String).toList();
      final quizIds =
          (data['quizIds'] as List).map((e) => e as String).toList();
      final questionIds =
          (data['questionIds'] as List).map((e) => e as String).toList();

      int qsDel = 0, qzDel = 0, fDel = 0;
      final deletedQuestionIds = <String>[];

      // All DB deletions in a single transaction so a crash mid-way doesn't
      // leave the database in a partially-deleted state.
      await _db!.transaction(() async {
        // 1. Questions first — avoids re-deletion by deleteQuiz's orphan cleanup
        for (final id in questionIds) {
          if (await _db!.getQuestionById(id) != null) {
            await _db!.deleteQuestion(id);
            deletedQuestionIds.add(id);
            qsDel++;
          }
        }
        // 2. Quizzes — questions already gone, orphan-cleanup is a no-op
        for (final id in quizIds) {
          if (await _db!.getQuizById(id) != null) {
            await _db!.deleteQuiz(id);
            qzDel++;
          }
        }
        // 3. Folder rows only — quiz contents already handled above
        for (final id in folderIds) {
          await _db!.deleteFolderRow(id);
          fDel++;
        }
      });

      // SRS cleanup is Hive — runs outside the Drift transaction
      for (final id in deletedQuestionIds) {
        await SrsService().deleteUserData(id);
      }

      await QuestionService().refresh();

      // Merge delete counts into the push result so the acceptor's done-screen
      // reflects both what was added and what was removed.
      _acceptorResult = SyncResult(
        foldersAdded:       _acceptorResult?.foldersAdded       ?? 0,
        quizzesAdded:       _acceptorResult?.quizzesAdded       ?? 0,
        questionsAdded:     _acceptorResult?.questionsAdded     ?? 0,
        srsUpdated:         _acceptorResult?.srsUpdated         ?? 0,
        favoritesAdded:     _acceptorResult?.favoritesAdded     ?? 0,
        imagesFailedCount:  _acceptorResult?.imagesFailedCount  ?? 0,
        statisticsUpdated:  _acceptorResult?.statisticsUpdated  ?? false,
        settingsUpdated:    _acceptorResult?.settingsUpdated    ?? false,
        foldersDeleted:    fDel,
        quizzesDeleted:    qzDel,
        questionsDeleted:  qsDel,
      );
      _scheduleAcceptorFallback();

      return Response.ok(
        jsonEncode({
          'ok': true,
          'foldersDeleted':   fDel,
          'quizzesDeleted':   qzDel,
          'questionsDeleted': qsDel,
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'ok': false, 'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  Future<Response> _handleAdvertise(Request req) async {
    try {
      final body = Map<String, dynamic>.from(
          jsonDecode(await req.readAsString()) as Map);
      final deviceName = body['deviceName'] as String? ?? 'Unknown Device';
      final httpPort = body['httpPort'] as int?;
      final ip = _remoteIp(req);
      if (ip != null && httpPort != null) {
        discovery.registerPeer(SyncPeer(
          deviceName: deviceName,
          host: ip,
          port: httpPort,
        ));
      }
      return Response.ok(
        jsonEncode({'ok': true}),
        headers: {'content-type': 'application/json'},
      );
    } catch (_) {
      return Response.ok(
        jsonEncode({'ok': false}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  Future<Response> _handleSyncDone(Request req) async {
    _acceptorFallbackTimer?.cancel();
    _acceptorFallbackTimer = null;
    _syncInProgress = false;
    _endSession();
    final result = _acceptorResult ?? const SyncResult();
    _acceptorResult = null;
    if (!_acceptorDoneController.isClosed) {
      _acceptorDoneController.add(result);
    }
    return Response.ok(
      jsonEncode({'ok': true}),
      headers: {'content-type': 'application/json'},
    );
  }

  // Starts (or restarts) a fallback timer so the acceptor UI is never left
  // waiting if the initiator's /sync/done signal fails to arrive.
  void _scheduleAcceptorFallback(
      [Duration timeout = const Duration(seconds: 30)]) {
    _acceptorFallbackTimer?.cancel();
    _acceptorFallbackTimer = Timer(timeout, () {
      final result = _acceptorResult ?? const SyncResult();
      _acceptorResult = null;
      _acceptorFallbackTimer = null;
      _syncInProgress = false;
      _endSession();
      if (!_acceptorDoneController.isClosed) {
        _acceptorDoneController.add(result);
      }
    });
  }

  // ── Initiator: full bidirectional sync ───────────────────────

  Future<SyncResult> syncWith(SyncPeer peer, {bool hardSync = false}) async {
    // Hold the lock for the whole initiator run so an inbound request can't
    // start a second concurrent sync against us mid-flight.
    _syncInProgress = true;
    // The acceptor fetches images from us during the push; only it may.
    _sessionHost = peer.host;
    try {
      return await _syncWithImpl(peer, hardSync: hardSync);
    } finally {
      _syncInProgress = false;
      _endSession();
    }
  }

  Future<SyncResult> _syncWithImpl(SyncPeer peer, {bool hardSync = false}) async {
    final base = 'http://${peer.host}:${peer.port}';

    _progress(SyncStage.connecting, deviceName: peer.deviceName);
    final reqResp = await http
        .post(
          Uri.parse('$base/sync/request'),
          headers: {'content-type': 'application/json'},
          // Announced up front so the other device can warn before accepting.
          body: jsonEncode({
            'deviceName': _deviceName,
            'httpPort': _httpPort,
            'hardSync': hardSync,
          }),
        )
        .timeout(const Duration(seconds: 65));

    final reqData =
        Map<String, dynamic>.from(jsonDecode(reqResp.body) as Map);
    if (reqData['accepted'] != true) {
      throw SyncException(reqData['reason'] == 'busy'
          ? SyncFailure.busy
          : SyncFailure.rejected);
    }

    _progress(SyncStage.readingInventory);
    final manifestResp = await http
        .get(Uri.parse('$base/sync/manifest'))
        .timeout(const Duration(seconds: 30));
    if (manifestResp.statusCode != 200) {
      throw SyncException(SyncFailure.readInventory,
          statusCode: manifestResp.statusCode);
    }
    final remoteManifest = SyncManifest.fromJson(
        Map<String, dynamic>.from(jsonDecode(manifestResp.body) as Map));

    // Normal sync: apply the remote's deletions to our side first so a deleted
    // item isn't seen as "remote-only" and re-pushed, then build our manifest
    // from the post-deletion state. Hard sync keeps our own state untouched.
    final tombDel = !hardSync
        ? await _applyIncomingTombstones(remoteManifest.tombstones)
        : (
            folders: 0,
            quizzes: 0,
            questions: 0,
            favorites: 0,
            revivedFolders: const <String>[],
          );

    final localManifest = await _buildManifest();

    // Delta for content
    final localFolderIds =
        localManifest.folders.map((e) => e.id).toSet();
    final localQuizIds =
        localManifest.quizzes.map((e) => e.id).toSet();
    final localQuestionIds =
        localManifest.questions.map((e) => e.id).toSet();
    final remoteFolderIds =
        remoteManifest.folders.map((e) => e.id).toSet();
    final remoteQuizIds =
        remoteManifest.quizzes.map((e) => e.id).toSet();
    final remoteQuestionIds =
        remoteManifest.questions.map((e) => e.id).toSet();

    // Items present on both sides but with different content hashes need
    // reconciling. We resolve the direction by last-write-wins: the side whose
    // copy was modified most recently wins.
    final remoteHashById = {
      for (final e in remoteManifest.folders) e.id: e.contentHash,
      for (final e in remoteManifest.quizzes) e.id: e.contentHash,
      for (final e in remoteManifest.questions) e.id: e.contentHash,
    };
    final localHashById = {
      for (final e in localManifest.folders) e.id: e.contentHash,
      for (final e in localManifest.quizzes) e.id: e.contentHash,
      for (final e in localManifest.questions) e.id: e.contentHash,
    };
    final remoteUpdatedById = {
      for (final e in remoteManifest.folders) e.id: e.updatedAt,
      for (final e in remoteManifest.quizzes) e.id: e.updatedAt,
      for (final e in remoteManifest.questions) e.id: e.updatedAt,
    };
    final localUpdatedById = {
      for (final e in localManifest.folders) e.id: e.updatedAt,
      for (final e in localManifest.quizzes) e.id: e.updatedAt,
      for (final e in localManifest.questions) e.id: e.updatedAt,
    };

    // For shared-but-differing items: remote strictly newer → pull; otherwise
    // (local newer, tie, or either timestamp missing) → push. The fallback
    // preserves the legacy "initiator wins" behavior for ambiguous cases and
    // for peers running an older client that omits updatedAt.
    ({List<String> push, List<String> pull}) classifyChanged(
        Set<String> both) {
      final push = <String>[];
      final pull = <String>[];
      for (final id in both) {
        final localHash = localHashById[id];
        final remoteHash = remoteHashById[id];
        if (localHash == null || remoteHash == null || localHash == remoteHash) {
          continue;
        }
        final localTs = localUpdatedById[id];
        final remoteTs = remoteUpdatedById[id];
        if (localTs != null && remoteTs != null && remoteTs.isAfter(localTs)) {
          pull.add(id);
        } else {
          push.add(id);
        }
      }
      return (push: push, pull: pull);
    }

    final folderChanged =
        classifyChanged(localFolderIds.intersection(remoteFolderIds));
    final quizChanged =
        classifyChanged(localQuizIds.intersection(remoteQuizIds));
    final questionChanged =
        classifyChanged(localQuestionIds.intersection(remoteQuestionIds));

    final toSendFolderIds = [
      ...localFolderIds.difference(remoteFolderIds),
      ...folderChanged.push,
    ];
    final toSendQuizIds = [
      ...localQuizIds.difference(remoteQuizIds),
      ...quizChanged.push,
    ];
    final toSendQuestionIds = [
      ...localQuestionIds.difference(remoteQuestionIds),
      ...questionChanged.push,
    ];

    // Items the initiator lacks entirely. Used verbatim by the hard-delete
    // path, which must only remove remote-only content — never shared items
    // that merely happen to be newer on the remote.
    final remoteOnlyFolderIds =
        remoteFolderIds.difference(localFolderIds).toList();
    final remoteOnlyQuizIds = remoteQuizIds.difference(localQuizIds).toList();
    final remoteOnlyQuestionIds =
        remoteQuestionIds.difference(localQuestionIds).toList();

    // A remote-only item we tombstoned more recently than the remote's copy
    // must NOT be pulled — the remote will delete it via the tombstones we
    // push. We only pull (resurrect) when the remote edited it after our
    // deletion. Items with no local tombstone pull normally.
    final localTombByKey = <String, DateTime>{
      for (final t in await _db!.getAllTombstones())
        '${t.entityType}|${t.entityId}': t.deletedAt,
    };
    bool shouldPull(String type, String id) {
      final lt = localTombByKey['$type|$id'];
      if (lt == null) return true;
      final ru = remoteUpdatedById[id];
      return ru != null && ru.isAfter(lt);
    }

    // Normal-mode pull set: remote-only items (minus those we deleted more
    // recently) plus shared items the remote changed more recently.
    final toFetchFolderIds = [
      ...remoteOnlyFolderIds.where((id) => shouldPull('folder', id)),
      ...folderChanged.pull,
    ];
    final toFetchQuizIds = [
      ...remoteOnlyQuizIds.where((id) => shouldPull('quiz', id)),
      ...quizChanged.pull,
    ];
    final toFetchQuestionIds = [
      ...remoteOnlyQuestionIds.where((id) => shouldPull('question', id)),
      ...questionChanged.pull,
    ];

    // Push to remote — always, even with no content delta, so streak /
    // statistics / SRS round-trip in every mode. The response carries the
    // acceptor's (post-merge) state for us to merge back in normal mode.
    final hasContentToSend = toSendFolderIds.isNotEmpty ||
        toSendQuizIds.isNotEmpty ||
        toSendQuestionIds.isNotEmpty;
    _progress(hasContentToSend ? SyncStage.sending : SyncStage.syncing);
    final pushPayload = await _buildPayload(
      folderIds: toSendFolderIds,
      quizIds: toSendQuizIds,
      questionIds: toSendQuestionIds,
      includeSrs: true,
      includeFavorites: true,
      reviewLogsFor: remoteManifest.reviewLogHeads,
      externalScoresFor: remoteManifest.externalScoreHeads,
    );
    final pushBody = pushPayload.toJson();
    pushBody['senderPort'] = _httpPort; // Tell remote where to fetch images
    pushBody['hardSync'] = hardSync; // Acceptor overwrites instead of merging
    final pushResp = await http.post(
      Uri.parse('$base/sync/push'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode(pushBody),
    ).timeout(const Duration(seconds: 120));
    if (pushResp.statusCode != 200) {
      throw SyncException(SyncFailure.remoteImport,
          statusCode: pushResp.statusCode);
    }

    // Merge the acceptor's non-content state back into us (normal mode only).
    // Hard sync is one-directional: we keep our own state.
    int srsMergedBack = 0;
    bool statsMergedBack = false;
    bool settingsMergedBack = false;
    // The acceptor's SRS state, parsed here but APPLIED AFTER the content pull
    // below. Applying it now would silently drop entries for questions we are
    // about to pull: _applySrs skips any entry whose question isn't in the DB
    // yet, and the pull's _importPayload runs with applyNonContentState:false,
    // so those questions would end up with content but no SRS entry — later
    // back-filled by getUserData as a disabled placeholder that then wins the
    // next sync's last-write-wins merge and disables them on both devices.
    List<Map<String, dynamic>> srsBack = const <Map<String, dynamic>>[];
    if (!hardSync) {
      try {
        final respData =
            Map<String, dynamic>.from(jsonDecode(pushResp.body) as Map);
        final streakBack = respData['streakData'] != null
            ? Map<String, dynamic>.from(respData['streakData'] as Map)
            : null;
        final statsBack = respData['statisticsData'] != null
            ? Map<String, dynamic>.from(respData['statisticsData'] as Map)
            : null;
        final settingsBack = respData['settingsData'] != null
            ? Map<String, dynamic>.from(respData['settingsData'] as Map)
            : null;
        srsBack = (respData['srsData'] as List?)
                ?.map((e) => Map<String, dynamic>.from(e as Map))
                .toList() ??
            const <Map<String, dynamic>>[];
        // Folders the acceptor resurrected because it holds newer content inside
        // a folder we deleted. Pull them too so the content we're about to fetch
        // (e.g. a quiz the peer added inside the folder) re-parents correctly
        // instead of being orphaned to the root.
        final revivedRemoteFolders = (respData['revivedFolderIds'] as List?)
                ?.map((e) => e as String)
                .toList() ??
            const <String>[];
        for (final id in revivedRemoteFolders) {
          if (!localFolderIds.contains(id) && !toFetchFolderIds.contains(id)) {
            toFetchFolderIds.add(id);
          }
        }
        // Merge stats first (practice-day history), then carry the peer's
        // highest streak and recompute our streak from the combined history.
        statsMergedBack = await _applyStatistics(statsBack, overwrite: false);
        await _applyStreak(streakBack, overwrite: false);
        await StreakService()
            .recomputeFromHistory(StatisticsService().getActiveDays());
        settingsMergedBack =
            await _applySettings(settingsBack, overwrite: false);
        await ReviewLogService().merge(
            (respData['reviewLogs'] as List?)?.cast<Map>() ?? const []);
        await ExternalScoreService().merge(
            (respData['externalScores'] as List?)?.cast<Map>() ?? const []);
      } catch (_) {} // Non-fatal — content sync already succeeded.
    }

    // Pull remote content (or hard-delete it in override mode)
    SyncResult result = hardSync ? const SyncResult(isHardSync: true) : const SyncResult();
    if (hardSync) {
      if (remoteOnlyFolderIds.isNotEmpty ||
          remoteOnlyQuizIds.isNotEmpty ||
          remoteOnlyQuestionIds.isNotEmpty) {
        _progress(SyncStage.removing, deviceName: peer.deviceName);
        final hdResp = await http.post(
          Uri.parse('$base/sync/hard-delete'),
          headers: {'content-type': 'application/json'},
          body: jsonEncode({
            'folderIds': remoteOnlyFolderIds,
            'quizIds': remoteOnlyQuizIds,
            'questionIds': remoteOnlyQuestionIds,
          }),
        ).timeout(const Duration(seconds: 120));
        if (hdResp.statusCode != 200) {
          throw SyncException(SyncFailure.hardDelete,
              statusCode: hdResp.statusCode);
        }
        final hdData =
            Map<String, dynamic>.from(jsonDecode(hdResp.body) as Map);
        result = SyncResult(
          isHardSync: true,
          foldersDeleted:
              (hdData['foldersDeleted'] as num?)?.toInt() ?? 0,
          quizzesDeleted:
              (hdData['quizzesDeleted'] as num?)?.toInt() ?? 0,
          questionsDeleted:
              (hdData['questionsDeleted'] as num?)?.toInt() ?? 0,
        );
      }
      // Favorites: skip pull in hard-sync mode (our favorites were already pushed)
    } else {
      if (toFetchFolderIds.isNotEmpty ||
          toFetchQuizIds.isNotEmpty ||
          toFetchQuestionIds.isNotEmpty) {
        _progress(SyncStage.fetching);
        final pullResp = await http.post(
          Uri.parse('$base/sync/pull'),
          headers: {'content-type': 'application/json'},
          body: jsonEncode({
            'folderIds': toFetchFolderIds,
            'quizIds': toFetchQuizIds,
            'questionIds': toFetchQuestionIds,
          }),
        ).timeout(const Duration(seconds: 120));
        if (pullResp.statusCode != 200) {
          throw SyncException(SyncFailure.fetch,
              statusCode: pullResp.statusCode);
        }
        final fetchedPayload = SyncPayload.fromJson(
            Map<String, dynamic>.from(jsonDecode(pullResp.body) as Map));

        _progress(SyncStage.downloadingImages);
        int imagesFailed = 0;
        for (final imgName in fetchedPayload.imageFilenames) {
          if (!await _fetchImage(base, imgName)) imagesFailed++;
        }

        _progress(SyncStage.importing);
        // Non-content state already round-tripped via the push response above.
        // Tombstones from the acceptor were already applied from its manifest.
        result = (await _importPayload(fetchedPayload,
                applyNonContentState: false, applyTombstones: false))
            .withImagesFailed(imagesFailed);
      }

      // Favorites (normal mode): the acceptor's unfavorites were applied from
      // its manifest tombstones above; now add the favorites it has that we
      // lack, respecting any newer local unfavorite via applyFavoriteAdd.
      for (final id in remoteManifest.favoriteSyncIds) {
        if (FavoritesService().isFavorite(id)) continue;
        if (await _db!.getQuizById(id) == null) continue; // quiz must exist
        final addedAt =
            tryDecodeSyncTime(remoteManifest.favoriteAddedAt[id]) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        await FavoritesService().applyFavoriteAdd(id, addedAt);
      }

      // Reflect the deletions we applied from the remote's tombstones in the
      // result shown to the user.
      result = result.copyWith(
        foldersDeleted: result.foldersDeleted + tombDel.folders,
        quizzesDeleted: result.quizzesDeleted + tombDel.quizzes,
        questionsDeleted: result.questionsDeleted + tombDel.questions,
        favoritesRemoved: result.favoritesRemoved + tombDel.favorites,
      );
    }

    // Apply the acceptor's SRS state now that any pulled questions exist
    // locally (deferred from the push-response handling above).
    if (!hardSync) {
      srsMergedBack = await _applySrs(srsBack, overwrite: false);
    }

    // Reflect the non-content state merged back from the acceptor (normal mode).
    if (srsMergedBack > 0 || statsMergedBack || settingsMergedBack) {
      result = result.copyWith(
        srsUpdated: result.srsUpdated + srsMergedBack,
        statisticsUpdated: result.statisticsUpdated || statsMergedBack,
        settingsUpdated: result.settingsUpdated || settingsMergedBack,
      );
    }

    await _db!.rescueOrphans();
    await QuestionService().refresh();
    _progress(SyncStage.complete);

    // Signal to the acceptor that the initiator is done so it can show its result.
    try {
      await http
          .post(Uri.parse('$base/sync/done'),
              headers: {'content-type': 'application/json'},
              body: jsonEncode({}))
          .timeout(const Duration(seconds: 5));
    } catch (_) {} // Non-fatal — acceptor will time out gracefully if this fails.

    return result;
  }

  // ── Manifest ─────────────────────────────────────────────────

  Future<SyncManifest> _buildManifest() async {
    final foldersRows = await _db!.getAllFolders();
    final quizzesRows = await _db!.getAllQuizzes();
    final questionsRows = await _db!.getAllQuestions();

    // SRS keys are UUID question IDs directly — no bridge conversion needed
    final srsKeys = SrsService().getAllUserData().map((d) => d.questionId).toList();

    final favIds = FavoritesService().getAllFavoriteIds();

    // Quiz hashes include their ordered question membership so that adding,
    // removing, or reordering questions in a shared quiz is detected as a
    // change (the quiz's own columns are otherwise untouched by those edits).
    final quizEntries = <SyncEntry>[];
    for (final q in quizzesRows) {
      final memberIds =
          (await _db!.getQuestionsForQuiz(q.id)).map((e) => e.id).join(',');
      quizEntries.add(SyncEntry(
        id: q.id,
        createdAt: q.createdAt,
        updatedAt: q.updatedAt,
        contentHash:
            '${q.title}|${q.folderId ?? ''}|${_basenameOrEmpty(q.imagePath)}|${q.languageCode ?? ''}|${q.typoTolerance ? '' : 'exact'}|$memberIds',
      ));
    }

    return SyncManifest(
      folders: foldersRows
          .map((f) => SyncEntry(
                id: f.id,
                createdAt: f.createdAt,
                updatedAt: f.updatedAt,
                contentHash:
                    '${f.title}|${f.parentFolderId ?? ''}|${_basenameOrEmpty(f.imagePath)}',
              ))
          .toList(),
      quizzes: quizEntries,
      questions: questionsRows
          .map((q) => SyncEntry(
                id: q.id,
                createdAt: DateTime.fromMillisecondsSinceEpoch(0),
                updatedAt: q.updatedAt,
                contentHash: _questionContentHash(q),
              ))
          .toList(),
      srsKeys: srsKeys,
      favoriteSyncIds: favIds,
      tombstones: await _collectLocalTombstones(),
      favoriteAddedAt: _localFavoriteAddedAt(),
      reviewLogHeads: ReviewLogService().heads,
      externalScoreHeads: ExternalScoreService().heads,
    );
  }

  /// Basename of an image path, or '' when null. Used for content hashing so the
  /// hash is independent of the device-specific (or .lus-pack-specific) absolute
  /// path — otherwise already-synced images would forever appear "changed".
  String _basenameOrEmpty(String? path) => path == null ? '' : p.basename(path);

  /// Builds a platform-independent content hash for a question by normalizing
  /// every embedded image reference to its basename. Mirrors the normalization
  /// done by [_buildPayload] so the hash matches across devices once synced.
  String _questionContentHash(dynamic q) {
    final throwaway = <String>{};
    final config = Map<String, dynamic>.from(jsonDecode(q.answerConfig) as Map);
    final normalizedConfig =
        _normalizeConfigImagePaths(config, q.answerType, throwaway);
    final normalizedOcclusion =
        _normalizeOcclusionConfig(q.occlusionConfig, q.answerType, throwaway);

    String variantBasenames = '';
    if (q.imagePathVariants != null) {
      final paths =
          List<String>.from(jsonDecode(q.imagePathVariants as String) as List);
      variantBasenames = paths.map(p.basename).join(',');
    }

    return [
      q.questionText,
      q.questionVariants ?? '',
      q.answerType,
      jsonEncode(normalizedConfig),
      q.explanation ?? '',
      _basenameOrEmpty(q.imagePath),
      variantBasenames,
      normalizedOcclusion != null ? jsonEncode(normalizedOcclusion) : '',
    ].join('|');
  }

  // ── Tombstones (deletion propagation) ────────────────────────

  /// Gathers content tombstones (Drift) and favorite tombstones (Hive) into a
  /// single list for the manifest / payload.
  Future<List<SyncTombstone>> _collectLocalTombstones() async {
    final out = <SyncTombstone>[];
    for (final t in await _db!.getAllTombstones()) {
      out.add(SyncTombstone(
        entityId: t.entityId,
        entityType: t.entityType,
        deletedAt: t.deletedAt,
      ));
    }
    FavoritesService().getFavoriteTombstones().forEach((id, ts) {
      out.add(SyncTombstone(
          entityId: id, entityType: 'favorite', deletedAt: ts));
    });
    return out;
  }

  /// favorited quizId -> addedAt ISO, for last-write-wins favorite merging.
  Map<String, String> _localFavoriteAddedAt() {
    final fav = FavoritesService();
    return {
      for (final id in fav.getAllFavoriteIds())
        id: encodeSyncTime(fav.favoriteAddedAt(id)),
    };
  }

  /// Applies incoming tombstones: records each (keeping the latest deletedAt)
  /// and deletes any local entity that is present and older than the deletion.
  /// Returns how many of each entity type were actually deleted.
  Future<
          ({
            int folders,
            int quizzes,
            int questions,
            int favorites,
            List<String> revivedFolders
          })>
      _applyIncomingTombstones(List<SyncTombstone> tombs) async {
    int fDel = 0, qzDel = 0, qDel = 0, favDel = 0;
    final revivedFolders = <String>[];
    final questionsT = tombs.where((t) => t.entityType == 'question');
    final quizzesT = tombs.where((t) => t.entityType == 'quiz');
    final foldersT = tombs.where((t) => t.entityType == 'folder');
    final favsT = tombs.where((t) => t.entityType == 'favorite');

    // Delete questions → quizzes → folders to mirror the local cascade order.
    await _db!.transaction(() async {
      for (final t in questionsT) {
        final e = await _db!.getQuestionById(t.entityId);
        if (e != null && t.deletedAt.isAfter(e.updatedAt)) {
          // touchQuizzes:false — otherwise deleting the question would bump the
          // parent quiz's updatedAt to now, making it look newer than its own
          // incoming tombstone and wrongly sparing it from deletion below.
          await _db!.deleteQuestion(t.entityId,
              tombstone: false, touchQuizzes: false);
          await SrsService().deleteUserData(t.entityId);
          qDel++;
        }
        await _db!.recordTombstone(t.entityId, 'question', t.deletedAt);
      }
      for (final t in quizzesT) {
        final e = await _db!.getQuizById(t.entityId);
        if (e != null && t.deletedAt.isAfter(e.updatedAt)) {
          // Deleting the quiz also deletes its questions. A question edited
          // after the deletion survived its own tombstone above; keep the quiz
          // for it too, like a folder with newer content, so the edit is not
          // lost. It comes back on the deleting peer at the next sync.
          if (await _db!.quizHasQuestionEditedSince(
              t.entityId, t.deletedAt)) {
            await _db!.touchQuiz(t.entityId);
            await _db!.clearTombstone(t.entityId, 'quiz');
            continue;
          }
          await _db!.deleteQuiz(t.entityId, tombstone: false);
          qzDel++;
        }
        await _db!.recordTombstone(t.entityId, 'quiz', t.deletedAt);
      }

      // Folders arrive in no particular order. A folder is only removed once
      // it is empty, so a parent waits for its children; whatever still holds
      // content when nothing more can be removed is revived. That way a
      // revived subfolder never ends up inside a deleted parent.
      final pending = <SyncTombstone>[];
      for (final t in foldersT) {
        if (await _db!.getFolderById(t.entityId) == null) {
          // Already gone locally: keep re-propagating the deletion.
          await _db!.recordTombstone(t.entityId, 'folder', t.deletedAt);
        } else {
          pending.add(t);
        }
      }
      Future<void> revive(SyncTombstone t) async {
        // Cancel the deletion; revive so the folder wins and comes back on
        // the deleting peer at the next sync (union of both devices' content).
        await _db!.touchFolder(t.entityId);
        await _db!.clearTombstone(t.entityId, 'folder');
        revivedFolders.add(t.entityId);
      }
      var progress = true;
      while (progress && pending.isNotEmpty) {
        progress = false;
        for (final t in [...pending]) {
          final e = (await _db!.getFolderById(t.entityId))!;
          // Preserve the folder if it was edited after the deletion (existing
          // last-write-wins), or if the peer added/changed content inside it
          // after the deletion.
          final editedAfter = !t.deletedAt.isAfter(e.updatedAt);
          final hasNewChildren =
              await _db!.folderHasContentNewerThan(t.entityId, t.deletedAt);
          if (editedAfter || hasNewChildren) {
            await revive(t);
          } else if (await _db!.folderHasChildren(t.entityId)) {
            continue; // retry once its children are handled
          } else {
            await _db!.deleteFolderRow(t.entityId, tombstone: false);
            fDel++;
            await _db!.recordTombstone(t.entityId, 'folder', t.deletedAt);
          }
          pending.remove(t);
          progress = true;
        }
      }
      for (final t in pending) {
        await revive(t);
      }
    });

    for (final t in favsT) {
      final had = FavoritesService().isFavorite(t.entityId);
      await FavoritesService().applyFavoriteTombstone(t.entityId, t.deletedAt);
      if (had && !FavoritesService().isFavorite(t.entityId)) favDel++;
    }
    return (
      folders: fDel,
      quizzes: qzDel,
      questions: qDel,
      favorites: favDel,
      revivedFolders: revivedFolders,
    );
  }

  // ── Payload building ─────────────────────────────────────────

  Future<SyncPayload> _buildPayload({
    required List<String> folderIds,
    required List<String> quizIds,
    required List<String> questionIds,
    bool includeSrs = false,
    bool includeFavorites = false,
    Map<String, int>? reviewLogsFor,
    Map<String, int>? externalScoresFor,
  }) async {
    final foldersJson = <Map<String, dynamic>>[];
    for (final id in folderIds) {
      final f = await _db!.getFolderById(id);
      if (f == null) continue;
      foldersJson.add({
        'id': f.id,
        'parentId': f.parentFolderId,
        'title': f.title,
        'imageName':
            f.imagePath != null ? p.basename(f.imagePath!) : null,
        'updatedAt': encodeSyncTime(f.updatedAt),
      });
    }

    final quizzesJson = <Map<String, dynamic>>[];
    for (final id in quizIds) {
      final quiz = await _db!.getQuizById(id);
      if (quiz == null) continue;
      final questionsInQuiz = await _db!.getQuestionsForQuiz(quiz.id);
      quizzesJson.add({
        'id': quiz.id,
        'folderId': quiz.folderId,
        'title': quiz.title,
        'imageName':
            quiz.imagePath != null ? p.basename(quiz.imagePath!) : null,
        'languageCode': quiz.languageCode,
        'typoTolerance': quiz.typoTolerance,
        'questionIds': questionsInQuiz.map((q) => q.id).toList(),
        'updatedAt': encodeSyncTime(quiz.updatedAt),
      });
    }

    final questionsJson = <Map<String, dynamic>>[];
    final imageFilenames = <String>{};

    for (final id in questionIds) {
      final q = await _db!.getQuestionById(id);
      if (q == null) continue;
      final config =
          Map<String, dynamic>.from(jsonDecode(q.answerConfig) as Map);

      // Replace full paths with basenames in flashcard config
      final syncConfig = _normalizeConfigImagePaths(config, q.answerType, imageFilenames);

      if (q.imagePath != null) imageFilenames.add(p.basename(q.imagePath!));

      // Collect all image variant basenames
      List<String>? imageVariants;
      if (q.imagePathVariants != null) {
        final paths = List<String>.from(
            jsonDecode(q.imagePathVariants!) as List);
        imageVariants = paths.map((path) {
          final name = p.basename(path);
          imageFilenames.add(name);
          return name;
        }).toList();
      }

      // Normalize occlusionConfig path keys to basenames
      final normalizedOcclusion = _normalizeOcclusionConfig(
          q.occlusionConfig, q.answerType, imageFilenames);

      questionsJson.add({
        'id': q.id,
        'questionText': q.questionText,
        'questionVariants': q.questionVariants != null
            ? jsonDecode(q.questionVariants!)
            : null,
        'answerType': q.answerType,
        'answerConfig': syncConfig,
        'explanation': q.explanation,
        'imageName':
            q.imagePath != null ? p.basename(q.imagePath!) : null,
        // if-elements (not the `?x` null-aware form) so build_runner's older
        // bundled analyzer can parse this file during code generation.
        // ignore: use_null_aware_elements
        if (imageVariants != null) 'imageVariants': imageVariants,
        // ignore: use_null_aware_elements
        if (normalizedOcclusion != null) 'occlusionConfig': normalizedOcclusion,
        'updatedAt': encodeSyncTime(q.updatedAt),
      });
    }

    // Collect folder + quiz image names
    for (final fj in foldersJson) {
      if (fj['imageName'] != null) imageFilenames.add(fj['imageName'] as String);
    }
    for (final qj in quizzesJson) {
      if (qj['imageName'] != null) imageFilenames.add(qj['imageName'] as String);
    }

    // SRS data — question IDs are UUID strings directly
    final srsDataJson = includeSrs ? _buildSrsData() : <Map<String, dynamic>>[];

    // Favorites
    final favIds = includeFavorites
        ? FavoritesService().getAllFavoriteIds()
        : <String>[];

    return SyncPayload(
      folders: foldersJson,
      quizzes: quizzesJson,
      questions: questionsJson,
      srsData: srsDataJson,
      favoriteSyncIds: favIds,
      imageFilenames: imageFilenames.toList(),
      // Streak, always included so peers can merge/overwrite. The reminder
      // settings are per-device and never sync; the streak toggle rides in
      // settingsData.
      streakData: _buildStreakData(),
      statisticsData: StatisticsService().exportForSync(),
      settingsData: _buildSettingsData(),
      // Deletions ride along so the receiver removes them; favorite add-times
      // accompany the favorite ids for last-write-wins merging.
      tombstones: await _collectLocalTombstones(),
      favoriteAddedAt: includeFavorites ? _localFavoriteAddedAt() : const {},
      // Review history the receiver lacks, judged by its manifest heads.
      reviewLogs: reviewLogsFor == null
          ? const []
          : ReviewLogService().exportSince(reviewLogsFor),
      reviewLogHeads:
          reviewLogsFor == null ? const {} : ReviewLogService().heads,
      externalScores: externalScoresFor == null
          ? const []
          : ExternalScoreService().exportSince(externalScoresFor),
      externalScoreHeads:
          externalScoresFor == null ? const {} : ExternalScoreService().heads,
    );
  }

  /// Serializes the local streak state for a sync payload / push response.
  Map<String, dynamic> _buildStreakData() {
    final streak = StreakService();
    return {
      'streakCount': streak.currentStreak,
      'highestStreak': streak.highestStreak,
      'lastActivityDate': streak.lastActivityDate,
      'freezesUsedThisWeek': streak.freezesUsedThisWeek,
      'weekAnchor': streak.weekAnchor,
      'freezeDates': streak.freezeDates,
    };
  }

  /// Serializes the synced settings (see [SettingsService.syncedKeys]).
  Map<String, dynamic> _buildSettingsData() => {
        ...SettingsService().exportForSync(),
        'streak': StreakService().exportEnabledForSync(),
      };

  /// Serializes all local SRS entries for a sync payload / push response.
  List<Map<String, dynamic>> _buildSrsData() {
    final out = <Map<String, dynamic>>[];
    for (final data in SrsService().getAllUserData()) {
      out.add({
        'questionId': data.questionId,
        'streak': data.streak,
        'easeFactor': data.easeFactor,
        'intervalSeconds': data.intervalSeconds,
        'lastReviewed': encodeSyncTime(data.lastReviewed),
        'nextReview': encodeSyncTime(data.nextReview),
        'spacedRepetitionEnabled': data.spacedRepetitionEnabled,
        'enrollmentChangedAt': data.enrollmentChangedAt == null
            ? null
            : encodeSyncTime(data.enrollmentChangedAt!),
        'queued': data.queued,
        // FSRS memory state; null until the card is reviewed under FSRS. An
        // older peer ignores these keys and sends none back.
        'stability': data.stability,
        'difficulty': data.difficulty,
        'fsrsState': data.fsrsState,
        'fsrsStep': data.fsrsStep,
        // Map card border stage. An older peer ignores these keys.
        'mapStage': data.mapStage,
        'mapStageMisses': data.mapStageMisses,
        // Leech count and suspension. An older peer ignores these keys.
        'lapses': data.lapses,
        'suspended': data.suspended,
        'suspendedChangedAt': data.suspendedChangedAt == null
            ? null
            : encodeSyncTime(data.suspendedChangedAt!),
      });
    }
    return out;
  }

  Map<String, dynamic> _normalizeConfigImagePaths(
    Map<String, dynamic> config,
    String answerType,
    Set<String> imageFilenames,
  ) =>
      basenameConfigImagePaths(config, answerType, collect: imageFilenames);

  /// Normalizes occlusionConfig path keys to basenames for network transfer.
  Map<String, dynamic>? _normalizeOcclusionConfig(
    String? occlusionConfigJson,
    String answerType,
    Set<String> imageFilenames,
  ) =>
      basenameOcclusionConfig(occlusionConfigJson, answerType,
          collect: imageFilenames);

  // ── Import ───────────────────────────────────────────────────

  /// Parses an ISO-8601 `updatedAt` value from a payload map; null when absent
  /// (older client) or unparseable.
  static DateTime? _parseTs(dynamic value) =>
      value is String ? tryDecodeSyncTime(value) : null;

  /// Imports content (+ favorites) from [payload].
  ///
  /// When [applyNonContentState] is true, also applies streak / statistics /
  /// SRS — in merge mode (highest/newer wins) by default, or in overwrite mode
  /// (mirror the sender) when [overwriteState] is true. The pull path passes
  /// false because that state round-trips via the push response instead.
  /// When [applyTombstones] is true (push import on the acceptor), the
  /// payload's deletions are applied after content. The initiator's pull import
  /// passes false because it already applied the remote's deletions from the
  /// manifest.
  Future<SyncResult> _importPayload(
    SyncPayload payload, {
    bool applyNonContentState = true,
    bool overwriteState = false,
    bool applyTombstones = true,
    List<String>? revivedFoldersOut,
  }) async {
    int foldersAdded = 0, quizzesAdded = 0, questionsAdded = 0;
    int foldersUpdated = 0, quizzesUpdated = 0, questionsUpdated = 0;
    int srsUpdated = 0, favoritesAdded = 0;

    final folderIdMap = <String, String>{};
    final questionIdMap = <String, String>{};

    await _db!.transaction(() async {
      // 1. Questions (no dependencies)
      for (final qJson in payload.questions) {
        final id = qJson['id'] as String;

        final answerType = qJson['answerType'] as String;
        final configRaw =
            Map<String, dynamic>.from(qJson['answerConfig'] as Map);
        // Normalizing rather than localizing: an older peer may still send an
        // absolute path, and basename is what this database stores.
        final localConfig = basenameConfigImagePaths(configRaw, answerType);

        final variants =
            (qJson['questionVariants'] as List?)?.map((e) => e as String).toList();
        final questionText = variants?.isNotEmpty == true
            ? variants!.first
            : qJson['questionText'] as String? ?? '';

        // The wire has always carried basenames; that is now also what the
        // database stores, so there is nothing to localize.
        final imgName = qJson['imageName'] as String?;
        final imagePath = (imgName == null || p.basename(imgName).isEmpty)
            ? null
            : p.basename(imgName);

        final imageVariantsRaw = qJson['imageVariants'] as List?;
        final imagePathVariants = imageVariantsRaw == null
            ? null
            : jsonEncode(imageVariantsRaw
                .map((n) => p.basename(n as String))
                .toList());

        final occlusionRaw = qJson['occlusionConfig'];
        final occlusionConfig =
            occlusionRaw == null ? null : jsonEncode(occlusionRaw);

        final incomingTs = _parseTs(qJson['updatedAt']);
        final existing = await _db!.getQuestionById(id);
        if (existing != null) {
          questionIdMap[id] = existing.id;
          // Last-write-wins: keep the local copy when it is strictly newer.
          // Hard sync (overwriteState) forces the sender's copy regardless.
          if (!overwriteState &&
              incomingTs != null &&
              existing.updatedAt.isAfter(incomingTs)) {
            continue;
          }
          await _db!.updateQuestion(QuestionsCompanion(
            id: Value(id),
            questionText: Value(questionText),
            questionVariants: (variants != null && variants.length > 1)
                ? Value(jsonEncode(variants))
                : const Value<String?>(null),
            answerType: Value(answerType),
            answerConfig: Value(jsonEncode(localConfig)),
            explanation: Value(qJson['explanation'] as String?),
            imagePath: Value(imagePath),
            imagePathVariants: Value(imagePathVariants),
            occlusionConfig: Value(occlusionConfig),
            updatedAt:
                incomingTs != null ? Value(incomingTs) : const Value.absent(),
          ));
          questionsUpdated++;
          continue;
        }

        final newId = await _db!.insertQuestion(QuestionsCompanion(
          id: Value(id),
          questionText: Value(questionText),
          questionVariants: variants != null && variants.length > 1
              ? Value(jsonEncode(variants))
              : const Value.absent(),
          answerType: Value(answerType),
          answerConfig: Value(jsonEncode(localConfig)),
          explanation: Value(qJson['explanation'] as String?),
          imagePath: Value(imagePath),
          imagePathVariants: Value(imagePathVariants),
          occlusionConfig: Value(occlusionConfig),
          updatedAt:
              incomingTs != null ? Value(incomingTs) : const Value.absent(),
        ));
        questionIdMap[id] = newId;
        questionsAdded++;
      }

      // 2. Folders — first pass: insert (without parent) or update in place.
      // Existing folders get their parent set directly here; newly inserted
      // folders are wired up in the second pass.
      final newFolderIds = <String>{};
      for (final fJson in payload.folders) {
        final id = fJson['id'] as String;

        // The wire has always carried basenames; that is now also what the
        // database stores, so there is nothing to localize.
        final imgName = fJson['imageName'] as String?;
        final imagePath = (imgName == null || p.basename(imgName).isEmpty)
            ? null
            : p.basename(imgName);

        final incomingTs = _parseTs(fJson['updatedAt']);
        final existing = await _db!.getFolderById(id);
        if (existing != null) {
          folderIdMap[id] = existing.id;
          // Last-write-wins: keep the local copy when it is strictly newer.
          // Hard sync (overwriteState) forces the sender's copy regardless.
          if (!overwriteState &&
              incomingTs != null &&
              existing.updatedAt.isAfter(incomingTs)) {
            continue;
          }
          await _db!.updateFolder(FoldersCompanion(
            id: Value(id),
            parentFolderId: Value(fJson['parentId'] as String?),
            title: Value(fJson['title'] as String),
            imagePath: Value(imagePath),
            updatedAt:
                incomingTs != null ? Value(incomingTs) : const Value.absent(),
          ));
          foldersUpdated++;
          continue;
        }

        final newId = await _db!.insertFolder(FoldersCompanion(
          id: Value(id),
          title: Value(fJson['title'] as String),
          imagePath: Value(imagePath),
          updatedAt:
              incomingTs != null ? Value(incomingTs) : const Value.absent(),
        ));
        folderIdMap[id] = newId;
        newFolderIds.add(id);
        foldersAdded++;
      }
      // Second pass: wire up parents for newly inserted folders. Resolve the
      // parent via the import map, falling back to a DB lookup so a new folder
      // nested under a pre-existing (unchanged, not-in-payload) parent is not
      // orphaned to the root.
      for (final fJson in payload.folders) {
        final id = fJson['id'] as String;
        if (!newFolderIds.contains(id)) continue;
        final parentId = fJson['parentId'] as String?;
        if (parentId == null) continue;
        final localId = folderIdMap[id];
        final parentLocalId =
            folderIdMap[parentId] ?? (await _db!.getFolderById(parentId))?.id;
        if (localId != null && parentLocalId != null) {
          await _db!.updateFolderParentId(localId, parentLocalId);
        }
      }

      // 3. Quizzes + junction rows
      for (final qzJson in payload.quizzes) {
        final id = qzJson['id'] as String;
        String quizLocalId;

        final folderId = qzJson['folderId'] as String?;
        final folderLocalId = folderId != null
            ? (folderIdMap[folderId] ??
                (await _db!.getFolderById(folderId))?.id)
            : null;

        // The wire has always carried basenames; that is now also what the
        // database stores, so there is nothing to localize.
        final imgName = qzJson['imageName'] as String?;
        final imagePath = (imgName == null || p.basename(imgName).isEmpty)
            ? null
            : p.basename(imgName);

        final incomingTs = _parseTs(qzJson['updatedAt']);
        final existing = await _db!.getQuizById(id);
        // Incoming wins unless the local copy is strictly newer. Hard sync
        // (overwriteState) forces the sender's copy regardless.
        final bool quizIncomingWins = overwriteState ||
            existing == null ||
            !(incomingTs != null && existing.updatedAt.isAfter(incomingTs));
        if (existing != null) {
          quizLocalId = existing.id;
          if (quizIncomingWins) {
            await _db!.updateQuiz(QuizzesCompanion(
              id: Value(id),
              folderId: Value(folderLocalId),
              title: Value(qzJson['title'] as String),
              imagePath: Value(imagePath),
              languageCode: Value(qzJson['languageCode'] as String?),
              // An older peer sends none: keep ours, as replace() would
              // otherwise reset it.
              typoTolerance: Value(
                  qzJson['typoTolerance'] as bool? ?? existing.typoTolerance),
              updatedAt: incomingTs != null
                  ? Value(incomingTs)
                  : const Value.absent(),
            ));
            quizzesUpdated++;
          }
        } else {
          quizLocalId = await _db!.insertQuiz(QuizzesCompanion(
            id: Value(id),
            folderId: Value(folderLocalId),
            title: Value(qzJson['title'] as String),
            imagePath: Value(imagePath),
            languageCode: Value(qzJson['languageCode'] as String?),
            typoTolerance: Value(qzJson['typoTolerance'] as bool? ?? true),
            updatedAt:
                incomingTs != null ? Value(incomingTs) : const Value.absent(),
          ));
          quizzesAdded++;
        }

        // Resolve the sender's full ordered membership to local question IDs.
        final orderedLocalIds = <String>[];
        for (final qId
            in (qzJson['questionIds'] as List).map((e) => e as String)) {
          var qLocalId = questionIdMap[qId];
          if (qLocalId == null) {
            // Question already exists locally but wasn't included in this payload
            // (e.g. peer has it, so it was excluded from the delta).
            final localQ = await _db!.getQuestionById(qId);
            if (localQ != null) qLocalId = localQ.id;
          }
          if (qLocalId != null) orderedLocalIds.add(qLocalId);
        }

        if (quizIncomingWins) {
          // Full replace — propagates additions, reorders, and removals.
          await _db!.replaceQuizJunctions(quizLocalId, orderedLocalIds);
        } else {
          // Local quiz is newer: keep its membership/order, but additively wire
          // up any brand-new questions so they aren't orphaned.
          int order = 0;
          for (final qLocalId in orderedLocalIds) {
            await _db!.insertJunctionRowSafe(quizLocalId, qLocalId, order++);
          }
        }
      }
    });

    // Imported content is live again — drop any stale local tombstone for it
    // (a newer edit / re-create supersedes an older deletion).
    for (final qJson in payload.questions) {
      await _db!.clearTombstone(qJson['id'] as String, 'question');
    }
    for (final fJson in payload.folders) {
      await _db!.clearTombstone(fJson['id'] as String, 'folder');
    }
    for (final qzJson in payload.quizzes) {
      await _db!.clearTombstone(qzJson['id'] as String, 'quiz');
    }

    // Favorites (outside transaction — Hive)
    // Only add favorites whose quiz exists (prevents broken refs); a newer
    // local unfavorite overrides via applyFavoriteAdd.
    for (final favId in payload.favoriteSyncIds) {
      final quizExists = await _db!.getQuizById(favId) != null;
      if (!quizExists) continue;
      final addedAt = tryDecodeSyncTime(payload.favoriteAddedAt[favId]) ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final had = FavoritesService().isFavorite(favId);
      await FavoritesService().applyFavoriteAdd(favId, addedAt);
      if (!had && FavoritesService().isFavorite(favId)) favoritesAdded++;
    }

    // Non-content state (streak / statistics / SRS).
    bool statsWereMerged = false;
    bool settingsWereMerged = false;
    if (applyNonContentState) {
      srsUpdated = await _applySrs(payload.srsData, overwrite: overwriteState);
      // Review and score history are unioned in both modes: they are a
      // record of answers given, not state a hard sync should roll back.
      await ReviewLogService().merge(payload.reviewLogs);
      await ExternalScoreService().merge(payload.externalScores);
      // Statistics carry the practice-day history, so merge them first; the
      // streak count is then derived from the combined studied-day set. Only
      // the all-time highest is carried across from the peer scalar.
      statsWereMerged =
          await _applyStatistics(payload.statisticsData, overwrite: overwriteState);
      await _applyStreak(payload.streakData, overwrite: overwriteState);
      await StreakService()
          .recomputeFromHistory(StatisticsService().getActiveDays());
      settingsWereMerged = await _applySettings(payload.settingsData,
          overwrite: overwriteState);
    }

    // Apply the sender's deletions (acceptor push import). The initiator's pull
    // passes applyTombstones:false — it already applied the remote's deletions
    // from the manifest.
    int fDel = 0, qzDel = 0, qDel = 0, favDel = 0;
    if (applyTombstones) {
      final d = await _applyIncomingTombstones(payload.tombstones);
      fDel = d.folders;
      qzDel = d.quizzes;
      qDel = d.questions;
      favDel = d.favorites;
      revivedFoldersOut?.addAll(d.revivedFolders);
    }

    return SyncResult(
      foldersAdded: foldersAdded,
      quizzesAdded: quizzesAdded,
      questionsAdded: questionsAdded,
      foldersUpdated: foldersUpdated,
      quizzesUpdated: quizzesUpdated,
      questionsUpdated: questionsUpdated,
      srsUpdated: srsUpdated,
      favoritesAdded: favoritesAdded,
      foldersDeleted: fDel,
      quizzesDeleted: qzDel,
      questionsDeleted: qDel,
      favoritesRemoved: favDel,
      statisticsUpdated: statsWereMerged,
      settingsUpdated: settingsWereMerged,
    );
  }

  // ── Non-content state apply (merge vs overwrite) ─────────────
  // Merge mode (normal sync): highest streak / newer review / max stats win.
  // Overwrite mode (hard sync): this device is forced to mirror the sender.

  /// Carries the peer's all-time highest streak across. The live streak count,
  /// last-activity date and freeze days are NOT taken from the peer scalar —
  /// they are derived from the merged practice-day history by
  /// [StreakService.recomputeFromHistory], which the caller runs *after* the
  /// statistics merge (so the studied-day set reflects both devices).
  Future<void> _applyStreak(Map<String, dynamic>? streakData,
      {required bool overwrite}) async {
    if (streakData == null) return;
    final highest = (streakData['highestStreak'] as num?)?.toInt() ?? 0;
    if (overwrite) {
      await StreakService().setHighestStreak(highest);
    } else {
      await StreakService().mergeHighestStreak(highest);
    }
  }

  Future<bool> _applyStatistics(Map<String, dynamic>? statsData,
      {required bool overwrite}) async {
    if (statsData == null) return false;
    if (overwrite) {
      // Hard sync is an intentional forced mirror — always report it.
      await StatisticsService().replaceFromSync(statsData);
      return true;
    }
    return await StatisticsService().mergeFromSync(statsData);
  }

  /// Merges (or, on hard sync, mirrors) the peer's synced settings. Returns
  /// whether any setting changed.
  Future<bool> _applySettings(Map<String, dynamic>? settingsData,
      {required bool overwrite}) async {
    if (settingsData == null) return false;
    final settings = SettingsService();
    final oldLanguage = settings.languageCode;
    final changed =
        await settings.mergeFromSync(settingsData, overwrite: overwrite);
    final streakData = settingsData['streak'] is Map
        ? Map<String, dynamic>.from(settingsData['streak'] as Map)
        : null;
    final streakChanged = await StreakService()
        .mergeEnabledFromSync(streakData, overwrite: overwrite);
    // The reminder text is baked in when scheduled.
    if (settings.languageCode != oldLanguage) {
      await StreakService().refreshReminder();
    }
    return changed || streakChanged;
  }

  /// Applies incoming SRS entries (skipping ones whose question is absent
  /// locally). Returns the number of SRS-enabled entries applied.
  Future<int> _applySrs(List<Map<String, dynamic>> srsData,
      {required bool overwrite}) async {
    final entries = <UserQuestionData>[];
    for (final srsJson in srsData) {
      final questionId = srsJson['questionId'] as String;
      if (await _db!.getQuestionById(questionId) == null) continue;
      // A peer on an older build sends no `queued`; keep our own state rather
      // than letting "release wins" flush the local queue.
      final queued = srsJson['queued'] as bool? ??
          SrsService().getStoredUserData(questionId)?.queued ??
          false;
      // Likewise an older peer sends no map stage: keep ours.
      final stored = SrsService().getStoredUserData(questionId);
      entries.add(UserQuestionData(
        questionId: questionId,
        mapStage: (srsJson['mapStage'] as num?)?.toInt() ?? stored?.mapStage ?? 0,
        mapStageMisses: (srsJson['mapStageMisses'] as num?)?.toInt() ??
            stored?.mapStageMisses ??
            0,
        // Same for lapses and suspension: an older peer sends none, so ours
        // (with its own timestamp) stands.
        lapses: (srsJson['lapses'] as num?)?.toInt() ?? stored?.lapses ?? 0,
        suspended: srsJson.containsKey('suspended')
            ? srsJson['suspended'] as bool? ?? false
            : stored?.suspended ?? false,
        suspendedChangedAt: srsJson.containsKey('suspended')
            ? (srsJson['suspendedChangedAt'] != null
                ? decodeSyncTime(srsJson['suspendedChangedAt'] as String)
                : null)
            : stored?.suspendedChangedAt,
        streak: (srsJson['streak'] as num).toInt(),
        easeFactor: (srsJson['easeFactor'] as num).toDouble(),
        intervalSeconds: (srsJson['intervalSeconds'] as num).toDouble(),
        spacedRepetitionEnabled: srsJson['spacedRepetitionEnabled'] as bool,
        enrollmentChangedAt: srsJson['enrollmentChangedAt'] != null
            ? decodeSyncTime(srsJson['enrollmentChangedAt'] as String)
            : null,
        queued: queued,
        stability: (srsJson['stability'] as num?)?.toDouble(),
        difficulty: (srsJson['difficulty'] as num?)?.toDouble(),
        fsrsState: (srsJson['fsrsState'] as num?)?.toInt(),
        fsrsStep: (srsJson['fsrsStep'] as num?)?.toInt(),
        lastReviewed: decodeSyncTime(srsJson['lastReviewed'] as String),
        nextReview: decodeSyncTime(srsJson['nextReview'] as String),
      ));
    }
    if (overwrite) {
      // Hard sync is an intentional full replace — report all enabled entries.
      await SrsService().replaceAllFromSync(entries);
      return entries.where((e) => e.spacedRepetitionEnabled).length;
    }
    // Merge mode: count only entries whose stored value actually changed.
    int changed = 0;
    for (final e in entries) {
      if (await SrsService().upsertUserData(e)) changed++;
    }
    return changed;
  }

  // ── Image transfer ───────────────────────────────────────────

  // Returns true if the image is available locally after the call (either it
  // already existed or was successfully downloaded), false on failure.
  Future<bool> _fetchImage(String base, String imageName) async {
    final safeName = p.basename(imageName);
    if (safeName.isEmpty) return true;
    final imgDir = contentDir.path;
    final localFile = File(p.join(imgDir, safeName));
    if (await localFile.exists()) return true;
    try {
      final resp = await http
          .get(Uri.parse('$base/sync/image?name=${Uri.encodeComponent(safeName)}'))
          .timeout(const Duration(seconds: 30));
      if (resp.statusCode == 200) {
        await localFile.writeAsBytes(resp.bodyBytes);
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  // ── Utilities ────────────────────────────────────────────────

  String get _deviceName {
    if (_myDeviceName.isNotEmpty) return _myDeviceName;
    try {
      return Platform.localHostname;
    } catch (_) {
      return 'Leerlus Device';
    }
  }

  void _progress(SyncStage stage, {String? deviceName}) {
    if (!_syncProgressController.isClosed) {
      _syncProgressController.add(SyncProgress(stage, deviceName: deviceName));
    }
  }

  void dispose() {
    _server?.close();
    _acceptorFallbackTimer?.cancel();
    discovery.dispose();
    _syncProgressController.close();
    _incomingRequestController.close();
    _acceptorDoneController.close();
  }
}

/// A step of [SyncService.syncWith]. The service reports the step and the
/// screen words it, so progress follows the app language.
enum SyncStage {
  connecting,
  readingInventory,
  sending,
  syncing,
  removing,
  fetching,
  downloadingImages,
  importing,
  complete,
}

class SyncProgress {
  final SyncStage stage;

  /// The peer's name, for [SyncStage.connecting] and [SyncStage.removing].
  final String? deviceName;

  const SyncProgress(this.stage, {this.deviceName});
}

enum SyncFailure { rejected, busy, readInventory, remoteImport, hardDelete, fetch }

class SyncException implements Exception {
  final SyncFailure failure;

  /// The peer's HTTP status, for failures caused by a bad response.
  final int? statusCode;

  const SyncException(this.failure, {this.statusCode});

  @override
  String toString() =>
      'SyncException: ${failure.name}${statusCode == null ? '' : ' ($statusCode)'}';
}

/// An incoming sync request waiting for the user to accept it.
class SyncRequest {
  final String deviceName;

  /// The other device asked to overwrite this one (hard sync).
  final bool hardSync;

  const SyncRequest({required this.deviceName, required this.hardSync});
}
