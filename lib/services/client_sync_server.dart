import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:uuid/uuid.dart';

import '../data/database_provider.dart';
import '../models/sync_tiers.dart';
import '../models/rest_api_key.dart';
import '../repositories/connection_api_key_repository.dart';
import '../repositories/rest_api_key_repository.dart';
import '../utils/logging_util.dart';
import 'central_server_manager.dart';
import 'encrypted_session.dart';
import 'remote_tpv_auth_service.dart';
import 'remote_tpv_protocol.dart';
import 'sync/wire_compression.dart';
import 'sync/wire_serializer.dart';
import 'sync/central_table_snapshot_cursor.dart';
import 'sync/central_restore_snapshot.dart';
import 'sync/restore_live_event_buffer.dart';

/// Callback signature for checking if the client database is empty.
/// Receives the deviceId (TERMId) and optional storeId of the connecting terminal.
typedef DatabaseEmptyChecker = Future<bool> Function(String deviceId,
    {String? storeId});

/// Callback to ensure a per-device database exists (create on first connect).
/// The storeId identifies which store (tienda) the device belongs to.
typedef DeviceDatabaseEnsurer = Future<void> Function(String deviceId,
    {String? storeId});

/// Callback to obtain the master DB provider for REST API queries.
typedef MasterDbGetter = Future<DatabaseProvider> Function();

/// Callback invoked after HTTP authentication succeeds and before the wsToken
/// is returned to the device.
typedef DeviceAuthenticatedCallback = Future<void> Function(
  String deviceId, {
  String? storeId,
  String? keyType,
});

/// Callback invoked after a REST API write lands in the master DB.
typedef RestApiWriteFanoutHandler = Future<bool> Function({
  required String tableName,
  required List<Map<String, dynamic>> changes,
  Set<String>? targetStoreIds,
});

typedef RemoteTpvAuthContextResolver = Future<RemoteTpvAuthContext?> Function(
  HttpRequest request, {
  required String clientId,
  required String? requestedStoreId,
});

bool shouldDeliverSystemEventToDevice({
  required String deviceId,
  required String? deviceStoreId,
  required String targetStoreId,
  required String? deviceKeyType,
  String? requiredKeyType,
  String? excludeDeviceId,
  Set<String>? excludeDeviceIds,
}) {
  if (excludeDeviceId != null && deviceId == excludeDeviceId) {
    return false;
  }
  if (excludeDeviceIds != null && excludeDeviceIds.contains(deviceId)) {
    return false;
  }
  if (deviceStoreId != targetStoreId) {
    return false;
  }
  if (requiredKeyType != null && deviceKeyType != requiredKeyType) {
    return false;
  }
  return true;
}

String incomingMessageDeduplicationKey({
  required String deviceId,
  required String messageType,
  required String messageId,
}) =>
    '$deviceId|$messageType|$messageId';

bool shouldApplyTransportMessageDeduplication({
  required String messageType,
  required String? requestId,
  bool hasDurableSnapshotCursor = false,
}) {
  if (const {
    'live_state_capture_begin',
    'live_state_capture_chunk',
    'live_state_capture_commit',
    'live_state_capture_capabilities',
  }.contains(messageType)) return false;
  if (messageType == 'table_state_changed' && hasDurableSnapshotCursor) {
    return false;
  }
  // data_sync retries must reach CentralServerManager so its durable request
  // record can replay the ACK when the original response was lost.
  return messageType != 'data_sync' || requestId == null || requestId.isEmpty;
}

Map<String, dynamic> bindAuthenticatedTableSnapshot({
  required Map<String, dynamic> data,
  required String deviceId,
  required String? boundStoreId,
  required String? keyType,
}) {
  if (keyType != 'servidor_tienda') {
    throw StateError(
        'Only store servers can publish authoritative table state');
  }
  for (final key in const ['sourceSTOREId', 'sourceStoreId', 'storeId']) {
    final claimed = data[key]?.toString().trim() ?? '';
    if (claimed.isNotEmpty && claimed != boundStoreId?.trim()) {
      throw StateError('Table snapshot $key differs from authenticated store');
    }
  }
  final scope = resolveDataSyncStoreScope(
    deviceId: deviceId,
    boundStoreId: boundStoreId,
    claimedStoreId:
        (data['sourceSTOREId'] ?? data['sourceStoreId'] ?? data['storeId'])
            ?.toString(),
  );
  if (!scope.isAccepted) {
    throw StateError(scope.error ?? 'Invalid table snapshot store scope');
  }
  final normalized = Map<String, dynamic>.from(data)
    ..removeWhere((key, _) => key.startsWith('_'));
  return {
    ...normalized,
    'sourceSTOREId': scope.storeId,
    '_boundStoreId': scope.storeId,
    '_deviceId': deviceId,
  };
}

String _formatIncomingConsistencyTableList(Iterable<String> tables,
    {int limit = 8}) {
  final values =
      tables.where((table) => table.isNotEmpty).toList(growable: false);
  if (values.isEmpty) {
    return '<none>';
  }
  if (values.length <= limit) {
    return values.join(',');
  }
  final visible = values.take(limit).join(',');
  return '$visible (+${values.length - limit} more)';
}

String _truncateIncomingConsistencyLog(String value, {int maxLength = 400}) {
  if (value.length <= maxLength) {
    return value;
  }
  return '${value.substring(0, maxLength)}...';
}

Map<String, dynamic>? _incomingConsistencyEntry(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return value.map((key, entryValue) => MapEntry(key.toString(), entryValue));
  }
  return null;
}

String _summarizeIncomingConsistencyPayload(dynamic rawChecksums) {
  if (rawChecksums is! Map) {
    return 'checksumsType=${rawChecksums.runtimeType}';
  }

  final entries = rawChecksums.entries.toList(growable: false);
  final missingPrimaryKeyTables = <String>[];
  final malformedTables = <String>[];
  var tablesWithPrimaryKeys = 0;
  var tablesWithFingerprints = 0;

  for (final entry in entries) {
    final checksumEntry = _incomingConsistencyEntry(entry.value);
    if (checksumEntry == null) {
      malformedTables.add(entry.key.toString());
      continue;
    }

    final primaryKeyColumns = checksumEntry['primaryKeyColumns'];
    final rowFingerprints = checksumEntry['rowFingerprints'];
    if (primaryKeyColumns is List && primaryKeyColumns.isNotEmpty) {
      tablesWithPrimaryKeys++;
    } else {
      missingPrimaryKeyTables.add(entry.key.toString());
    }
    if (rowFingerprints is List && rowFingerprints.isNotEmpty) {
      tablesWithFingerprints++;
    }
  }

  return 'checksums=${entries.length} '
      'pkTables=$tablesWithPrimaryKeys '
      'fingerprintTables=$tablesWithFingerprints '
      'missingPk=${_formatIncomingConsistencyTableList(missingPrimaryKeyTables)} '
      'malformed=${_formatIncomingConsistencyTableList(malformedTables)}';
}

String? _sampleIncomingConsistencyPayload(dynamic rawChecksums) {
  if (rawChecksums is! Map || rawChecksums.isEmpty) {
    return null;
  }

  var sampleEntry = rawChecksums.entries.first;
  for (final entry in rawChecksums.entries) {
    final checksumEntry = _incomingConsistencyEntry(entry.value);
    final primaryKeyColumns = checksumEntry?['primaryKeyColumns'];
    if (primaryKeyColumns is List && primaryKeyColumns.isNotEmpty) {
      sampleEntry = entry;
      break;
    }
  }

  final checksumEntry = _incomingConsistencyEntry(sampleEntry.value);
  if (checksumEntry == null) {
    return '${sampleEntry.key}: rawType=${sampleEntry.value.runtimeType}';
  }
  return '${sampleEntry.key}: '
      '${_truncateIncomingConsistencyLog(jsonEncode(checksumEntry))}';
}

/// Manages WebSocket connections for a specific Central client.
/// A server can bind its own port, or attach to a shared port multiplexer when
/// several clients reuse the same listener port.
/// This mirrors the TPV's WebSocketManagementService and sync protocol.
class _ControlReplicaPreparation {
  final startedAt = DateTime.now();
  bool isComplete = false;
  Object? error;
}

class ClientSyncServer {
  static const swaggerDocsClientId = '99999';

  final String clientId;
  final int port;
  final String? defaultStoreId;
  final Set<String> publicPathAliases;
  final DatabaseProvider? clientDb;
  HttpServer? _httpServer;
  final Map<String, WebSocket> _connections = {};
  final Map<String, _DeviceConnection> _deviceConnections = {};
  final Map<String, ServerCryptoSession> _cryptoSessions = {};
  bool _isRunning = false;

  /// UUID generator for outbound message stamping.
  static const _uuid = Uuid();
  static const _pedidosQrStoreConnectionTimeout = Duration(seconds: 30);
  static const _pedidosQrStoreConnectionPollInterval =
      Duration(milliseconds: 250);
  static const _pedidosQrStoreResponseTimeout = Duration(seconds: 30);

  /// FIFO set of recently seen message IDs for deduplication.
  final LinkedHashSet<String> _recentMessageIds = LinkedHashSet<String>();
  static const int _maxDedupEntries = 5000;
  final Map<String, Completer<Map<String, dynamic>?>> _pendingRestoreBatchAcks =
      {};
  final Map<String, Completer<Map<String, dynamic>?>>
      _pendingPartialSyncBatchAcks = {};
  final Map<String, Completer<Map<String, dynamic>?>>
      _pendingPedidosQrHttpResponses = {};
  final Map<String, Completer<Map<String, dynamic>?>>
      _pendingRemoteTpvHttpResponses = {};
  final Map<String, String> _remoteTpvRequestDeviceIds = {};
  final Map<String, String> _activeRestoreRequestsByDevice = {};
  final Map<String, Completer<void>> _restoreSessionEndByDevice = {};
  final Map<String, RestoreLiveEventBuffer> _restoreLiveEvents = {};
  final Map<String, Future<void>> _restoreLiveEventDrains = {};
  final Set<String> _failingRestores = {};
  final Map<String, Future<bool>> _outboundSends = {};

  /// Timer for evicting stale connections that stop sending heartbeats.
  Timer? _staleConnectionTimer;

  /// Pending WebSocket tokens: token → {termId, expiresAt}
  final Map<String, _PendingWsToken> _pendingTokens = {};

  // Event streams for sync messages
  final _tableStateChanges = StreamController<Map<String, dynamic>>.broadcast();
  final _saleCreatedEvents = StreamController<Map<String, dynamic>>.broadcast();
  final _articleChangedEvents =
      StreamController<Map<String, dynamic>>.broadcast();
  final _orderChangeEvents = StreamController<Map<String, dynamic>>.broadcast();
  final _tableLockRequests = StreamController<Map<String, dynamic>>.broadcast();
  final _tableUnlockRequests =
      StreamController<Map<String, dynamic>>.broadcast();
  final _invoiceNumberRequests =
      StreamController<Map<String, dynamic>>.broadcast();
  final _tableStatesRequests =
      StreamController<Map<String, dynamic>>.broadcast();
  final _initialSyncRequests =
      StreamController<Map<String, dynamic>>.broadcast();
  final _dataSyncEvents = StreamController<Map<String, dynamic>>.broadcast();
  final _restoreRequestEvents =
      StreamController<Map<String, dynamic>>.broadcast();
  final _consistencyRequestEvents =
      StreamController<Map<String, dynamic>>.broadcast();
  final _migrationSyncEvents =
      StreamController<Map<String, dynamic>>.broadcast();
  final _centralOverwriteRequestEvents =
      StreamController<Map<String, dynamic>>.broadcast();
  final _centralOverwriteCompleteEvents =
      StreamController<Map<String, dynamic>>.broadcast();
  final _liveStateCaptureEvents =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get tableStateChanges =>
      _tableStateChanges.stream;
  Stream<Map<String, dynamic>> get saleCreatedEvents =>
      _saleCreatedEvents.stream;
  Stream<Map<String, dynamic>> get articleChangedEvents =>
      _articleChangedEvents.stream;
  Stream<Map<String, dynamic>> get orderChangeEvents =>
      _orderChangeEvents.stream;
  Stream<Map<String, dynamic>> get initialSyncRequests =>
      _initialSyncRequests.stream;
  Stream<Map<String, dynamic>> get dataSyncEvents => _dataSyncEvents.stream;
  Stream<Map<String, dynamic>> get restoreRequestEvents =>
      _restoreRequestEvents.stream;
  Stream<Map<String, dynamic>> get consistencyRequestEvents =>
      _consistencyRequestEvents.stream;
  Stream<Map<String, dynamic>> get migrationSyncEvents =>
      _migrationSyncEvents.stream;
  Stream<Map<String, dynamic>> get centralOverwriteRequestEvents =>
      _centralOverwriteRequestEvents.stream;
  Stream<Map<String, dynamic>> get centralOverwriteCompleteEvents =>
      _centralOverwriteCompleteEvents.stream;
  Stream<Map<String, dynamic>> get liveStateCaptureEvents =>
      _liveStateCaptureEvents.stream;

  bool get isRunning => _isRunning;
  int get connectedDevices => _deviceConnections.length;

  String? getDeviceStoreId(String deviceId) => _deviceStoreIds[deviceId];

  String? getDeviceKeyType(String deviceId) => _deviceKeyTypes[deviceId];

  bool isControlDevice(String deviceId) =>
      _deviceKeyTypes[deviceId] == 'aplicacion_control';

  bool isStoreServerDevice(String deviceId) =>
      _deviceKeyTypes[deviceId] == 'servidor_tienda';

  bool supportsTransferBatchAck(String deviceId) =>
      _deviceConnections[deviceId]?.supportsTransferBatchAck == true;

  bool isRestoreInProgress(String deviceId) =>
      _activeRestoreRequestsByDevice.containsKey(deviceId);

  String? currentRestoreRequestId(String deviceId) =>
      _activeRestoreRequestsByDevice[deviceId];

  bool isActiveRestoreSession(String deviceId, String requestId) =>
      _activeRestoreRequestsByDevice[deviceId] == requestId;

  void beginRestoreSession(
    String deviceId,
    String requestId, {
    bool supportsRestoreReadCut = false,
  }) {
    if (deviceId.isEmpty || requestId.isEmpty) {
      return;
    }
    final useReplay = isControlDevice(deviceId) && supportsRestoreReadCut;
    if (!useReplay && _restoreLiveEvents.containsKey(deviceId)) {
      throw StateError('Cannot downgrade an active read-cut restore session');
    }

    final previousRequestId = _activeRestoreRequestsByDevice[deviceId];
    if (previousRequestId != null && previousRequestId != requestId) {
      LoggingUtil.info(
        '[ClientSyncServer] Superseding restore session $previousRequestId '
        'with $requestId for device "$deviceId"',
      );
      _cancelPendingRestoreBatchAcks(
        deviceId: deviceId,
        requestId: previousRequestId,
      );
      _completeRestoreSessionWaiter(deviceId);
    }

    _activeRestoreRequestsByDevice[deviceId] = requestId;
    if (useReplay) {
      _restoreLiveEvents.putIfAbsent(deviceId, RestoreLiveEventBuffer.new);
    }
    _restoreSessionEndByDevice[deviceId] = Completer<void>();
  }

  Future<void> endRestoreSession(String deviceId, String requestId) async {
    if (!isActiveRestoreSession(deviceId, requestId)) return;
    final buffer = _restoreLiveEvents[deviceId];
    if (buffer == null) {
      _activeRestoreRequestsByDevice.remove(deviceId);
      _cancelPendingRestoreBatchAcks(deviceId: deviceId, requestId: requestId);
      _completeRestoreSessionWaiter(deviceId);
      return;
    }
    final connectionId = _deviceConnections[deviceId]?.connectionId;
    final previous = _restoreLiveEventDrains[deviceId] ?? Future<void>.value();
    final drain = previous.then((_) async {
      await buffer.drain(
        isCurrent: () =>
            isActiveRestoreSession(deviceId, requestId) &&
            identical(_restoreLiveEvents[deviceId], buffer) &&
            !_failingRestores.contains(deviceId),
        send: (message) async {
          if (connectionId == null ||
              !await _sendToDevice(
                connectionId,
                message,
                deviceId: deviceId,
              )) {
            throw StateError('Restore live-event replay could not be sent');
          }
        },
        onDrained: () {
          _activeRestoreRequestsByDevice.remove(deviceId);
          _restoreLiveEvents.remove(deviceId);
          _cancelPendingRestoreBatchAcks(
            deviceId: deviceId,
            requestId: requestId,
          );
          _completeRestoreSessionWaiter(deviceId);
        },
      );
    });
    final handled = drain.catchError((Object error) async {
      await _failRestoreLiveReplay(
        deviceId,
        connectionId,
        requestId,
        error,
      );
    });
    _restoreLiveEventDrains[deviceId] = handled;
    await handled;
    if (identical(_restoreLiveEventDrains[deviceId], handled)) {
      _restoreLiveEventDrains.remove(deviceId);
    }
  }

  int captureRestoreReplayCut(String deviceId, String requestId) {
    if (!isActiveRestoreSession(deviceId, requestId) ||
        _failingRestores.contains(deviceId) ||
        !_restoreLiveEvents.containsKey(deviceId)) {
      throw StateError(
          'Restore request $requestId has no active read-cut session');
    }
    return _restoreLiveEvents[deviceId]!.sequence;
  }

  void discardRestoreEventsCoveredBySnapshot(
    String deviceId,
    String requestId,
    CentralRestoreSnapshot snapshot,
  ) {
    captureRestoreReplayCut(deviceId, requestId);
    _restoreLiveEvents[deviceId]!.discardCovered(
      throughSequence: snapshot.replayCut,
      tables: snapshot.tables,
      includesTableSnapshots:
          snapshot.tables.containsAll(centralRestaurantGraphTables),
    );
  }

  Future<void> failRestoreSession(
    String deviceId,
    String requestId,
    Object error,
  ) async {
    if (!isActiveRestoreSession(deviceId, requestId)) return;
    if (isControlDevice(deviceId) && _restoreLiveEvents.containsKey(deviceId)) {
      await _failRestoreLiveReplay(
        deviceId,
        _deviceConnections[deviceId]?.connectionId,
        requestId,
        error,
      );
      return;
    }
    final connectionId = _deviceConnections[deviceId]?.connectionId;
    if (connectionId != null) {
      sendRestoreError(
        connectionId,
        requestId: requestId,
        error: error,
        deviceId: deviceId,
      );
    }
    await endRestoreSession(deviceId, requestId);
  }

  Future<void> _failRestoreLiveReplay(
    String deviceId,
    String? connectionId,
    String requestId,
    Object error,
  ) async {
    if (!isActiveRestoreSession(deviceId, requestId) ||
        !isControlDevice(deviceId) ||
        !_restoreLiveEvents.containsKey(deviceId) ||
        _deviceConnections[deviceId]?.connectionId != connectionId ||
        !_failingRestores.add(deviceId)) {
      return;
    }
    LoggingUtil.warning(
      '[ClientSyncServer] Restore $requestId requires reconnect: $error',
    );
    try {
      if (connectionId != null) {
        final socket = _connections[connectionId];
        await _sendToDevice(
          connectionId,
          {
            'type': 'restore_error',
            'requestId': requestId,
            'error': error.toString(),
            'requiresRestore': true,
          },
        );
        await socket?.close(
          WebSocketStatus.policyViolation,
          'Restore replay failed; reconnect and restore',
        );
      }
    } catch (closeError) {
      LoggingUtil.warning(
        '[ClientSyncServer] Failed closing restore connection: $closeError',
      );
    } finally {
      if (isActiveRestoreSession(deviceId, requestId) &&
          _deviceConnections[deviceId]?.connectionId == connectionId) {
        abortRestoreSessionsForDevice(deviceId);
      }
    }
  }

  void abortRestoreSessionsForDevice(String deviceId) {
    if (deviceId.isEmpty) {
      return;
    }
    _restoreLiveEvents.remove(deviceId);
    _failingRestores.remove(deviceId);

    final requestId = _activeRestoreRequestsByDevice.remove(deviceId);
    if (requestId != null) {
      _cancelPendingRestoreBatchAcks(deviceId: deviceId, requestId: requestId);
    }
    _completeRestoreSessionWaiter(deviceId);
  }

  void _completeRestoreSessionWaiter(String deviceId) {
    final completer = _restoreSessionEndByDevice.remove(deviceId);
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }

  void _cancelPendingRestoreBatchAcks({
    required String deviceId,
    required String requestId,
  }) {
    final keyPrefix = '$deviceId|$requestId|';
    final keysToRemove = _pendingRestoreBatchAcks.keys
        .where((key) => key.startsWith(keyPrefix))
        .toList(growable: false);
    for (final key in keysToRemove) {
      final completer = _pendingRestoreBatchAcks.remove(key);
      if (completer != null && !completer.isCompleted) {
        completer.complete(null);
      }
    }
  }

  List<String> getConnectedControlDeviceIdsForStore(String storeId) {
    return _deviceKeyTypes.entries
        .where(
          (entry) =>
              entry.value == 'aplicacion_control' &&
              _deviceStoreIds[entry.key] == storeId,
        )
        .map((entry) => entry.key)
        .toList();
  }

  /// Optional callback that checks if the client database is empty.
  /// When set and returns true, the server will send an `initial_sync_required`
  /// message to the newly connected device asking it to upload its data.
  /// Receives the deviceId (TERMId) and storeId so each store's DB can be checked.
  DatabaseEmptyChecker? isDatabaseEmpty;

  /// Optional callback to ensure a per-device/store database exists.
  /// Called before checking emptiness so the DB is created on first connect.
  /// The storeId from the authentication message is passed through.
  DeviceDatabaseEnsurer? ensureDeviceDatabase;

  /// Optional callback to obtain the master DB provider for REST API queries.
  /// When set, REST API routes under /api/v1/ become available.
  MasterDbGetter? getMasterDb;

  /// Optional callback invoked after a device authenticates successfully.
  /// Used by Central to prewarm control replicas before the first WebSocket sync.
  DeviceAuthenticatedCallback? onDeviceAuthenticated;

  /// Optional REST API key repository for per-key, per-resource authentication.
  /// When set, REST API requests are validated against RestApiKeys instead of
  /// the client's sync API key.
  RestApiKeyRepository? restApiKeyRepo;

  /// Connection API key repository for sync authentication.
  /// Validates TERMId + ApiKey + Port on connection.
  ConnectionApiKeyRepository? connectionApiKeyRepo;

  /// Optional callback used by Central to queue durable downstream fan-out for
  /// REST API writes after they are committed to the master DB.
  RestApiWriteFanoutHandler? onRestApiWrite;

  /// Resolves and revalidates the browser session, client grant, store grant,
  /// and effective permissions for a Remote TPV request.
  RemoteTpvAuthContextResolver? remoteTpvAuthContextResolver;

  RemoteTpvAuthService? remoteTpvAuthService;

  /// Whether articles are centrally managed for this client.
  /// When true, connected devices should block article CRUD operations.
  bool articlesManagedByCentral = false;

  /// Tracks the storeId reported by each device during the WebSocket session.
  final Map<String, String?> _deviceStoreIds = {};

  /// Tracks the authenticated connection key type for each device.
  final Map<String, String> _deviceKeyTypes = {};
  final _controlReplicaPreparations = <(String, String), _ControlReplicaPreparation>{};

  ClientSyncServer({
    required this.clientId,
    required this.port,
    this.defaultStoreId,
    Set<String>? publicPathAliases,
    this.clientDb,
    this.isDatabaseEmpty,
    this.ensureDeviceDatabase,
    this.getMasterDb,
    this.onDeviceAuthenticated,
    this.restApiKeyRepo,
    this.connectionApiKeyRepo,
    this.onRestApiWrite,
    this.remoteTpvAuthContextResolver,
    this.remoteTpvAuthService,
  }) : publicPathAliases = Set.unmodifiable(
          publicPathAliases ?? const <String>{},
        );

  /// Starts the HTTP/WebSocket server on the assigned port, or attaches this
  /// client server to an externally owned shared listener.
  Future<void> start({bool bindToPort = true}) async {
    if (_isRunning) return;

    if (bindToPort) {
      _httpServer = await HttpServer.bind('0.0.0.0', port);
    }
    _isRunning = true;
    print(
      bindToPort
          ? '[ClientSyncServer] Client "$clientId" listening on port $port'
          : '[ClientSyncServer] Client "$clientId" attached to shared port $port',
    );

    // Evict stale connections every 30 seconds
    _staleConnectionTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _evictStaleConnections(),
    );

    if (bindToPort) {
      _httpServer!.listen(handleRequest);
    }
  }

  Future<void> handleRequest(HttpRequest request) async {
    try {
      final remoteTpvRoute = _matchOwnPrefixedRemoteTpvRoute(
        request.uri.pathSegments,
      );
      final qrRoute = _matchOwnPrefixedPedidosQrRoute(
        request.uri.pathSegments,
      );
      final restRoute = _matchOwnPrefixedRestApiRoute(
        request.uri.pathSegments,
      );
      if (remoteTpvRoute != null) {
        await handleRemoteTpvRequest(
          request,
          forwardedPath: remoteTpvRoute.forwardedPath,
        );
      } else if (qrRoute != null) {
        await handlePedidosQrTunnelRequest(
          request,
          forwardedPath: qrRoute.forwardedPath,
          publicPrefix: qrRoute.publicPrefix,
        );
      } else if (restRoute != null) {
        await _handleRestApi(
          request,
          forwardedPath: restRoute.forwardedPath,
          publicPrefix: restRoute.publicPrefix,
        );
      } else if (request.uri.path == '/ws' &&
          WebSocketTransformer.isUpgradeRequest(request)) {
        await _handleWebSocketUpgrade(request);
      } else if (request.uri.path == '/api/Sync/authenticate' &&
          request.method == 'POST') {
        await _handleAuthentication(request);
      } else if (request.uri.path == '/api/control/stores' &&
          request.method == 'POST') {
        await _handleControlStoresRequest(request);
      } else if (request.uri.path.startsWith('/api/InitialSync/')) {
        await _handleInitialSyncApi(request);
      } else if (request.uri.path.startsWith('/api/Sync/')) {
        await _handleSyncApi(request);
      } else if (request.uri.path.startsWith('/api/v1/')) {
        await _handleRestApi(request);
      } else {
        request.response
          ..statusCode = HttpStatus.notFound
          ..write('Not Found')
          ..close();
      }
    } catch (e) {
      print('[ClientSyncServer] Error handling request: $e');
      try {
        request.response
          ..statusCode = HttpStatus.internalServerError
          ..write('Internal Server Error')
          ..close();
      } catch (_) {}
    }
  }

  _PrefixedRemoteTpvRoute? _matchOwnPrefixedRemoteTpvRoute(
    List<String> segments,
  ) {
    if (segments.length < 4 ||
        !_matchesPedidosQrClientPrefix(segments.first) ||
        segments[1] != 'api' ||
        segments[2] != 'remote-tpv' ||
        segments[3] != 'v1') {
      return null;
    }
    return _PrefixedRemoteTpvRoute(
      clientId: clientId,
      forwardedPath: _pedidosQrForwardedPath(segments.skip(1)),
    );
  }

  _PrefixedPedidosQrRoute? _matchOwnPrefixedPedidosQrRoute(
    List<String> segments,
  ) {
    if (segments.length < 2 || !_matchesPedidosQrClientPrefix(segments.first)) {
      return null;
    }
    final second = segments[1];
    if (second == 'pedidos-qr') {
      return _PrefixedPedidosQrRoute(
        clientId: clientId,
        forwardedPath: _pedidosQrForwardedPath(segments.skip(1)),
        publicPrefix: _pedidosQrPublicPrefix(segments.first),
      );
    }
    if (second == 'invoice-QR') {
      return _PrefixedPedidosQrRoute(
        clientId: clientId,
        forwardedPath: _pedidosQrForwardedPath(segments.skip(1)),
        publicPrefix: _pedidosQrPublicPrefix(segments.first),
      );
    }
    if (second == 'api' &&
        segments.length >= 3 &&
        segments[2] == 'pedidos-qr') {
      return _PrefixedPedidosQrRoute(
        clientId: clientId,
        forwardedPath: _pedidosQrForwardedPath(segments.skip(1)),
        publicPrefix: _pedidosQrPublicPrefix(segments.first),
      );
    }
    if (second == 'api' &&
        segments.length >= 3 &&
        segments[2] == 'invoice-qr') {
      return _PrefixedPedidosQrRoute(
        clientId: clientId,
        forwardedPath: _pedidosQrForwardedPath(segments.skip(1)),
        publicPrefix: _pedidosQrPublicPrefix(segments.first),
      );
    }
    return null;
  }

  _PrefixedRestApiRoute? _matchOwnPrefixedRestApiRoute(
    List<String> segments,
  ) {
    if (segments.length < 4 ||
        !_matchesPedidosQrClientPrefix(segments.first) ||
        segments[1] != 'api' ||
        segments[2] != 'v1') {
      return null;
    }
    return _PrefixedRestApiRoute(
      clientId: clientId,
      forwardedPath: _pedidosQrForwardedPath(segments.skip(1)),
      publicPrefix: _pedidosQrPublicPrefix(segments.first),
    );
  }

  bool _matchesPedidosQrClientPrefix(String segment) {
    final normalizedSegment = _normalizePedidosQrPathSegment(segment);
    if (normalizedSegment == clientId) return true;
    return publicPathAliases.any(
      (alias) => _normalizePedidosQrPathSegment(alias) == normalizedSegment,
    );
  }

  /// Generates a short-lived WebSocket token after successful HTTP auth.
  /// Stores the matched API key hash so the WS handshake can verify identity.
  String _generateWsToken(String termId, String apiKeyHash) {
    // Clean expired tokens
    final now = DateTime.now();
    _pendingTokens.removeWhere((_, v) => now.isAfter(v.expiresAt));

    final rng = Random.secure();
    final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    final token = base64Url.encode(bytes);
    _pendingTokens[token] = _PendingWsToken(
      termId: termId,
      apiKeyHash: apiKeyHash,
      expiresAt: now.add(const Duration(seconds: 30)),
    );
    return token;
  }

  /// Validates a wsToken and returns the pending token data, or null.
  _PendingWsToken? _validateWsToken(String token) {
    final pending = _pendingTokens.remove(token);
    if (pending == null) return null;
    if (DateTime.now().isAfter(pending.expiresAt)) return null;
    return pending;
  }

  bool _hasPendingWsToken(String token) {
    final pending = _pendingTokens[token];
    if (pending == null) return false;
    if (DateTime.now().isAfter(pending.expiresAt)) {
      _pendingTokens.remove(token);
      return false;
    }
    return true;
  }

  /// Handles WebSocket upgrade requests
  Future<void> _handleWebSocketUpgrade(HttpRequest request) async {
    final deviceId = request.uri.queryParameters['deviceId'] ?? 'unknown';
    final wsToken = request.uri.queryParameters['token'];

    // Validate the wsToken issued during HTTP authentication
    if (wsToken == null || wsToken.isEmpty) {
      print(
          '[ClientSyncServer] WS upgrade rejected for "$deviceId": missing token');
      request.response
        ..statusCode = HttpStatus.unauthorized
        ..write('Missing authentication token')
        ..close();
      return;
    }
    final tokenData = _validateWsToken(wsToken);
    if (tokenData == null) {
      print(
          '[ClientSyncServer] WS upgrade rejected for "$deviceId": invalid/expired token');
      request.response
        ..statusCode = HttpStatus.forbidden
        ..write('Invalid or expired token')
        ..close();
      return;
    }
    // Optionally verify deviceId matches the token's termId
    if (tokenData.termId != deviceId) {
      print(
          '[ClientSyncServer] WS token termId mismatch: token="${tokenData.termId}" deviceId="$deviceId"');
    }

    final ws = await WebSocketTransformer.upgrade(request);
    final connectionId = '${DateTime.now().millisecondsSinceEpoch}_$deviceId';

    // Convert to broadcast stream so handshake and listener can both subscribe
    final wsBroadcast = ws.asBroadcastStream();

    // Perform encryption handshake before any other communication
    // Pass the expected apiKey hash so the handshake verifies client identity
    ServerCryptoSession cryptoSession;
    try {
      LoggingUtil.info(
        '[ClientSyncServer] Starting encryption handshake with "$deviceId"',
      );
      cryptoSession = await ServerCryptoSession.handshake(
        ws,
        messageStream: wsBroadcast,
        expectedApiKeyHash: tokenData.apiKeyHash,
      );
      _cryptoSessions[connectionId] = cryptoSession;
      LoggingUtil.info(
        '[ClientSyncServer] Encryption handshake completed with "$deviceId"',
      );
    } catch (e) {
      LoggingUtil.error(
        '[ClientSyncServer] Encryption handshake failed for "$deviceId": $e',
      );
      await ws.close();
      return;
    }

    final previousConnectionId = _deviceConnections[deviceId]?.connectionId;
    if (previousConnectionId != null && previousConnectionId != connectionId) {
      abortRestoreSessionsForDevice(deviceId);
      print(
        '[ClientSyncServer] Replacing prior connection '
        '"$previousConnectionId" for device "$deviceId"',
      );
      try {
        _connections[previousConnectionId]?.close();
      } catch (_) {}
      _connections.remove(previousConnectionId);
      _cryptoSessions[previousConnectionId]?.close();
      _cryptoSessions.remove(previousConnectionId);
    }

    _connections[connectionId] = ws;
    _deviceConnections[deviceId] = _DeviceConnection(
      connectionId: connectionId,
      deviceId: deviceId,
      connectedAt: DateTime.now(),
      wireFormat: WireProtocol.v1Json,
      supportsTransferBatchAck: false,
    );

    print(
        '[ClientSyncServer] Device "$deviceId" connected to client "$clientId" (encrypted)');

    wsBroadcast.listen(
      (data) => _handleMessage(connectionId, deviceId, data),
      onDone: () => _handleDisconnect(connectionId, deviceId),
      onError: (e) {
        print('[ClientSyncServer] WebSocket error for $deviceId: $e');
        _handleDisconnect(connectionId, deviceId);
      },
    );

    // Check if the client database is empty and request initial data upload
    _checkAndRequestInitialSync(connectionId, deviceId);

    // Send current central config to the newly connected device
    _sendCentralConfig(connectionId);
  }

  /// Checks if the per-device/store database is empty and, if so, sends an
  /// `initial_sync_required` message to the connected device so it uploads
  /// its full dataset.
  Future<void> _checkAndRequestInitialSync(
      String connectionId, String deviceId) async {
    final storeId = _deviceStoreIds[deviceId];
    final keyType = _deviceKeyTypes[deviceId];

    if (keyType == 'aplicacion_control') {
      print(
          '[ClientSyncServer] Skipping initial sync request for control device "$deviceId"');
      return;
    }

    // Ensure the per-store database exists (creates on first connect)
    if (ensureDeviceDatabase != null) {
      try {
        await ensureDeviceDatabase!(deviceId, storeId: storeId);
      } catch (e) {
        print(
            '[ClientSyncServer] Error ensuring device DB for "$deviceId" store "$storeId": $e');
      }
    }

    if (isDatabaseEmpty == null) return;

    try {
      final empty = await isDatabaseEmpty!(deviceId, storeId: storeId);
      if (empty) {
        print(
            '[ClientSyncServer] Database for "$clientId" is empty — requesting initial sync from device "$deviceId"');
        _sendToDevice(connectionId, {
          'type': 'initial_sync_required',
          'clientId': clientId,
          'message': 'Central database is empty. Please upload your data.',
          'tables': kCentralSyncTableOrder,
          'timestamp': DateTime.now().toIso8601String(),
        });
      } else {
        print(
            '[ClientSyncServer] Database for "$clientId" already has data — no initial sync needed');
      }
    } catch (e) {
      print('[ClientSyncServer] Error checking database empty state: $e');
    }
  }

  /// Sends the current central configuration flags to a connected device.
  void _sendCentralConfig(String connectionId) {
    _sendToDevice(connectionId, {
      'type': 'SystemEvent',
      'eventType': 'config_update',
      'data': {
        'configType': 'articles_managed_by_central',
        'articlesManagedByCentral': articlesManagedByCentral,
      },
    });
  }

  /// Handles incoming WebSocket messages (mirrors TPV protocol)
  void _handleMessage(
      String connectionId, String deviceId, dynamic data) async {
    try {
      // Decrypt the incoming binary message
      final cryptoSession = _cryptoSessions[connectionId];
      if (cryptoSession == null) {
        print(
            '[ClientSyncServer] No crypto session for $connectionId — dropping message');
        return;
      }
      final decrypted =
          await cryptoSession.decrypt(Uint8List.fromList(data as List<int>));

      // Decompress (gzip auto-detected by magic bytes)
      final decompressed = WireCompression.decompressBytes(decrypted);

      // Decode based on negotiated wire format
      final deviceConn = _deviceConnections[deviceId];
      final wireFormat = deviceConn?.wireFormat ?? WireProtocol.v1Json;
      Map<String, dynamic> message;

      if (wireFormat == WireProtocol.v2Protobuf) {
        // Try protobuf first; fall back to JSON (e.g. wire_format_upgrade is always JSON)
        try {
          message = WireSerializer.decode(decompressed);
        } catch (_) {
          message =
              jsonDecode(utf8.decode(decompressed)) as Map<String, dynamic>;
        }
      } else {
        message = jsonDecode(utf8.decode(decompressed)) as Map<String, dynamic>;
      }

      var type = message['type'] as String?;
      Map<String, dynamic> effectiveMessage = message;
      if (type == 'SystemEvent') {
        final eventType = message['eventType']?.toString();
        final eventData = message['data'];
        if (eventType != null) {
          type = eventType;
          if (eventData is Map<String, dynamic>) {
            effectiveMessage = eventData;
          } else if (eventData is Map) {
            effectiveMessage = Map<String, dynamic>.from(eventData);
          }
        }
      }

      // Update heartbeat timestamp on every message
      if (deviceConn != null) {
        deviceConn.lastHeartbeat = DateTime.now();
      }

      // ── Transport deduplication ──
      final msgId = message['messageId']?.toString() ??
          effectiveMessage['messageId']?.toString();
      final requestId = effectiveMessage['requestId']?.toString();
      if (msgId != null &&
          msgId.isNotEmpty &&
          shouldApplyTransportMessageDeduplication(
            messageType: type ?? '',
            requestId: requestId,
            hasDurableSnapshotCursor: type == 'table_state_changed' &&
                CentralTableSnapshotCursor.fromMessage(
                      0,
                      effectiveMessage,
                    ) !=
                    null,
          )) {
        final dedupeKey = incomingMessageDeduplicationKey(
          deviceId: deviceId,
          messageType: type ?? '',
          messageId: msgId,
        );
        if (_recentMessageIds.contains(dedupeKey)) {
          print(
              '[ClientSyncServer] Duplicate message $msgId from $deviceId — skipping');
          return;
        }
        _recentMessageIds.add(dedupeKey);
        if (_recentMessageIds.length > _maxDedupEntries) {
          _recentMessageIds.remove(_recentMessageIds.first);
        }
      }

      // Authentication owns the device-to-store binding. Message payloads may
      // claim a source store, but must never silently move an authenticated
      // connection to another store.
      final msgStoreId = _extractStoreIdFromMessage(effectiveMessage);
      final boundStoreId = _deviceStoreIds[deviceId];

      switch (type) {
        case 'ping':
          _sendToDevice(connectionId, {'type': 'pong'});
          break;

        case 'Heartbeat':
          _sendToDevice(connectionId, {'type': 'HeartbeatAck'});
          break;

        case 'wire_format_upgrade':
          // Client requests switching to protobuf wire format
          final rawCapabilities = effectiveMessage['capabilities'];
          final supportsTransferBatchAck =
              effectiveMessage['supportsTransferBatchAck'] == true ||
                  (rawCapabilities is Map &&
                      rawCapabilities['transferBatchAck'] == true);
          final requestedVersion =
              effectiveMessage['version'] as int? ?? WireProtocol.v1Json;
          final negotiatedVersion = requestedVersion <= WireProtocol.current
              ? requestedVersion
              : WireProtocol.v1Json;
          if (deviceConn != null) {
            deviceConn.wireFormat = negotiatedVersion;
            deviceConn.supportsTransferBatchAck = supportsTransferBatchAck;
          }
          print(
              '[ClientSyncServer] Wire format upgrade for $deviceId: v$negotiatedVersion');
          // Respond with ack in JSON (upgrade not yet in effect for this response)
          final ws = _connections[connectionId];
          if (ws != null) {
            final ackJson = jsonEncode({
              'type': 'wire_format_ack',
              'version': negotiatedVersion,
              'supportsTransferBatchAck': true,
            });
            final ackBytes = Uint8List.fromList(utf8.encode(ackJson));
            final encrypted = await cryptoSession.encrypt(ackBytes);
            ws.add(encrypted);
          }
          break;

        case 'live_state_capture_capabilities':
        case 'live_state_capture_begin':
        case 'live_state_capture_chunk':
        case 'live_state_capture_commit':
          if (!isStoreServerDevice(deviceId) ||
              boundStoreId == null ||
              boundStoreId.isEmpty ||
              const ['sourceSTOREId', 'sourceStoreId', 'storeId'].any((key) =>
                  effectiveMessage[key] != null &&
                  effectiveMessage[key].toString() != boundStoreId)) {
            await _sendToDevice(connectionId, {
              'type': 'live_state_capture_error',
              for (final key in const [
                'requestId',
                'sourceDatabaseId',
                'captureRevision',
                'previousRevision',
                'payloadHash'
              ])
                if (effectiveMessage.containsKey(key))
                  key: effectiveMessage[key],
              'code': 'unauthorized_source',
              'retryable': false,
              'requiresRebootstrap': false,
            });
            break;
          }
          if (type == 'live_state_capture_capabilities') {
            final requestId = effectiveMessage['requestId'];
            if (requestId is! String ||
                requestId.isEmpty ||
                requestId.trim() != requestId ||
                requestId.length > 128) {
              await _sendToDevice(
                  connectionId,
                  {
                    'type': 'live_state_capture_error',
                    if (requestId is String) 'requestId': requestId,
                    'code': 'invalid_capability_request',
                    'retryable': false,
                    'requiresRebootstrap': false,
                  },
                  deviceId: deviceId);
              break;
            }
            await _sendToDevice(
                connectionId,
                {
                  'type': 'live_state_capture_capabilities_ack',
                  'requestId': requestId,
                  'protocolVersion': 1,
                  'supported': true,
                  'storeId': boundStoreId,
                  'resetRequestType': 'central_overwrite_request',
                  'resetRequiresNewSourceDatabaseId': true,
                },
                deviceId: deviceId);
            break;
          }
          final capture = Map<String, dynamic>.from(effectiveMessage)
            ..removeWhere((key, _) => key.startsWith('_'));
          _liveStateCaptureEvents.add({
            ...capture,
            'type': type,
            '_deviceId': deviceId,
            '_connectionId': connectionId,
            '_boundStoreId': boundStoreId,
          });
          break;

        case 'table_state_changed':
          _tableStateChanges.add({
            ...bindAuthenticatedTableSnapshot(
              data: Map<String, dynamic>.from(effectiveMessage),
              deviceId: deviceId,
              boundStoreId: boundStoreId,
              keyType: _deviceKeyTypes[deviceId],
            ),
            '_connectionId': connectionId,
          });
          break;

        case 'lock_table':
          _tableLockRequests.add(message);
          break;

        case 'unlock_table':
          _tableUnlockRequests.add(message);
          break;

        case 'sale_created':
          _saleCreatedEvents.add(effectiveMessage);
          _emitLegacySaleCreatedAsDataSync(
            connectionId,
            deviceId,
            effectiveMessage,
          );
          break;

        case 'article_changed':
          // Legacy notification only. Durable article persistence and fan-out
          // are handled exclusively by the generic Articles data_sync path.
          _articleChangedEvents.add(effectiveMessage);
          _forwardToOtherDevices(
              deviceId,
              {
                'type': 'SystemEvent',
                'eventType': 'article_changed',
                'data': effectiveMessage,
              },
              targetStoreId: boundStoreId ?? msgStoreId);
          break;

        case 'request_invoice_number':
          _invoiceNumberRequests
              .add({...effectiveMessage, '_connectionId': connectionId});
          break;

        case 'order_change':
          _orderChangeEvents.add(effectiveMessage);
          _forwardToOtherDevices(
              deviceId,
              {
                'type': 'SystemEvent',
                'eventType': 'order_changed',
                'data': effectiveMessage,
              },
              targetStoreId: msgStoreId);
          break;

        case 'request_all_table_states':
          _tableStatesRequests
              .add({...effectiveMessage, '_connectionId': connectionId});
          break;

        case 'initial_sync_upload':
          // First-time client uploading all data to central
          _initialSyncRequests.add({
            ...effectiveMessage,
            '_connectionId': connectionId,
            '_deviceId': deviceId
          });
          break;

        case 'central_overwrite_request':
          _centralOverwriteRequestEvents.add({
            ...effectiveMessage,
            '_connectionId': connectionId,
            '_deviceId': deviceId,
          });
          break;

        case 'central_overwrite_complete':
          _centralOverwriteCompleteEvents.add({
            ...effectiveMessage,
            '_connectionId': connectionId,
            '_deviceId': deviceId,
          });
          break;

        case 'data_sync':
          // Ongoing ChangeLog-based data sync from TPV
          _dataSyncEvents.add({
            ...effectiveMessage,
            if (msgStoreId != null) '_claimedSourceSTOREId': msgStoreId,
            if (boundStoreId != null) '_boundStoreId': boundStoreId,
            if (msgId != null) '_messageId': msgId,
            '_connectionId': connectionId,
            '_deviceId': deviceId
          });
          break;

        case 'restore_request':
          // TPV requesting a full database restore from Central
          final rawCapabilities = effectiveMessage['capabilities'];
          final supportsTransferBatchAck =
              effectiveMessage['supportsTransferBatchAck'] == true ||
                  (rawCapabilities is Map &&
                      rawCapabilities['transferBatchAck'] == true);
          if (deviceConn != null) {
            deviceConn.supportsTransferBatchAck = supportsTransferBatchAck;
          }
          LoggingUtil.info(
            '[ClientSyncServer] Restore request from device $deviceId '
            '(batchAck=${supportsTransferBatchAck ? 'enabled' : 'disabled'})',
          );
          _restoreRequestEvents.add({
            ...effectiveMessage,
            '_connectionId': connectionId,
            '_deviceId': deviceId
          });
          break;

        case 'restore_batch_ack':
          _completePendingRestoreBatchAck(deviceId, effectiveMessage);
          break;

        case 'consistency_request':
          // TPV requesting a consistency check against Central
          final checksumSummary = _summarizeIncomingConsistencyPayload(
              effectiveMessage['checksums']);
          final clientBuildMarker = effectiveMessage['clientBuildMarker'];
          final clientChecksumDiagnostics =
              effectiveMessage['clientChecksumDiagnostics'];
          LoggingUtil.info(
            '[ClientSyncServer] Consistency request from device $deviceId '
            'outerKeys=${message.keys.toList()} '
            'effectiveKeys=${effectiveMessage.keys.toList()} '
            'buildMarker=${clientBuildMarker ?? '<none>'} '
            'clientDiagnostics=${clientChecksumDiagnostics == null ? '<none>' : _truncateIncomingConsistencyLog(jsonEncode(clientChecksumDiagnostics))} '
            '$checksumSummary',
          );
          final checksumSample =
              _sampleIncomingConsistencyPayload(effectiveMessage['checksums']);
          if (checksumSample != null) {
            LoggingUtil.info(
              '[ClientSyncServer] Consistency request sample from $deviceId: '
              '$checksumSample',
            );
          }
          _consistencyRequestEvents.add({
            ...effectiveMessage,
            '_connectionId': connectionId,
            '_deviceId': deviceId
          });
          break;

        case 'partial_sync_batch_ack':
          _completePendingPartialSyncBatchAck(deviceId, effectiveMessage);
          break;

        case 'pedidos_qr_http_response':
          _completePendingPedidosQrHttpResponse(effectiveMessage);
          break;

        case 'remote_tpv_http_response':
          _completePendingRemoteTpvHttpResponse(
            effectiveMessage,
            deviceId: deviceId,
          );
          break;

        case 'migration_sync':
          // TPV sending its MSSQL migrations for Central to apply any missing ones
          print('[ClientSyncServer] Migration sync from device $deviceId');
          _migrationSyncEvents.add({
            ...effectiveMessage,
            '_connectionId': connectionId,
            '_deviceId': deviceId
          });
          break;

        default:
          print(
              '[ClientSyncServer] Unknown message type: $type from $deviceId');
      }
    } catch (e) {
      print('[ClientSyncServer] Error parsing message from $deviceId: $e');
    }
  }

  void _emitLegacySaleCreatedAsDataSync(
    String connectionId,
    String deviceId,
    Map<String, dynamic> message,
  ) {
    final tablePayloads = <String, List<Map<String, dynamic>>>{};

    void collect(String tableName, dynamic rawRecords) {
      if (rawRecords is! List) {
        return;
      }

      for (final rawRecord in rawRecords) {
        if (rawRecord is! Map<String, dynamic>) {
          continue;
        }

        final recordId = rawRecord['ID'];
        if (recordId == null) {
          continue;
        }

        tablePayloads.putIfAbsent(tableName, () => []);
        tablePayloads[tableName]!.add({
          'recordId': recordId,
          'changeType': 1,
          'changeData': jsonEncode(_jsonSafeMessage(rawRecord)),
        });
      }
    }

    collect('Sales', message['sales']);

    const invoiceTables = {
      'invoiceRecords': 'Invoices',
      'invoiceItems': 'InvoiceItems',
      'invoiceItemModifiers': 'InvoiceItemModifiers',
      'invoiceTaxes': 'InvoiceTaxes',
      'invoicePayments': 'InvoicePayments',
      'invoiceRelations': 'InvoiceRelations',
      'paymentRequests': 'PaymentRequest',
      'paymentResults': 'PaymentResult',
      'refundRequests': 'RefundRequest',
      'refundResults': 'RefundResult',
    };

    for (final entry in invoiceTables.entries) {
      collect(entry.value, message[entry.key]);
    }

    for (final entry in tablePayloads.entries) {
      _dataSyncEvents.add({
        'type': 'data_sync',
        'tableName': entry.key,
        'changes': entry.value,
        'sourceTERMId': message['sourceTERMId'],
        'sourceSTOREId': message['sourceSTOREId'],
        '_connectionId': connectionId,
        '_deviceId': deviceId,
      });
    }
  }

  /// Authentication endpoint — validates apiKey + termId against RestApiKeys
  /// and issues a short-lived wsToken.
  Future<void> _handleAuthentication(HttpRequest request) async {
    try {
      final body = await utf8.decoder.bind(request).join();
      final data = jsonDecode(body) as Map<String, dynamic>;
      await _handleAuthenticationData(request, data);
    } catch (e) {
      request.response
        ..statusCode = HttpStatus.badRequest
        ..write('Bad Request')
        ..close();
    }
  }

  Future<void> _handleAuthenticationData(
    HttpRequest request,
    Map<String, dynamic> data,
  ) async {
    try {
      final incomingApiKey = data['apiKey'] as String?;
      final termId = data['termId'] as String?;
      final storeId = data['storeId'] as String?;

      if (incomingApiKey == null || termId == null) {
        request.response
          ..statusCode = HttpStatus.unauthorized
          ..headers.contentType = ContentType.json
          ..write(
              jsonEncode({'success': false, 'message': 'Missing credentials'}))
          ..close();
        return;
      }

      // Validate the API key + TERMId against ConnectionApiKeys for this client
      if (connectionApiKeyRepo == null) {
        print(
            '[ClientSyncServer] No ConnectionApiKeyRepo configured — rejecting');
        request.response
          ..statusCode = HttpStatus.forbidden
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(
              {'success': false, 'message': 'Connection keys not configured'}))
          ..close();
        return;
      }

      final matchedKey = await connectionApiKeyRepo!.getByKeyAndTermId(
        incomingApiKey,
        termId,
        clientId: clientId,
      );
      if (matchedKey == null ||
          !matchedKey.isActive ||
          matchedKey.clientId != clientId) {
        print('[ClientSyncServer] Authentication rejected for "$termId": '
            'no matching active connection key for this client (port $port)');
        request.response
          ..statusCode = HttpStatus.forbidden
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(
              {'success': false, 'message': 'Invalid API key or TERMId'}))
          ..close();
        return;
      }

      final incomingStoreId = storeId ?? '';
      final isControlKey = matchedKey.keyType == 'aplicacion_control';
      final hasBoundStore = matchedKey.storeId.isNotEmpty;
      final invalidStore = incomingStoreId.isEmpty ||
          (hasBoundStore && matchedKey.storeId != incomingStoreId);
      if (invalidStore) {
        print('[ClientSyncServer] Authentication rejected for "$termId": '
            'STOREId mismatch (expected "${matchedKey.storeId}", got "$incomingStoreId")');
        request.response
          ..statusCode = HttpStatus.forbidden
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'success': false, 'message': 'Invalid STOREId'}))
          ..close();
        return;
      }

      if (isControlKey && !hasBoundStore) {
        final clientKeys = await connectionApiKeyRepo!.getByClientId(clientId);
        final isKnownStore = clientKeys.any(
          (key) =>
              key.isActive &&
              key.keyType == 'servidor_tienda' &&
              key.storeId == incomingStoreId,
        );
        if (!isKnownStore) {
          print('[ClientSyncServer] Authentication rejected for "$termId": '
              'unknown control store "$incomingStoreId"');
          request.response
            ..statusCode = HttpStatus.forbidden
            ..headers.contentType = ContentType.json
            ..write(
                jsonEncode({'success': false, 'message': 'Unknown STOREId'}))
            ..close();
          return;
        }
      }

      if (!isControlKey && matchedKey.storeId != incomingStoreId) {
        print('[ClientSyncServer] Authentication rejected for "$termId": '
            'STOREId mismatch (expected "${matchedKey.storeId}", got "$incomingStoreId")');
        request.response
          ..statusCode = HttpStatus.forbidden
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'success': false, 'message': 'Invalid STOREId'}))
          ..close();
        return;
      }

      // Track the storeId for this terminal
      if (storeId != null && storeId.isNotEmpty) {
        _deviceStoreIds[termId] = storeId;
      }
      _deviceKeyTypes[termId] = matchedKey.keyType;

      if (onDeviceAuthenticated != null) {
        try {
          if (isControlKey && data['supportsReplicaPreparationPolling'] == true) {
            _controlReplicaPreparations.removeWhere((scope, preparation) =>
                preparation.isComplete &&
                DateTime.now().difference(preparation.startedAt) > const Duration(minutes: 10));
            final scope = (termId, incomingStoreId);
            final preparation = _controlReplicaPreparations.putIfAbsent(scope, () {
              final pending = _ControlReplicaPreparation();
              unawaited(Future<void>.sync(() => onDeviceAuthenticated!(
                termId,
                storeId: storeId,
                keyType: matchedKey.keyType,
              )).then((_) {
                pending.isComplete = true;
              }, onError: (Object error, StackTrace stackTrace) {
                pending.error = error;
                pending.isComplete = true;
                print('[ClientSyncServer] Control replica preparation failed for '
                  '"$termId" store "$storeId": $error\n$stackTrace');
              }));
              return pending;
            });
            if (!preparation.isComplete) {
              request.response
                ..statusCode = HttpStatus.accepted
                ..headers.contentType = ContentType.json
                ..headers.set(HttpHeaders.retryAfterHeader, '2')
                ..write(jsonEncode({
                  'success': false,
                  'replicaPreparationPending': true,
                  'retryAfterSeconds': 2,
                }))
                ..close();
              return;
            }
            _controlReplicaPreparations.remove(scope);
            if (preparation.error != null) throw preparation.error!;
          } else {
            await onDeviceAuthenticated!(
              termId,
              storeId: storeId,
              keyType: matchedKey.keyType,
            );
          }
        } catch (e) {
          print('[ClientSyncServer] Post-auth device setup failed for '
              '"$termId" store "$storeId": $e');
          if (matchedKey.keyType == 'aplicacion_control') {
            request.response
              ..statusCode = HttpStatus.serviceUnavailable
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({
                'success': false,
                'message': 'Could not prepare the Control replica. Please retry.',
              }))
              ..close();
            return;
          }
        }
      }

      if (matchedKey.id != null) {
        unawaited(connectionApiKeyRepo!.touchLastUsed(matchedKey.id!));
      }

      // Compute the API key hash for the encryption handshake
      final apiKeyHash = sha256.convert(utf8.encode(incomingApiKey)).toString();

      // Issue a short-lived token for the WebSocket upgrade (30 seconds)
      final wsToken = _generateWsToken(termId, apiKeyHash);

      print(
          '[ClientSyncServer] Authentication successful for "$termId" — wsToken issued');
      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'success': true,
          'message': 'Authenticated',
          'wsToken': wsToken,
        }))
        ..close();
    } catch (e) {
      request.response
        ..statusCode = HttpStatus.badRequest
        ..write('Bad Request')
        ..close();
    }
  }

  Future<void> _handleControlStoresRequest(HttpRequest request) async {
    try {
      if (connectionApiKeyRepo == null) {
        request.response
          ..statusCode = HttpStatus.forbidden
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'success': false,
            'message': 'Connection keys not configured',
          }))
          ..close();
        return;
      }

      final body = await utf8.decoder.bind(request).join();
      final data = body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(body) as Map<String, dynamic>;
      await _handleControlStoresData(request, data);
    } catch (e, stackTrace) {
      print('[ClientSyncServer] Error listing control stores request: $e');
      print(stackTrace);
      request.response
        ..statusCode = HttpStatus.internalServerError
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'success': false,
          'message': 'Failed to load stores',
        }))
        ..close();
    }
  }

  Future<void> _handleControlStoresData(
    HttpRequest request,
    Map<String, dynamic> data,
  ) async {
    try {
      if (connectionApiKeyRepo == null) {
        request.response
          ..statusCode = HttpStatus.forbidden
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'success': false,
            'message': 'Connection keys not configured',
          }))
          ..close();
        return;
      }

      final incomingApiKey = data['apiKey'] as String?;
      final termId = data['termId'] as String?;

      if (incomingApiKey == null ||
          incomingApiKey.isEmpty ||
          termId == null ||
          termId.isEmpty) {
        request.response
          ..statusCode = HttpStatus.badRequest
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'success': false,
            'message': 'Missing credentials',
          }))
          ..close();
        return;
      }

      final matchedKey = await connectionApiKeyRepo!.getByKeyAndTermId(
        incomingApiKey,
        termId,
        clientId: clientId,
      );
      if (matchedKey == null ||
          !matchedKey.isActive ||
          matchedKey.clientId != clientId ||
          matchedKey.keyType != 'aplicacion_control') {
        request.response
          ..statusCode = HttpStatus.forbidden
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'success': false,
            'message': 'Invalid control credentials',
          }))
          ..close();
        return;
      }

      final storeEntries = <String, Map<String, dynamic>>{};
      final allowedStoreId = matchedKey.storeId.trim();
      if (allowedStoreId.isNotEmpty) {
        MapEntry<String, String?>? connectedServerEntry;
        for (final entry in _deviceStoreIds.entries) {
          if (entry.value == allowedStoreId &&
              _deviceKeyTypes[entry.key] == 'servidor_tienda') {
            connectedServerEntry = entry;
            break;
          }
        }
        storeEntries['$allowedStoreId|${connectedServerEntry?.key ?? ''}'] = {
          'storeId': allowedStoreId,
          'termId': connectedServerEntry?.key ?? '',
          'isConnected': connectedServerEntry != null,
        };
      } else {
        final keys = await connectionApiKeyRepo!.getByClientId(clientId);
        for (final key in keys) {
          if (!key.isActive || key.keyType != 'servidor_tienda') {
            continue;
          }
          if (key.storeId.isEmpty) {
            continue;
          }

          final uniqueId = '${key.storeId}|${key.termId}';
          storeEntries[uniqueId] = {
            'storeId': key.storeId,
            'termId': key.termId,
            'isConnected': _deviceStoreIds.entries.any(
              (entry) =>
                  entry.value == key.storeId &&
                  _deviceKeyTypes[entry.key] == 'servidor_tienda',
            ),
          };
        }
      }

      final stores = storeEntries.values.toList()
        ..sort((a, b) {
          final storeCompare =
              (a['storeId'] as String).compareTo(b['storeId'] as String);
          if (storeCompare != 0) {
            return storeCompare;
          }
          return (a['termId'] as String).compareTo(b['termId'] as String);
        });

      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'success': true,
          'stores': stores,
        }))
        ..close();

      if (matchedKey.id != null) {
        unawaited(connectionApiKeyRepo!.touchLastUsed(matchedKey.id!));
      }
    } catch (e, stackTrace) {
      print('[ClientSyncServer] Error listing control stores data: $e');
      print(stackTrace);
      request.response
        ..statusCode = HttpStatus.internalServerError
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'success': false,
          'message': 'Failed to load stores',
        }))
        ..close();
    }
  }

  /// Handles initial data sync API requests (serves data to connecting TPVs in mode 2)
  Future<void> _handleInitialSyncApi(HttpRequest request) async {
    final path = request.uri.path;
    final requestId = DateTime.now().microsecondsSinceEpoch.toString();
    final isArticlesRequest = path.endsWith('/articles');

    try {
      if (path.endsWith('/reference-data')) {
        // Return reference data (taxes, categories, allergens, modifiers)
        final referenceData = await _getReferenceData();
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(referenceData))
          ..close();
      } else if (path.endsWith('/articles')) {
        // Return articles with pagination
        final offset =
            int.tryParse(request.uri.queryParameters['offset'] ?? '0') ?? 0;
        final limit =
            int.tryParse(request.uri.queryParameters['limit'] ?? '1000') ??
                1000;
        LoggingUtil.info(
          '[Remote Articles][$requestId] GET start path=$path offset=$offset limit=$limit',
        );
        final startedAt = DateTime.now();
        final articles = await _getArticles(
          offset,
          limit,
          requestId: requestId,
        );
        LoggingUtil.info(
          '[Remote Articles][$requestId] GET data ready rows=${(articles['articles'] as List<dynamic>?)?.length ?? 0} '
          'total=${articles['totalCount']} durationMs=${DateTime.now().difference(startedAt).inMilliseconds}',
        );
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(articles))
          ..close();
      } else {
        request.response
          ..statusCode = HttpStatus.notFound
          ..write('Not Found')
          ..close();
      }
    } catch (e, stackTrace) {
      if (isArticlesRequest) {
        LoggingUtil.error(
          '[Remote Articles][$requestId] GET failed',
          error: e,
          stackTrace: stackTrace,
        );
      }
      request.response
        ..statusCode = HttpStatus.internalServerError
        ..write('Error: $e')
        ..close();
    }
  }

  /// Handles change-based sync API requests
  Future<void> _handleSyncApi(
    HttpRequest request, {
    dynamic decodedBody,
  }) async {
    final path = request.uri.path;

    try {
      if (path.endsWith('/changes') && request.method == 'GET') {
        final since = request.uri.queryParameters['since'];
        final changes = await _getChanges(since);
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(changes))
          ..close();
      } else if (path.endsWith('/ack') && request.method == 'POST') {
        final data =
            decodedBody ?? jsonDecode(await utf8.decoder.bind(request).join());
        await _acknowledgeChanges(data);
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'success': true}))
          ..close();
      } else {
        request.response
          ..statusCode = HttpStatus.notFound
          ..write('Not Found')
          ..close();
      }
    } catch (e) {
      print('[ClientSyncServer] Error handling sync API: $e');
      request.response
        ..statusCode = HttpStatus.internalServerError
        ..write('Error: $e')
        ..close();
    }
  }

  /// Gets reference data from client database
  Future<Map<String, dynamic>> _getReferenceData() async {
    final result = <String, dynamic>{};
    final db = clientDb;
    if (db == null) return result;

    try {
      result['taxes'] = await db.query('TaxTypes');
    } catch (_) {
      result['taxes'] = [];
    }

    try {
      result['categories'] = await db.query('ArticleCategory');
    } catch (_) {
      result['categories'] = [];
    }

    try {
      result['allergens'] = await db.query('Allergen');
    } catch (_) {
      result['allergens'] = [];
    }

    try {
      result['modifiers'] = await db.query('ArticleGroupModifier');
    } catch (_) {
      result['modifiers'] = [];
    }

    try {
      result['modifierItems'] = await db.query('ArticleModifierItem');
    } catch (_) {
      result['modifierItems'] = [];
    }

    return result;
  }

  /// Gets articles from client database with pagination
  Future<Map<String, dynamic>> _getArticles(
    int offset,
    int limit, {
    String? requestId,
  }) async {
    final db = clientDb;
    final logId = requestId ?? 'untracked';
    if (db == null) {
      LoggingUtil.warning('[Remote Articles][$logId] No client database');
      return {
        'articles': [],
        'totalCount': 0,
        'offset': offset,
        'limit': limit
      };
    }
    final startedAt = DateTime.now();
    try {
      LoggingUtil.debug(
        '[Remote Articles][$logId] Base query start offset=$offset limit=$limit',
      );
      final articles = await db.rawQuery(
          'SELECT * FROM Articles ORDER BY ID OFFSET $offset ROWS FETCH NEXT $limit ROWS ONLY');
      LoggingUtil.debug(
        '[Remote Articles][$logId] Base query complete rows=${articles.length} '
        'durationMs=${DateTime.now().difference(startedAt).inMilliseconds}',
      );
      final total = await db.rawQuery('SELECT COUNT(*) AS cnt FROM Articles');
      final totalCount =
          int.tryParse(total.first['cnt']?.toString() ?? '0') ?? 0;
      LoggingUtil.debug(
        '[Remote Articles][$logId] Count query complete total=$totalCount '
        'durationMs=${DateTime.now().difference(startedAt).inMilliseconds}',
      );

      return {
        'articles': articles,
        'totalCount': totalCount,
        'offset': offset,
        'limit': limit,
      };
    } catch (e, stackTrace) {
      LoggingUtil.error(
        '[Remote Articles][$logId] Database query failed '
        'durationMs=${DateTime.now().difference(startedAt).inMilliseconds}',
        error: e,
        stackTrace: stackTrace,
      );
      return {
        'articles': [],
        'totalCount': 0,
        'offset': offset,
        'limit': limit
      };
    }
  }

  /// Gets pending changes for sync
  Future<List<Map<String, dynamic>>> _getChanges(String? since) async {
    final db = clientDb;
    if (db == null) return [];
    try {
      if (since != null) {
        return await db.query('ChangeLog',
            where: 'Status = 0 AND CreatedAt > ?', whereArgs: [since]);
      }
      return await db.query('ChangeLog', where: 'Status = 0');
    } catch (_) {
      return [];
    }
  }

  /// Acknowledges synced changes
  Future<void> _acknowledgeChanges(dynamic data) async {
    final db = clientDb;
    if (db == null) return;
    try {
      final changeIds = (data['changeIds'] as List?)?.cast<int>() ?? [];
      for (final id in changeIds) {
        await db.update('ChangeLog',
            {'Status': 1, 'SyncedAt': DateTime.now().toIso8601String()},
            where: 'ID = ?', whereArgs: [id]);
      }
    } catch (e) {
      print('[ClientSyncServer] Error acknowledging changes: $e');
    }
  }

  dynamic _jsonSafeValue(dynamic value) {
    if (value == null || value is num || value is bool || value is String) {
      return value;
    }
    if (value is DateTime) {
      return value.toIso8601String();
    }
    if (value is Uint8List) {
      return base64Encode(value);
    }
    if (value is List<int>) {
      final isByteList = value.every((item) => item >= 0 && item <= 255);
      if (isByteList) {
        return base64Encode(value);
      }
      return value.toList(growable: false);
    }
    if (value is List) {
      return value.map(_jsonSafeValue).toList();
    }
    if (value is Map) {
      return value.map(
        (key, item) => MapEntry(key.toString(), _jsonSafeValue(item)),
      );
    }
    return value.toString();
  }

  Map<String, dynamic> _jsonSafeMessage(Map<String, dynamic> message) {
    return message.map(
      (key, value) => MapEntry(key, _jsonSafeValue(value)),
    );
  }

  /// Looks up the negotiated [WireProtocol] for a given connectionId.
  int _wireFormatForConnection(String connectionId) {
    for (final dc in _deviceConnections.values) {
      if (dc.connectionId == connectionId) return dc.wireFormat;
    }
    return WireProtocol.v1Json;
  }

  Future<Map<String, dynamic>?> waitForRestoreBatchAck({
    required String deviceId,
    required String requestId,
    required String tableName,
    required int batchNumber,
    Duration timeout = const Duration(seconds: 10),
  }) {
    if (!isActiveRestoreSession(deviceId, requestId)) {
      return Future<Map<String, dynamic>?>.value(null);
    }

    final key = _buildTransferAckKey(
      deviceId: deviceId,
      requestId: requestId,
      scope: tableName,
      batchNumber: batchNumber,
    );
    final completer = Completer<Map<String, dynamic>?>();
    _pendingRestoreBatchAcks[key] = completer;
    final waiters = <Future<Map<String, dynamic>?>>[completer.future];
    final sessionEndCompleter = _restoreSessionEndByDevice[deviceId];
    if (sessionEndCompleter != null) {
      waiters.add(
        sessionEndCompleter.future.then((_) {
          _pendingRestoreBatchAcks.remove(key);
          return null;
        }),
      );
    }

    return Future.any(waiters).timeout(
      timeout,
      onTimeout: () {
        _pendingRestoreBatchAcks.remove(key);
        return null;
      },
    );
  }

  Future<Map<String, dynamic>?> waitForPartialSyncBatchAck({
    required String deviceId,
    required String requestId,
    required String tableName,
    required int batchNumber,
    Duration timeout = const Duration(seconds: 10),
  }) {
    final key = _buildTransferAckKey(
      deviceId: deviceId,
      requestId: requestId,
      scope: tableName,
      batchNumber: batchNumber,
    );
    final completer = Completer<Map<String, dynamic>?>();
    _pendingPartialSyncBatchAcks[key] = completer;
    return completer.future.timeout(
      timeout,
      onTimeout: () {
        _pendingPartialSyncBatchAcks.remove(key);
        return null;
      },
    );
  }

  String _buildTransferAckKey({
    required String deviceId,
    required String requestId,
    required String scope,
    required int batchNumber,
  }) {
    return '$deviceId|$requestId|$scope|$batchNumber';
  }

  void _completePendingRestoreBatchAck(
    String deviceId,
    Map<String, dynamic> message,
  ) {
    final requestId = message['requestId']?.toString();
    final tableName = message['tableName']?.toString();
    final batchNumber = _parseAckBatchNumber(message['batchNumber']);
    if (requestId == null || tableName == null || batchNumber == null) {
      return;
    }

    final key = _buildTransferAckKey(
      deviceId: deviceId,
      requestId: requestId,
      scope: tableName,
      batchNumber: batchNumber,
    );
    final completer = _pendingRestoreBatchAcks.remove(key);
    completer?.complete(message);
  }

  void _completePendingPartialSyncBatchAck(
    String deviceId,
    Map<String, dynamic> message,
  ) {
    final requestId = message['requestId']?.toString();
    final tableName = message['tableName']?.toString();
    final batchNumber = _parseAckBatchNumber(message['batchNumber']);
    if (requestId == null || tableName == null || batchNumber == null) {
      return;
    }

    final key = _buildTransferAckKey(
      deviceId: deviceId,
      requestId: requestId,
      scope: tableName,
      batchNumber: batchNumber,
    );
    final completer = _pendingPartialSyncBatchAcks.remove(key);
    completer?.complete(message);
  }

  void _completePendingPedidosQrHttpResponse(Map<String, dynamic> message) {
    final requestId = message['requestId']?.toString();
    if (requestId == null || requestId.isEmpty) {
      return;
    }
    final completer = _pendingPedidosQrHttpResponses.remove(requestId);
    completer?.complete(message);
  }

  void _completePendingRemoteTpvHttpResponse(
    Map<String, dynamic> message, {
    required String deviceId,
  }) {
    final requestId = message['requestId']?.toString();
    if (requestId != null && requestId.isNotEmpty) {
      final expectedDeviceId = _remoteTpvRequestDeviceIds[requestId];
      final completer = expectedDeviceId == deviceId
          ? _pendingRemoteTpvHttpResponses.remove(requestId)
          : null;
      if (completer != null) {
        _remoteTpvRequestDeviceIds.remove(requestId);
        completer.complete(message);
        return;
      }
    }

    final pendingRequestIds = _remoteTpvRequestDeviceIds.entries
        .where((entry) => entry.value == deviceId)
        .map((entry) => entry.key)
        .toList(growable: false);
    if (pendingRequestIds.length != 1) {
      LoggingUtil.warning(
        '[ClientSyncServer] Cannot correlate Remote TPV response from '
        'device "$deviceId": claimed=${requestId ?? '<missing>'} '
        'pending=${pendingRequestIds.length}',
      );
      return;
    }

    final expectedRequestId = pendingRequestIds.single;
    _remoteTpvRequestDeviceIds.remove(expectedRequestId);
    _pendingRemoteTpvHttpResponses.remove(expectedRequestId)?.complete(message);
  }

  _DeviceConnection? _resolvePedidosQrStoreServerConnection(String? storeId) {
    final requestedStoreId = (storeId?.trim().isNotEmpty == true)
        ? storeId!.trim()
        : defaultStoreId?.trim();
    final candidates = _deviceConnections.entries.where((entry) {
      final deviceId = entry.key;
      if (_deviceKeyTypes[deviceId] != 'servidor_tienda') return false;
      if (requestedStoreId != null && requestedStoreId.isNotEmpty) {
        return _deviceStoreIds[deviceId] == requestedStoreId;
      }
      return true;
    }).toList(growable: false);

    if (candidates.isEmpty) return null;
    if (requestedStoreId == null || requestedStoreId.isEmpty) {
      final storeIds = candidates
          .map((entry) => _deviceStoreIds[entry.key])
          .where((value) => value != null && value.isNotEmpty)
          .toSet();
      if (storeIds.length > 1) {
        return null;
      }
    }
    return candidates.first.value;
  }

  Future<_DeviceConnection?> _waitForPedidosQrStoreServerConnection(
    String? storeId,
  ) async {
    final deadline = DateTime.now().add(_pedidosQrStoreConnectionTimeout);
    var connection = _resolvePedidosQrStoreServerConnection(storeId);
    while (connection == null) {
      final remaining = deadline.difference(DateTime.now());
      if (remaining <= Duration.zero) {
        return null;
      }
      final delay = remaining < _pedidosQrStoreConnectionPollInterval
          ? remaining
          : _pedidosQrStoreConnectionPollInterval;
      await Future<void>.delayed(delay);
      connection = _resolvePedidosQrStoreServerConnection(storeId);
    }
    return connection;
  }

  Future<void> handlePedidosQrTunnelRequest(
    HttpRequest request, {
    required String forwardedPath,
    required String publicPrefix,
  }) async {
    const maxPedidosQrBodyBytes = 1024 * 1024; // 1 MiB
    if (request.contentLength > maxPedidosQrBodyBytes) {
      request.response
        ..statusCode = HttpStatus.requestEntityTooLarge
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'ok': false, 'error': 'request_too_large'}));
      await request.response.close();
      return;
    }

    final bodyBytes = await request.fold<List<int>>(
      <int>[],
      (buffer, chunk) => buffer..addAll(chunk),
    );
    if (await _handlePedidosQrRootRequest(
      request,
      forwardedPath: forwardedPath,
      publicPrefix: publicPrefix,
    )) {
      return;
    }
    final storeConnection = await _waitForPedidosQrStoreServerConnection(
      request.uri.queryParameters['storeId'],
    );
    if (storeConnection == null) {
      request.response
        ..statusCode = HttpStatus.serviceUnavailable
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'ok': false,
          'error': 'store_server_unavailable',
          'message':
              'No connected servidor_tienda is available for this Pedidos QR request.',
        }))
        ..close();
      return;
    }

    final requestId = 'pedidos_qr_${_uuid.v4()}';
    final completer = Completer<Map<String, dynamic>?>();
    _pendingPedidosQrHttpResponses[requestId] = completer;
    final forwardedHeaders = <String, String>{};
    final requestContentType = request.headers.contentType;
    if (requestContentType != null) {
      forwardedHeaders[HttpHeaders.contentTypeHeader] =
          requestContentType.toString();
    }
    final accept = request.headers.value(HttpHeaders.acceptHeader);
    if (accept != null && accept.isNotEmpty) {
      forwardedHeaders[HttpHeaders.acceptHeader] = accept;
    }
    final forwardedHost = request.headers.value(HttpHeaders.hostHeader) ??
        request.requestedUri.authority;
    if (forwardedHost.isNotEmpty) {
      forwardedHeaders['X-Forwarded-Host'] = forwardedHost;
    }
    final existingForwardedProto = request.headers.value('x-forwarded-proto');
    final forwardedProto = existingForwardedProto?.trim().isNotEmpty == true
        ? existingForwardedProto!.trim()
        : (request.requestedUri.scheme.isNotEmpty
            ? request.requestedUri.scheme
            : 'https');
    forwardedHeaders['X-Forwarded-Proto'] = forwardedProto;
    forwardedHeaders['X-Forwarded-Prefix'] = publicPrefix;
    _sendToDevice(
        storeConnection.connectionId,
        {
          'type': 'pedidos_qr_http_request',
          'requestId': requestId,
          'method': request.method,
          'path': forwardedPath,
          'query': request.uri.query,
          'headers': forwardedHeaders,
          'bodyBase64': base64.encode(bodyBytes),
          'timestamp': DateTime.now().toIso8601String(),
        },
        deviceId: storeConnection.deviceId);

    Map<String, dynamic>? response;
    try {
      response = await completer.future.timeout(_pedidosQrStoreResponseTimeout);
    } on TimeoutException {
      _pendingPedidosQrHttpResponses.remove(requestId);
      request.response
        ..statusCode = HttpStatus.gatewayTimeout
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'ok': false,
          'error': 'store_server_timeout',
        }))
        ..close();
      return;
    }

    if (response == null) {
      request.response
        ..statusCode = HttpStatus.badGateway
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'ok': false, 'error': 'empty_store_response'}))
        ..close();
      return;
    }

    final error = response['error']?.toString();
    if (error != null && error.isNotEmpty) {
      request.response
        ..statusCode = HttpStatus.badGateway
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'ok': false, 'error': error}))
        ..close();
      return;
    }

    final statusCode = response['statusCode'] is num
        ? (response['statusCode'] as num).toInt()
        : HttpStatus.ok;
    final rawHeaders = response['headers'];
    final headers = rawHeaders is Map
        ? rawHeaders
            .map((key, value) => MapEntry(key.toString(), value.toString()))
        : const <String, String>{};
    List<int> responseBytes;
    try {
      responseBytes = base64.decode(response['bodyBase64']?.toString() ?? '');
    } on FormatException {
      request.response
        ..statusCode = HttpStatus.badGateway
        ..headers.contentType = ContentType.json
        ..write(
            jsonEncode({'ok': false, 'error': 'invalid_store_response_body'}));
      await request.response.close();
      return;
    }
    final contentType = headers[HttpHeaders.contentTypeHeader] ??
        headers[HttpHeaders.contentTypeHeader.toLowerCase()] ??
        '';

    if (_shouldRewritePedidosQrBody(contentType)) {
      final rewritten = _rewritePedidosQrTextResponse(
        utf8.decode(responseBytes, allowMalformed: true),
        publicPrefix,
      );
      responseBytes = utf8.encode(rewritten);
    }

    request.response.statusCode = statusCode;
    final headerContentType = headers[HttpHeaders.contentTypeHeader] ??
        headers[HttpHeaders.contentTypeHeader.toLowerCase()];
    if (headerContentType != null && headerContentType.isNotEmpty) {
      request.response.headers
          .set(HttpHeaders.contentTypeHeader, headerContentType);
    }
    final location = headers[HttpHeaders.locationHeader] ??
        headers[HttpHeaders.locationHeader.toLowerCase()];
    if (location != null && location.isNotEmpty) {
      request.response.headers.set(
        HttpHeaders.locationHeader,
        _rewritePedidosQrLocation(location, publicPrefix),
      );
    }
    final cacheControl = headers[HttpHeaders.cacheControlHeader] ??
        headers[HttpHeaders.cacheControlHeader.toLowerCase()];
    if (cacheControl != null && cacheControl.isNotEmpty) {
      request.response.headers
          .set(HttpHeaders.cacheControlHeader, cacheControl);
    } else if (_shouldRewritePedidosQrBody(contentType)) {
      request.response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
    }
    final pragma = headers[HttpHeaders.pragmaHeader] ??
        headers[HttpHeaders.pragmaHeader.toLowerCase()];
    if (pragma != null && pragma.isNotEmpty) {
      request.response.headers.set(HttpHeaders.pragmaHeader, pragma);
    } else if (_shouldRewritePedidosQrBody(contentType)) {
      request.response.headers.set(HttpHeaders.pragmaHeader, 'no-cache');
    }
    final expires = headers[HttpHeaders.expiresHeader] ??
        headers[HttpHeaders.expiresHeader.toLowerCase()];
    if (expires != null && expires.isNotEmpty) {
      request.response.headers.set(HttpHeaders.expiresHeader, expires);
    } else if (_shouldRewritePedidosQrBody(contentType)) {
      request.response.headers.set(HttpHeaders.expiresHeader, '0');
    }
    final nosniff = headers['x-content-type-options'];
    if (nosniff != null && nosniff.isNotEmpty) {
      request.response.headers.set('X-Content-Type-Options', nosniff);
    }
    if (request.method.toUpperCase() != 'HEAD') {
      request.response.add(responseBytes);
    }
    await request.response.close();
  }

  Future<void> handleRemoteTpvRequest(
    HttpRequest request, {
    required String forwardedPath,
  }) async {
    if (!remoteTpvRequestMethods.contains(request.method.toUpperCase())) {
      _writeRemoteTpvJsonError(
        request,
        statusCode: HttpStatus.methodNotAllowed,
        code: 'method_not_allowed',
        message: 'The requested method is not supported.',
      );
      return;
    }
    if (request.contentLength > remoteTpvMaxRequestBodyBytes) {
      _writeRemoteTpvJsonError(
        request,
        statusCode: HttpStatus.requestEntityTooLarge,
        code: 'remote_tpv_request_too_large',
        message: 'The request body exceeds the configured size limit.',
      );
      return;
    }

    final bodyBytes = <int>[];
    await for (final chunk in request) {
      bodyBytes.addAll(chunk);
      if (bodyBytes.length > remoteTpvMaxRequestBodyBytes) {
        _writeRemoteTpvJsonError(
          request,
          statusCode: HttpStatus.requestEntityTooLarge,
          code: 'remote_tpv_request_too_large',
          message: 'The request body exceeds the configured size limit.',
        );
        return;
      }
    }

    final resolver = remoteTpvAuthContextResolver;
    final authService = remoteTpvAuthService;
    if (authService != null) {
      String path;
      try {
        path = normalizeRemoteTpvPath(forwardedPath);
      } on FormatException {
        _writeRemoteTpvJsonError(
          request,
          statusCode: HttpStatus.badRequest,
          code: 'invalid_remote_tpv_path',
          message: 'The request path is invalid.',
        );
        return;
      }
      if (path == '$remoteTpvApiPrefix/auth/login' &&
          request.method.toUpperCase() == 'POST') {
        await authService.handleLogin(
          request,
          clientId: clientId,
          bodyBytes: bodyBytes,
        );
        return;
      }
      if (path == '$remoteTpvApiPrefix/auth/session' &&
          (request.method.toUpperCase() == 'GET' ||
              request.method.toUpperCase() == 'HEAD')) {
        await authService.handleSession(request, clientId: clientId);
        return;
      }
      if (path == '$remoteTpvApiPrefix/auth/logout' &&
          request.method.toUpperCase() == 'POST') {
        await authService.handleLogout(request, clientId: clientId);
        return;
      }
    }
    if (resolver == null) {
      _writeRemoteTpvJsonError(
        request,
        statusCode: HttpStatus.unauthorized,
        code: 'remote_tpv_authentication_required',
        message: 'Remote TPV authentication is not configured.',
      );
      return;
    }

    final requestedStoreId = request.uri.queryParameters['storeId']?.trim();
    final authContext = await resolver(
      request,
      clientId: clientId,
      requestedStoreId: requestedStoreId == null || requestedStoreId.isEmpty
          ? null
          : requestedStoreId,
    );
    if (authContext == null) {
      _writeRemoteTpvJsonError(
        request,
        statusCode: HttpStatus.unauthorized,
        code: 'remote_tpv_authentication_required',
        message: 'The browser session is missing or expired.',
      );
      return;
    }
    if (authContext.clientId != clientId ||
        (requestedStoreId != null &&
            requestedStoreId.isNotEmpty &&
            authContext.storeId != requestedStoreId)) {
      _writeRemoteTpvJsonError(
        request,
        statusCode: HttpStatus.forbidden,
        code: 'remote_tpv_store_scope_denied',
        message: 'The browser session is not granted to this store.',
      );
      return;
    }

    final storeConnection =
        await _waitForPedidosQrStoreServerConnection(authContext.storeId);
    if (storeConnection == null) {
      _writeRemoteTpvJsonError(
        request,
        statusCode: HttpStatus.serviceUnavailable,
        code: 'store_server_unavailable',
        message: 'No connected servidor_tienda is available for this store.',
      );
      return;
    }

    String requestId;
    do {
      requestId = 'remote_tpv_${_uuid.v4()}';
    } while (_pendingRemoteTpvHttpResponses.containsKey(requestId));
    final completer = Completer<Map<String, dynamic>?>();
    _pendingRemoteTpvHttpResponses[requestId] = completer;
    _remoteTpvRequestDeviceIds[requestId] = storeConnection.deviceId;

    final rawHeaders = <String, String>{};
    request.headers.forEach((name, values) {
      rawHeaders[name] = values.join(',');
    });
    final forwardedHeaders = sanitizeRemoteTpvHeaders(rawHeaders);
    forwardedHeaders['x-correlation-id'] ??= authContext.correlationId;
    final bridgeRequest = RemoteTpvHttpRequest(
      requestId: requestId,
      method: request.method.toUpperCase(),
      path: normalizeRemoteTpvPath(forwardedPath),
      query: request.uri.query,
      headers: forwardedHeaders,
      bodyBytes: bodyBytes,
      authContext: authContext,
    );

    _sendToDevice(
      storeConnection.connectionId,
      bridgeRequest.toJson(),
      deviceId: storeConnection.deviceId,
    );

    Map<String, dynamic>? response;
    try {
      response = await completer.future.timeout(_pedidosQrStoreResponseTimeout);
    } on TimeoutException {
      _pendingRemoteTpvHttpResponses.remove(requestId);
      _remoteTpvRequestDeviceIds.remove(requestId);
      _writeRemoteTpvJsonError(
        request,
        statusCode: HttpStatus.gatewayTimeout,
        code: 'store_server_timeout',
        message: 'The store server did not answer in time.',
      );
      return;
    }

    if (response == null) {
      _writeRemoteTpvJsonError(
        request,
        statusCode: HttpStatus.badGateway,
        code: 'empty_store_response',
        message: 'The store server returned no response.',
      );
      return;
    }

    late final RemoteTpvHttpResponse remoteResponse;
    try {
      remoteResponse = RemoteTpvHttpResponse.fromJson(response);
    } on FormatException catch (error) {
      LoggingUtil.warning(
        '[ClientSyncServer] Invalid Remote TPV response for $requestId: $error',
      );
      _writeRemoteTpvJsonError(
        request,
        statusCode: HttpStatus.badGateway,
        code: 'invalid_store_response',
        message: 'The store server returned an invalid response.',
      );
      return;
    }
    if (remoteResponse.requestId != requestId) {
      LoggingUtil.warning(
        '[ClientSyncServer] Remote TPV response ID mismatch: '
        'expected=$requestId received=${remoteResponse.requestId}',
      );
      _writeRemoteTpvJsonError(
        request,
        statusCode: HttpStatus.badGateway,
        code: 'remote_tpv_response_id_mismatch',
        message: 'The store server returned an unrelated response.',
      );
      return;
    }

    request.response.statusCode = remoteResponse.statusCode;
    for (final entry in remoteResponse.headers.entries) {
      request.response.headers.set(entry.key, entry.value);
    }
    if (request.method.toUpperCase() != 'HEAD' &&
        remoteResponse.bodyBytes.isNotEmpty) {
      request.response.add(remoteResponse.bodyBytes);
    }
    await request.response.close();
  }

  void _writeRemoteTpvJsonError(
    HttpRequest request, {
    required int statusCode,
    required String code,
    required String message,
  }) {
    request.response
      ..statusCode = statusCode
      ..headers.contentType = ContentType.json
      ..headers.set(HttpHeaders.cacheControlHeader, 'no-store')
      ..write(jsonEncode(remoteTpvErrorBody(code: code, message: message)))
      ..close();
  }

  bool _shouldRewritePedidosQrBody(String contentType) {
    final normalized = contentType.toLowerCase();
    return normalized.contains('text/') ||
        normalized.contains('json') ||
        normalized.contains('javascript');
  }

  String _rewritePedidosQrTextResponse(String body, String publicPrefix) {
    if (publicPrefix.isEmpty || publicPrefix == '/') return body;
    return body
        .replaceAll('"/api/pedidos-qr/', '"$publicPrefix/api/pedidos-qr/')
        .replaceAll("'/api/pedidos-qr/", "'$publicPrefix/api/pedidos-qr/")
        .replaceAll('"/pedidos-qr/', '"$publicPrefix/pedidos-qr/')
        .replaceAll("'/pedidos-qr/", "'$publicPrefix/pedidos-qr/")
        .replaceAll('"/api/invoice-qr/', '"$publicPrefix/api/invoice-qr/')
        .replaceAll("'/api/invoice-qr/", "'$publicPrefix/api/invoice-qr/")
        .replaceAll('"/invoice-QR/', '"$publicPrefix/invoice-QR/')
        .replaceAll("'/invoice-QR/", "'$publicPrefix/invoice-QR/");
  }

  String _rewritePedidosQrLocation(String location, String publicPrefix) {
    if (location.startsWith('/api/pedidos-qr/') ||
        location.startsWith('/pedidos-qr/') ||
        location.startsWith('/api/invoice-qr/') ||
        location.startsWith('/invoice-QR/')) {
      return '$publicPrefix$location';
    }
    return location;
  }

  int? _parseAckBatchNumber(dynamic rawValue) {
    if (rawValue is num) {
      return rawValue.toInt();
    }
    return int.tryParse(rawValue?.toString() ?? '');
  }

  /// Encodes a message map to wire bytes using the negotiated wire format,
  /// with gzip compression on top.
  Uint8List _encodeForWire(Map<String, dynamic> message, int wireFormat) {
    if (wireFormat == WireProtocol.v2Protobuf) {
      final protoBytes = WireSerializer.encode(message);
      return WireCompression.compressBytes(protoBytes);
    }
    final safeMessage = _jsonSafeMessage(message);
    final jsonBytes = Uint8List.fromList(utf8.encode(jsonEncode(safeMessage)));
    return WireCompression.compressBytes(jsonBytes);
  }

  /// Sends a message to a specific device connection (encrypted)
  String? _resolveSendConnectionId(String connectionId, {String? deviceId}) {
    final hasDirectConnection = _connections.containsKey(connectionId) &&
        _cryptoSessions.containsKey(connectionId);
    if (hasDirectConnection) {
      return connectionId;
    }

    if (deviceId == null || deviceId.isEmpty) {
      return null;
    }

    final fallbackConnectionId = _deviceConnections[deviceId]?.connectionId;
    final hasFallbackConnection = fallbackConnectionId != null &&
        _connections.containsKey(fallbackConnectionId) &&
        _cryptoSessions.containsKey(fallbackConnectionId);
    if (!hasFallbackConnection) {
      return null;
    }

    return fallbackConnectionId;
  }

  Future<bool> _sendToDevice(
    String connectionId,
    Map<String, dynamic> message, {
    String? deviceId,
  }) {
    final resolvedConnectionId =
        _resolveSendConnectionId(connectionId, deviceId: deviceId);
    if (resolvedConnectionId == null) return Future<bool>.value(false);
    final previous =
        _outboundSends[resolvedConnectionId] ?? Future<bool>.value(true);
    late final Future<bool> sent;
    sent = previous
        .then((_) => _sendToDeviceNow(resolvedConnectionId, message))
        .whenComplete(() {
      if (identical(_outboundSends[resolvedConnectionId], sent)) {
        _outboundSends.remove(resolvedConnectionId);
      }
    });
    _outboundSends[resolvedConnectionId] = sent;
    return sent;
  }

  Future<bool> _sendToDeviceNow(
    String connectionId,
    Map<String, dynamic> message, {
    String? deviceId,
  }) async {
    final resolvedConnectionId =
        _resolveSendConnectionId(connectionId, deviceId: deviceId);
    if (resolvedConnectionId == null) {
      print(
        '[ClientSyncServer] Dropping ${message['type']} for '
        'connection "$connectionId"'
        '${deviceId == null ? '' : ' device "$deviceId"'}: '
        'no active socket/crypto session',
      );
      return false;
    }

    if (resolvedConnectionId != connectionId) {
      print(
        '[ClientSyncServer] Rerouting ${message['type']} from stale '
        'connection "$connectionId" to "$resolvedConnectionId" '
        'for device "$deviceId"',
      );
    }

    final ws = _connections[resolvedConnectionId];
    final cryptoSession = _cryptoSessions[resolvedConnectionId];
    if (ws != null && cryptoSession != null) {
      try {
        // Stamp a unique messageId for deduplication (unless already present).
        message['messageId'] ??= _uuid.v4();

        final wireFormat = _wireFormatForConnection(resolvedConnectionId);
        final payload = _encodeForWire(message, wireFormat);
        final encrypted = await cryptoSession.encrypt(payload);
        ws.add(encrypted);
        return true;
      } catch (e) {
        print('[ClientSyncServer] Error sending to $resolvedConnectionId: $e');
      }
    }
    return false;
  }

  Future<bool> _handlePedidosQrRootRequest(
    HttpRequest request, {
    required String forwardedPath,
    required String publicPrefix,
  }) async {
    if (forwardedPath != '/pedidos-qr' && forwardedPath != '/pedidos-qr/') {
      return false;
    }

    final table = (request.uri.queryParameters['table'] ??
            request.uri.queryParameters['mesa'])
        ?.trim();
    if (table != null && table.isNotEmpty) {
      final queryParameters = Map<String, String>.from(
        request.uri.queryParameters,
      )
        ..remove('table')
        ..remove('mesa');
      final location = Uri(
        path: '$publicPrefix/pedidos-qr/mesa/${Uri.encodeComponent(table)}',
        queryParameters: queryParameters.isEmpty ? null : queryParameters,
      ).toString();
      request.response
        ..statusCode = HttpStatus.found
        ..headers.set(HttpHeaders.locationHeader, location)
        ..close();
      return true;
    }

    request.response
      ..statusCode = HttpStatus.badRequest
      ..headers.contentType = ContentType.html
      ..write('''<!doctype html>
<html lang="es"><head><meta charset="utf-8"><title>Pedidos QR</title></head>
<body style="font-family: sans-serif; margin: 32px; line-height: 1.4">
<h1>Pedidos QR</h1>
<p>Falta indicar la mesa.</p>
<p>Use <code>$publicPrefix/pedidos-qr/mesa/{mesa}?token=...</code> o <code>$publicPrefix/pedidos-qr?table={mesa}&amp;token=...</code>.</p>
</body></html>''')
      ..close();
    return true;
  }

  /// Public wrapper to send an arbitrary message to a connected device.
  void sendToDevice(String connectionId, Map<String, dynamic> message) {
    _sendToDevice(connectionId, message);
  }

  Future<bool> sendCaptureResponse(
    String connectionId,
    String deviceId,
    Map<String, dynamic> message,
  ) =>
      _sendToDevice(connectionId, message, deviceId: deviceId);

  void sendRestoreProgress(
    String connectionId, {
    required String requestId,
    required String stage,
    required String message,
    String? deviceId,
  }) {
    _sendToDevice(
      connectionId,
      {
        'type': 'restore_progress',
        'requestId': requestId,
        'stage': stage,
        'message': message,
        'timestamp': DateTime.now().toIso8601String(),
      },
      deviceId: deviceId,
    );
  }

  void sendRestoreError(
    String connectionId, {
    required String requestId,
    required Object error,
    String? deviceId,
  }) {
    _sendToDevice(
      connectionId,
      {
        'type': 'restore_error',
        'requestId': requestId,
        'error': error.toString(),
        'timestamp': DateTime.now().toIso8601String(),
      },
      deviceId: deviceId,
    );
  }

  Future<void> sendRestoreReadCut(
    String connectionId, {
    required String deviceId,
    required String requestId,
    required Iterable<String> tables,
  }) async {
    if (!await _sendToDevice(
      connectionId,
      {
        'type': 'restore_read_cut',
        'requestId': requestId,
        'tables': tables.toList(growable: false),
      },
      deviceId: deviceId,
    )) {
      throw StateError('Failed to send restore read boundary');
    }
  }

  /// Sends a restore_data message to a specific device
  void sendRestoreData(
    String connectionId, {
    required String requestId,
    required String tableName,
    required List<Map<String, dynamic>> records,
    required int batchNumber,
    required int totalBatches,
    String? deviceId,
  }) {
    _sendToDevice(
      connectionId,
      {
        'type': 'restore_data',
        'requestId': requestId,
        'tableName': tableName,
        'records': records,
        'batchNumber': batchNumber,
        'totalBatches': totalBatches,
        'timestamp': DateTime.now().toIso8601String(),
      },
      deviceId: deviceId,
    );
  }

  /// Sends a data_sync acknowledgement to a specific device.
  void sendDataSyncAck(
    String connectionId, {
    required String requestId,
    required String tableName,
    required List<int> acknowledgedChangeLogIds,
    required int applied,
    required int failed,
    String? deviceId,
    String? error,
  }) {
    _sendToDevice(
        connectionId,
        {
          'type': 'data_sync_ack',
          'requestId': requestId,
          'tableName': tableName,
          'acknowledgedChangeLogIds': acknowledgedChangeLogIds,
          'applied': applied,
          'failed': failed,
          'success': error == null,
          if (error != null) 'error': error,
          'timestamp': DateTime.now().toIso8601String(),
        },
        deviceId: deviceId);
  }

  /// Sends a restore_complete message to a specific device
  void sendRestoreComplete(
    String connectionId, {
    required String requestId,
    required int totalTables,
    required int totalRows,
    String? deviceId,
  }) {
    _sendToDevice(
      connectionId,
      {
        'type': 'restore_complete',
        'requestId': requestId,
        'totalTables': totalTables,
        'totalRows': totalRows,
        'message': 'Restore complete from Central',
        'timestamp': DateTime.now().toIso8601String(),
      },
      deviceId: deviceId,
    );
  }

  /// Sends a consistency_response to a specific device
  void sendConsistencyResponse(
    String connectionId, {
    String? requestId,
    required int totalTables,
    required int matchedCount,
    required List<Map<String, dynamic>> mismatched,
    String? deviceId,
  }) {
    _sendToDevice(
      connectionId,
      {
        'type': 'consistency_response',
        if (requestId != null) 'requestId': requestId,
        'totalTables': totalTables,
        'matchedCount': matchedCount,
        'mismatched': mismatched,
        'timestamp': DateTime.now().toIso8601String(),
      },
      deviceId: deviceId,
    );
  }

  /// Sends partial_sync_data for a single table (same format as restore_data)
  void sendPartialSyncData(
    String connectionId, {
    required String requestId,
    required String tableName,
    required List<Map<String, dynamic>> records,
    List<Map<String, Object?>> deletedKeys = const <Map<String, Object?>>[],
    List<String> primaryKeyColumns = const <String>[],
    String syncMode = 'replace',
    bool clearTableBeforeApply = false,
    String? resyncReason,
    required int batchNumber,
    required int totalBatches,
    required int totalMismatchedTables,
    String? deviceId,
  }) {
    _sendToDevice(
      connectionId,
      {
        'type': 'partial_sync_data',
        'requestId': requestId,
        'tableName': tableName,
        'records': records,
        if (deletedKeys.isNotEmpty) 'deletedKeys': deletedKeys,
        if (primaryKeyColumns.isNotEmpty)
          'primaryKeyColumns': primaryKeyColumns,
        'syncMode': syncMode,
        'clearTableBeforeApply': clearTableBeforeApply,
        if (resyncReason != null && resyncReason.isNotEmpty)
          'resyncReason': resyncReason,
        'batchNumber': batchNumber,
        'totalBatches': totalBatches,
        'totalMismatchedTables': totalMismatchedTables,
        'timestamp': DateTime.now().toIso8601String(),
      },
      deviceId: deviceId,
    );
  }

  /// Sends partial_sync_complete to a specific device
  void sendPartialSyncComplete(
    String connectionId, {
    required String requestId,
    required int totalTables,
    required int totalRows,
    String? deviceId,
  }) {
    _sendToDevice(
      connectionId,
      {
        'type': 'partial_sync_complete',
        'requestId': requestId,
        'tableName': '__complete__',
        'batchNumber': 1,
        'totalBatches': 1,
        'totalTables': totalTables,
        'totalRows': totalRows,
        'message': 'Partial resync complete from Central',
        'timestamp': DateTime.now().toIso8601String(),
      },
      deviceId: deviceId,
    );
  }

  // ==================== REST API (master DB) ====================

  /// Handles REST API requests on /api/v1/*.
  /// These endpoints query the master DB (clientId-port, no storeId) for
  /// external ERP / BI integration.
  /// Authentication: `Authorization: Bearer <apiKey>` or `X-API-Key` header.
  Future<void> _handleRestApi(
    HttpRequest request, {
    String? forwardedPath,
    String publicPrefix = '',
  }) async {
    final path = forwardedPath ?? request.uri.path;
    final requestId = DateTime.now().microsecondsSinceEpoch.toString();
    final requestStartedAt = DateTime.now();
    final isArticlesRequest = path == '/api/v1/data/Articles' ||
        path.startsWith('/api/v1/data/Articles/');
    final allowSwaggerDocs =
        publicPrefix.isNotEmpty && clientId == swaggerDocsClientId;

    if (isArticlesRequest) {
      LoggingUtil.info(
        '[REST Articles][$requestId] ${request.method} start '
        'path=$path params=${request.uri.queryParameters}',
      );
    }

    // CORS headers for external consumers
    request.response.headers
      ..set('Access-Control-Allow-Origin', '*')
      ..set('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS')
      ..set(
        'Access-Control-Allow-Headers',
        'Authorization, Content-Type, X-API-Key, Idempotency-Key',
      );

    if (request.method == 'OPTIONS') {
      request.response
        ..statusCode = HttpStatus.ok
        ..close();
      return;
    }

    // ── OpenAPI spec (no auth required) ──
    if (path == '/api/v1/swagger.json') {
      if (!allowSwaggerDocs) {
        request.response
          ..statusCode = HttpStatus.notFound
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'error': 'Not found'}))
          ..close();
        return;
      }
      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(_buildOpenApiSpec(publicPrefix: publicPrefix)))
        ..close();
      return;
    }

    // ── Swagger UI (no auth required) ──
    if (path == '/api/v1/docs') {
      if (!allowSwaggerDocs) {
        request.response
          ..statusCode = HttpStatus.notFound
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'error': 'Not found'}))
          ..close();
        return;
      }
      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.html
        ..write(_swaggerUiHtml(swaggerSpecUrl: 'swagger.json'))
        ..close();
      return;
    }

    // ── Authenticate via REST API key ──
    final bearerKey = _extractRestApiKey(request);

    RestApiKey? restKey;
    if (bearerKey != null && restApiKeyRepo != null) {
      restKey = await restApiKeyRepo!.getByKey(bearerKey);
      if (restKey != null && !restKey.isActive) restKey = null;
      // Ensure the key belongs to THIS client
      if (restKey != null && restKey.clientId != clientId) restKey = null;
    }

    if (restKey == null) {
      if (isArticlesRequest) {
        LoggingUtil.warning(
          '[REST Articles][$requestId] Authentication failed '
          'hasApiKey=${bearerKey != null}',
        );
      }
      request.response.headers.set(
        HttpHeaders.wwwAuthenticateHeader,
        'Bearer realm="Central REST API"',
      );
      request.response
        ..statusCode = HttpStatus.unauthorized
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'error': bearerKey == null ? 'Missing API key' : 'Invalid API key',
          'detail':
              'Use a REST API key from the "REST API Keys" section. Send only the raw RK-... token as Authorization Bearer or X-API-Key.',
        }))
        ..close();
      return;
    }

    // Record usage timestamp
    unawaited(restApiKeyRepo!.touchLastUsed(restKey.id!));

    if (path == '/api/v1/contract' && request.method == 'GET') {
      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'contractVersion': '1.1.0',
          'openApiVersion': '3.0.3',
          'openApiUrl':
              '${publicPrefix.isEmpty ? '' : publicPrefix}/api/v1/swagger.json',
          'deprecationPolicy':
              'Breaking changes require a new major contract version and advance notice.',
          'transportSecurityWarning': request.uri.scheme != 'https',
        }))
        ..close();
      return;
    }

    // Ensure master DB is available
    if (getMasterDb == null) {
      if (isArticlesRequest) {
        LoggingUtil.warning(
          '[REST Articles][$requestId] Master database unavailable',
        );
      }
      request.response
        ..statusCode = HttpStatus.serviceUnavailable
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'error': 'Master database not available'}))
        ..close();
      return;
    }

    // Helper: check whether the authenticated key is allowed to perform
    // the given HTTP [method] on the given [resource].
    bool checkPermission(String resource, String method) {
      return restKey!.isAllowed(resource, method);
    }

    void forbidden(String resource, String method) {
      request.response
        ..statusCode = HttpStatus.forbidden
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'error': 'Forbidden',
          'detail': 'Your API key does not have $method access to "$resource".',
        }))
        ..close();
    }

    void methodNotAllowed(List<String> allowedMethods) {
      request.response.headers.set('Allow', allowedMethods.join(', '));
      request.response
        ..statusCode = HttpStatus.methodNotAllowed
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'error': 'Method not allowed',
          'allowedMethods': allowedMethods,
        }))
        ..close();
    }

    try {
      final masterDb = await getMasterDb!();
      if (isArticlesRequest) {
        LoggingUtil.debug(
          '[REST Articles][$requestId] Master database acquired '
          'durationMs=${DateTime.now().difference(requestStartedAt).inMilliseconds}',
        );
      }
      final params = request.uri.queryParameters;
      final httpMethod = request.method.toUpperCase();

      // Only expose the whitelisted resources
      const allowedTables = CentralServerManager.availableResources;

      // Map resource names to actual DB table names where they differ
      const tableNameMap = {
        'ArticleCategories': 'ArticleCategory',
        'Companies': 'Company',
      };
      String dbTable(String resource) => tableNameMap[resource] ?? resource;

      if (RegExp(r'^/api/v1/data/([^/]+)/(\d+)$').hasMatch(path)) {
        final match = RegExp(r'^/api/v1/data/([^/]+)/(\d+)$').firstMatch(path)!;
        final tableName = match.group(1)!;
        if (!allowedTables.contains(tableName)) {
          request.response
            ..statusCode = HttpStatus.notFound
            ..headers.contentType = ContentType.json
            ..write(
                jsonEncode({'error': 'Resource "$tableName" is not available'}))
            ..close();
          return;
        }
        const allowedItemMethods = ['GET', 'PUT', 'DELETE'];
        if (!allowedItemMethods.contains(httpMethod)) {
          methodNotAllowed(allowedItemMethods);
          return;
        }
        if (!checkPermission(tableName, httpMethod)) {
          forbidden(tableName, httpMethod);
          return;
        }
        final id = int.parse(match.group(2)!);
        final dbTableName = dbTable(tableName);
        switch (httpMethod) {
          case 'GET':
            await _apiGetRecord(request, masterDb, dbTableName, id, params);
            break;
          case 'PUT':
            await _apiUpdateRecord(request, masterDb, dbTableName, id);
            break;
          case 'DELETE':
            await _apiDeleteRecord(request, masterDb, dbTableName, id);
            break;
        }
      } else if (RegExp(r'^/api/v1/data/([^/]+)$').hasMatch(path)) {
        final match = RegExp(r'^/api/v1/data/([^/]+)$').firstMatch(path)!;
        final tableName = match.group(1)!;
        if (!allowedTables.contains(tableName)) {
          request.response
            ..statusCode = HttpStatus.notFound
            ..headers.contentType = ContentType.json
            ..write(
                jsonEncode({'error': 'Resource "$tableName" is not available'}))
            ..close();
          return;
        }
        const allowedCollectionMethods = ['GET', 'POST'];
        if (!allowedCollectionMethods.contains(httpMethod)) {
          methodNotAllowed(allowedCollectionMethods);
          return;
        }
        if (!checkPermission(tableName, httpMethod)) {
          forbidden(tableName, httpMethod);
          return;
        }
        final dbTableName = dbTable(tableName);
        switch (httpMethod) {
          case 'GET':
            await _apiQueryTable(
              request,
              masterDb,
              dbTableName,
              params,
              requestId: isArticlesRequest ? requestId : null,
            );
            break;
          case 'POST':
            await _apiCreateRecord(request, masterDb, dbTableName);
            break;
        }
      } else {
        request.response
          ..statusCode = HttpStatus.notFound
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'error': 'Not found',
            'availableEndpoints': [
              for (final t in allowedTables) ...[
                'GET /api/v1/data/$t?storeId=X&offset=0&limit=100&from=date&to=date',
                'POST /api/v1/data/$t',
                'GET /api/v1/data/$t/{id}',
                'PUT /api/v1/data/$t/{id}',
                'DELETE /api/v1/data/$t/{id}',
              ],
            ],
          }))
          ..close();
      }
    } catch (e, stackTrace) {
      if (isArticlesRequest) {
        LoggingUtil.error(
          '[REST Articles][$requestId] Request failed '
          'durationMs=${DateTime.now().difference(requestStartedAt).inMilliseconds}',
          error: e,
          stackTrace: stackTrace,
        );
      }
      request.response
        ..statusCode = HttpStatus.internalServerError
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(
            {'error': 'Internal server error', 'details': e.toString()}))
        ..close();
    }
  }

  String? _extractRestApiKey(HttpRequest request) {
    final authHeader = request.headers.value(HttpHeaders.authorizationHeader);
    final authToken = _normalizeRestApiKeyCandidate(authHeader);
    if (authToken != null) return authToken;

    final xApiKey = request.headers.value('x-api-key');
    final xHeaderToken = _normalizeRestApiKeyCandidate(xApiKey);
    if (xHeaderToken != null) return xHeaderToken;

    return null;
  }

  String? _normalizeRestApiKeyCandidate(String? value) {
    if (value == null) return null;

    var candidate = value.trim();
    if (candidate.isEmpty) return null;

    if ((candidate.startsWith('"') && candidate.endsWith('"')) ||
        (candidate.startsWith("'") && candidate.endsWith("'"))) {
      candidate = candidate.substring(1, candidate.length - 1).trim();
    }

    final bearerPrefix = RegExp(r'^bearer\s+', caseSensitive: false);
    while (bearerPrefix.hasMatch(candidate)) {
      candidate = candidate.replaceFirst(bearerPrefix, '').trim();
    }

    if (candidate.isEmpty) return null;
    if (candidate.toUpperCase().startsWith('RK-')) {
      return candidate.toUpperCase();
    }
    return candidate;
  }

  bool _isValidRestTableName(String tableName) {
    return RegExp(r'^[a-zA-Z_][a-zA-Z0-9_]*$').hasMatch(tableName);
  }

  Future<Map<String, String>> _getTableColumnTypes(
    DatabaseProvider db,
    String tableName,
  ) async {
    final rows = await db.rawQuery(
      'SELECT COLUMN_NAME, DATA_TYPE FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = ?',
      [tableName],
    );

    final columnTypes = <String, String>{};
    for (final row in rows) {
      final columnName = row['COLUMN_NAME']?.toString();
      if (columnName == null || columnName.isEmpty) continue;
      columnTypes[columnName] =
          row['DATA_TYPE']?.toString().toLowerCase() ?? '';
    }
    return columnTypes;
  }

  Future<Map<String, dynamic>> _readJsonObjectBody(HttpRequest request) async {
    final rawBody = await utf8.decoder.bind(request).join();
    if (rawBody.trim().isEmpty) {
      throw const FormatException('Request body must be a JSON object');
    }

    final decoded = jsonDecode(rawBody);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    if (decoded is Map) {
      return Map<String, dynamic>.from(decoded);
    }
    throw const FormatException('Request body must be a JSON object');
  }

  Map<String, dynamic> _extractWritePayload(Map<String, dynamic> body) {
    final record = body['record'];
    if (record is Map<String, dynamic>) {
      return record;
    }
    if (record is Map) {
      return Map<String, dynamic>.from(record);
    }
    return body;
  }

  Map<String, dynamic> _filterWritablePayload(
    Map<String, dynamic> payload,
    Map<String, String> columnTypes,
  ) {
    final columnLookup = <String, String>{
      for (final columnName in columnTypes.keys)
        columnName.toLowerCase(): columnName,
    };
    final filtered = <String, dynamic>{};

    for (final entry in payload.entries) {
      final value = entry.value;
      if (value is Map || value is List) continue;

      final columnName = columnLookup[entry.key.toLowerCase()];
      if (columnName == null) continue;

      final dataType = columnTypes[columnName] ?? '';
      if (columnName.toUpperCase() == 'ID' ||
          dataType == 'timestamp' ||
          dataType == 'rowversion') {
        continue;
      }

      filtered[columnName] = value;
    }

    return filtered;
  }

  Future<Map<String, dynamic>?> _loadRestRecord(
    DatabaseProvider db,
    String tableName,
    int id,
  ) async {
    final rows = await db.rawQuery(
      'SELECT * FROM [$tableName] WHERE [ID] = ?',
      [id],
    );

    if (rows.isEmpty) return null;

    final record = rows.first;
    await _enrichRestRecord(db, tableName, record);
    return record;
  }

  String? _normalizeStoreId(dynamic value) {
    final storeId = value?.toString().trim();
    return storeId == null || storeId.isEmpty ? null : storeId;
  }

  String? _extractStoreIdFromSources(
    HttpRequest request,
    Iterable<Map<String, dynamic>?> sources,
  ) {
    for (final key in const ['storeId', 'STOREId', 'targetStoreId']) {
      final fromQuery = _normalizeStoreId(request.uri.queryParameters[key]);
      if (fromQuery != null) return fromQuery;
    }

    const storeKeys = {
      'storeid',
      'store_id',
      'sourcestoreid',
      'source_store_id',
    };
    for (final source in sources) {
      if (source == null) continue;
      for (final entry in source.entries) {
        if (storeKeys.contains(entry.key.toLowerCase())) {
          final storeId = _normalizeStoreId(entry.value);
          if (storeId != null) return storeId;
        }
      }
    }
    return null;
  }

  void _addStoreIdsFromValue(Set<String> output, dynamic value) {
    if (value == null) return;
    if (value is List) {
      for (final item in value) {
        _addStoreIdsFromValue(output, item);
      }
      return;
    }
    final text = value.toString();
    for (final part in text.split(',')) {
      final storeId = _normalizeStoreId(part);
      if (storeId != null) output.add(storeId);
    }
  }

  Set<String>? _extractTargetStoreIds(
    HttpRequest request,
    Map<String, dynamic> body,
    Map<String, dynamic> payload,
  ) {
    final storeIds = <String>{};
    for (final key in const ['targetSTOREIds', 'targetStoreIds', 'storeIds']) {
      final queryValues = request.uri.queryParametersAll[key];
      if (queryValues != null) {
        _addStoreIdsFromValue(storeIds, queryValues);
      }
      _addStoreIdsFromValue(storeIds, body[key]);
      _addStoreIdsFromValue(storeIds, payload[key]);
    }
    return storeIds.isEmpty ? null : storeIds;
  }

  String? _lookupColumnName(
    Map<String, String> columnTypes,
    String caseInsensitiveName,
  ) {
    final wanted = caseInsensitiveName.toLowerCase();
    for (final column in columnTypes.keys) {
      if (column.toLowerCase() == wanted) return column;
    }
    return null;
  }

  void _injectStoreIdWhenSupported(
    Map<String, dynamic> values,
    Map<String, String> columnTypes,
    String storeId,
  ) {
    final storeColumn = _lookupColumnName(columnTypes, 'STOREId') ??
        _lookupColumnName(columnTypes, 'StoreId');
    if (storeColumn == null || values.containsKey(storeColumn)) return;
    values[storeColumn] = storeId;
  }

  List<Map<String, dynamic>> _buildRestWriteChanges({
    required int recordId,
    required int changeType,
    Map<String, dynamic>? record,
  }) {
    return [
      {
        'recordId': recordId,
        'changeType': changeType,
        if (record != null && changeType != 3)
          'changeData': jsonEncode(_jsonSafeMessage(record)),
      }
    ];
  }

  Future<Map<String, dynamic>> _fanOutRestApiWrite({
    required String tableName,
    required int recordId,
    required int changeType,
    Map<String, dynamic>? record,
    Set<String>? targetStoreIds,
  }) async {
    final normalizedTargets = targetStoreIds
        ?.map((storeId) => storeId.trim())
        .where((storeId) => storeId.isNotEmpty)
        .toSet();
    final effectiveTargets =
        normalizedTargets == null || normalizedTargets.isEmpty
            ? null
            : normalizedTargets;
    final changes = _buildRestWriteChanges(
      recordId: recordId,
      changeType: changeType,
      record: record,
    );

    try {
      if (onRestApiWrite != null) {
        final queued = await onRestApiWrite!(
          tableName: tableName,
          changes: changes,
          targetStoreIds: effectiveTargets,
        );
        return {
          'queued': queued,
          'transport': 'central_downstream_outbox',
          'targetStoreIds': effectiveTargets?.toList(growable: false),
        };
      }

      final eventData = {
        'tableName': tableName,
        'changes': changes,
        'sourceSTOREId': effectiveTargets?.length == 1
            ? effectiveTargets!.first
            : 'central-rest-api',
        'sourceTERMId': 'central-rest-api',
        if (isReferenceData(tableName))
          'referenceFanoutScope':
              effectiveTargets == null ? 'all_stores' : 'selected_stores',
        if (effectiveTargets != null)
          'targetSTOREIds': effectiveTargets.toList(growable: false),
        'timestamp': DateTime.now().toIso8601String(),
      };

      if (effectiveTargets == null) {
        await broadcast({
          'type': 'SystemEvent',
          'eventType': 'data_sync',
          'data': eventData,
          'timestamp': DateTime.now().toIso8601String(),
        });
      } else {
        for (final storeId in effectiveTargets) {
          await broadcastSystemEventToStore(
            storeId,
            'data_sync',
            eventData,
          );
        }
      }

      return {
        'queued': true,
        'transport': 'websocket',
        'targetStoreIds': effectiveTargets?.toList(growable: false),
      };
    } catch (e) {
      print('[ClientSyncServer] REST write fan-out failed for $tableName: $e');
      return {
        'queued': false,
        'transport':
            onRestApiWrite == null ? 'websocket' : 'central_downstream_outbox',
        'targetStoreIds': effectiveTargets?.toList(growable: false),
        'warning':
            'REST write was saved but downstream fan-out could not be queued',
      };
    }
  }

  Future<void> _enrichRestRecord(
    DatabaseProvider db,
    String tableName,
    Map<String, dynamic> row,
  ) async {
    if (tableName == 'Invoices') {
      final invoiceId = row['ID'];
      if (invoiceId != null) {
        await _enrichInvoiceRow(db, row, invoiceId);
      }
      return;
    }

    if (tableName == 'Articles') {
      final articleId = row['ID'];
      if (articleId != null) {
        await _enrichArticleRow(db, row, articleId);
      }
      return;
    }

    if (tableName == 'Clients') {
      final clientId = row['ID'];
      if (clientId != null) {
        await _enrichClientRow(db, row, clientId);
      }
    }
  }

  Future<void> _apiCreateRecord(
    HttpRequest request,
    DatabaseProvider db,
    String tableName,
  ) async {
    if (!_isValidRestTableName(tableName)) {
      request.response
        ..statusCode = HttpStatus.badRequest
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'error': 'Invalid table name'}))
        ..close();
      return;
    }

    try {
      final idempotencyKey = request.headers.value('idempotency-key')?.trim();
      if (idempotencyKey == null || idempotencyKey.isEmpty) {
        await _writeRestBadRequest(
            request, 'Idempotency-Key header is required');
        return;
      }
      if (idempotencyKey.length > 255) {
        await _writeRestBadRequest(
            request, 'Idempotency-Key must not exceed 255 characters');
        return;
      }

      final body = await _readJsonObjectBody(request);
      final requestHash = sha256
          .convert(utf8.encode(jsonEncode(_jsonSafeMessage(body))))
          .toString();
      await _ensureRestIdempotencyTable(db);

      final payload = _extractWritePayload(body);
      final columnTypes = await _getTableColumnTypes(db, tableName);
      if (columnTypes.isEmpty) {
        request.response
          ..statusCode = HttpStatus.notFound
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'error': 'Table "$tableName" not found'}))
          ..close();
        return;
      }

      final values = _filterWritablePayload(payload, columnTypes);
      if (values.isEmpty) {
        request.response
          ..statusCode = HttpStatus.badRequest
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'error': 'Request body does not contain any writable columns',
          }))
          ..close();
        return;
      }

      final productItemValues = <Map<String, dynamic>>[];
      final productItemIds = <int>[];
      if (tableName == 'Articles' && payload['ProductItem'] != null) {
        final productItem = payload['ProductItem'];
        final items = productItem is List ? productItem : [productItem];
        final itemColumns = await _getTableColumnTypes(db, 'ProductItem');
        if (itemColumns.isEmpty) {
          throw const FormatException('ProductItem table is not available');
        }
        for (final item in items) {
          if (item is! Map) {
            throw const FormatException('ProductItem must contain objects');
          }
          final itemValues = _filterWritablePayload(
            Map<String, dynamic>.from(item),
            itemColumns,
          )..remove('Article');
          if (itemValues.isEmpty) {
            throw const FormatException('ProductItem has no writable columns');
          }
          productItemValues.add(itemValues);
        }
      }

      final referenceTargets = _extractTargetStoreIds(request, body, payload);
      String? targetStoreId;
      if (!isReferenceData(tableName)) {
        targetStoreId = _extractStoreIdFromSources(
          request,
          [payload, values],
        );
        if (targetStoreId == null) {
          request.response
            ..statusCode = HttpStatus.badRequest
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'error': 'Store scope required',
              'detail':
                  'Non-reference writes must include storeId/STOREId or targetStoreId so the change can fan out only to the correct store.',
            }))
            ..close();
          return;
        }
        _injectStoreIdWhenSupported(values, columnTypes, targetStoreId);
      }

      final idempotencyResult = await db.withTransaction(() async {
        final existingRequest = await _loadRestIdempotencyRecord(
          db,
          tableName: tableName,
          idempotencyKey: idempotencyKey,
          lockForUpdate: true,
        );
        if (existingRequest != null) {
          if (existingRequest['PayloadHash']?.toString() != requestHash) {
            return {'status': 'conflict'};
          }
          final existingRecordId = _coerceRestId(existingRequest['RecordId']);
          if (existingRecordId != null) {
            return {'status': 'replay', 'id': existingRecordId};
          }
          return {'status': 'conflict'};
        }

        await db.insert('RestApiIdempotency', {
          'Resource': tableName,
          'IdempotencyKey': idempotencyKey,
          'PayloadHash': requestHash,
          'RecordId': null,
          'CreatedAt': DateTime.now().toIso8601String(),
        });
        final insertedId = await db.insert(tableName, values);
        for (final itemValues in productItemValues) {
          productItemIds.add(await db.insert('ProductItem', {
            ...itemValues,
            'Article': insertedId,
          }));
        }
        await db.update(
          'RestApiIdempotency',
          {'RecordId': insertedId},
          where: 'Resource = ? AND IdempotencyKey = ?',
          whereArgs: [tableName, idempotencyKey],
        );
        return {'status': 'created', 'id': insertedId};
      });
      if (idempotencyResult['status'] == 'conflict') {
        await _writeRestIdempotencyConflict(request);
        return;
      }

      final id = _coerceRestId(idempotencyResult['id']);
      if (id == null) {
        throw StateError('REST idempotency record did not contain a record ID');
      }
      if (idempotencyResult['status'] == 'replay') {
        final existingRecord = await _loadRestRecord(db, tableName, id);
        request.response.headers.set('Idempotent-Replay', 'true');
        request.response
          ..statusCode = HttpStatus.created
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'table': tableName,
            'id': id,
            if (existingRecord != null) 'record': existingRecord,
            'idempotentReplay': true,
          }))
          ..close();
        return;
      }

      final record = id > 0 ? await _loadRestRecord(db, tableName, id) : null;
      final fanout = id > 0
          ? await _fanOutRestApiWrite(
              tableName: tableName,
              recordId: id,
              changeType: 1,
              record: record,
              targetStoreIds: isReferenceData(tableName)
                  ? referenceTargets
                  : {targetStoreId!},
            )
          : {'queued': false, 'warning': 'No record ID returned'};
      final productItemFanout = <Map<String, dynamic>>[];
      for (final productItemId in productItemIds) {
        productItemFanout.add(await _fanOutRestApiWrite(
          tableName: 'ProductItem',
          recordId: productItemId,
          changeType: 1,
          record: await _loadRestRecord(db, 'ProductItem', productItemId),
          targetStoreIds: referenceTargets,
        ));
      }

      request.response
        ..statusCode = HttpStatus.created
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'table': tableName,
          'id': id,
          if (record != null) 'record': record,
          'fanout': fanout,
          if (productItemFanout.isNotEmpty)
            'productItemFanout': productItemFanout,
        }))
        ..close();
    } on FormatException catch (e) {
      request.response
        ..statusCode = HttpStatus.badRequest
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'error': e.message}))
        ..close();
    } catch (e) {
      request.response
        ..statusCode = HttpStatus.internalServerError
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'error': 'Create failed', 'details': e.toString()}))
        ..close();
    }
  }

  Future<void> _ensureRestIdempotencyTable(DatabaseProvider db) async {
    await db.execute('''
      IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_NAME = 'RestApiIdempotency'
      )
      CREATE TABLE [dbo].[RestApiIdempotency] (
        [Resource] [nvarchar](128) NOT NULL,
        [IdempotencyKey] [nvarchar](255) NOT NULL,
        [PayloadHash] [nvarchar](64) NOT NULL,
        [RecordId] [int] NULL,
        [CreatedAt] [datetime2] NOT NULL DEFAULT GETDATE(),
        CONSTRAINT [PK_RestApiIdempotency]
          PRIMARY KEY ([Resource], [IdempotencyKey])
      )
    ''');
  }

  Future<Map<String, dynamic>?> _loadRestIdempotencyRecord(
    DatabaseProvider db, {
    required String tableName,
    required String idempotencyKey,
    bool lockForUpdate = false,
  }) async {
    final rows = await db.rawQuery(
      'SELECT [PayloadHash], [RecordId] FROM [RestApiIdempotency]'
      '${lockForUpdate ? ' WITH (UPDLOCK, HOLDLOCK)' : ''} '
      'WHERE [Resource] = ? AND [IdempotencyKey] = ?',
      [tableName, idempotencyKey],
    );
    return rows.isEmpty ? null : rows.first;
  }

  int? _coerceRestId(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  Future<void> _writeRestIdempotencyConflict(HttpRequest request) async {
    request.response
      ..statusCode = HttpStatus.conflict
      ..headers.contentType = ContentType.json
      ..write(jsonEncode({
        'error':
            'Idempotency key was already used with a different request body',
      }))
      ..close();
  }

  Future<void> _apiUpdateRecord(
    HttpRequest request,
    DatabaseProvider db,
    String tableName,
    int id,
  ) async {
    if (!_isValidRestTableName(tableName)) {
      request.response
        ..statusCode = HttpStatus.badRequest
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'error': 'Invalid table name'}))
        ..close();
      return;
    }

    try {
      final body = await _readJsonObjectBody(request);
      final payload = _extractWritePayload(body);
      final columnTypes = await _getTableColumnTypes(db, tableName);
      if (columnTypes.isEmpty) {
        request.response
          ..statusCode = HttpStatus.notFound
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'error': 'Table "$tableName" not found'}))
          ..close();
        return;
      }

      final values = _filterWritablePayload(payload, columnTypes);
      if (values.isEmpty) {
        request.response
          ..statusCode = HttpStatus.badRequest
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'error': 'Request body does not contain any writable columns',
          }))
          ..close();
        return;
      }

      final referenceTargets = _extractTargetStoreIds(request, body, payload);
      String? targetStoreId;
      if (!isReferenceData(tableName)) {
        final existingRecord = await _loadRestRecord(db, tableName, id);
        if (existingRecord == null) {
          request.response
            ..statusCode = HttpStatus.notFound
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'error': 'Record not found'}))
            ..close();
          return;
        }
        targetStoreId = _extractStoreIdFromSources(
          request,
          [payload, values, existingRecord],
        );
        if (targetStoreId == null) {
          request.response
            ..statusCode = HttpStatus.badRequest
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'error': 'Store scope required',
              'detail':
                  'Non-reference writes must include storeId/STOREId or targetStoreId so the change can fan out only to the correct store.',
            }))
            ..close();
          return;
        }
      }

      final updatedRows = await db.update(
        tableName,
        values,
        where: 'ID = ?',
        whereArgs: [id],
      );
      if (updatedRows == 0) {
        request.response
          ..statusCode = HttpStatus.notFound
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'error': 'Record not found'}))
          ..close();
        return;
      }

      final record = await _loadRestRecord(db, tableName, id);
      final fanout = await _fanOutRestApiWrite(
        tableName: tableName,
        recordId: id,
        changeType: 2,
        record: record,
        targetStoreIds:
            isReferenceData(tableName) ? referenceTargets : {targetStoreId!},
      );
      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'table': tableName,
          'id': id,
          if (record != null) 'record': record,
          'fanout': fanout,
        }))
        ..close();
    } on FormatException catch (e) {
      request.response
        ..statusCode = HttpStatus.badRequest
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'error': e.message}))
        ..close();
    } catch (e) {
      request.response
        ..statusCode = HttpStatus.internalServerError
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'error': 'Update failed', 'details': e.toString()}))
        ..close();
    }
  }

  Future<void> _apiDeleteRecord(
    HttpRequest request,
    DatabaseProvider db,
    String tableName,
    int id,
  ) async {
    if (!_isValidRestTableName(tableName)) {
      request.response
        ..statusCode = HttpStatus.badRequest
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'error': 'Invalid table name'}))
        ..close();
      return;
    }

    try {
      final referenceTargets = _extractTargetStoreIds(
        request,
        const <String, dynamic>{},
        const <String, dynamic>{},
      );
      final existingRecord = await _loadRestRecord(db, tableName, id);
      if (existingRecord == null) {
        request.response
          ..statusCode = HttpStatus.notFound
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'error': 'Record not found'}))
          ..close();
        return;
      }

      String? targetStoreId;
      if (!isReferenceData(tableName)) {
        targetStoreId = _extractStoreIdFromSources(
          request,
          [existingRecord],
        );
        if (targetStoreId == null) {
          request.response
            ..statusCode = HttpStatus.badRequest
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'error': 'Store scope required',
              'detail':
                  'Non-reference deletes must include storeId/targetStoreId or delete a row with STOREId so fan-out is scoped to one store.',
            }))
            ..close();
          return;
        }
      }

      final deletedRows = await db.delete(
        tableName,
        where: 'ID = ?',
        whereArgs: [id],
      );
      if (deletedRows == 0) {
        request.response
          ..statusCode = HttpStatus.notFound
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'error': 'Record not found'}))
          ..close();
        return;
      }

      final fanout = await _fanOutRestApiWrite(
        tableName: tableName,
        recordId: id,
        changeType: 3,
        targetStoreIds:
            isReferenceData(tableName) ? referenceTargets : {targetStoreId!},
      );

      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'table': tableName,
          'id': id,
          'deleted': true,
          'fanout': fanout,
        }))
        ..close();
    } catch (e) {
      request.response
        ..statusCode = HttpStatus.internalServerError
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'error': 'Delete failed', 'details': e.toString()}))
        ..close();
    }
  }

  Future<void> _writeRestBadRequest(HttpRequest request, String error) async {
    request.response
      ..statusCode = HttpStatus.badRequest
      ..headers.contentType = ContentType.json
      ..write(jsonEncode({'error': error}))
      ..close();
  }

  String? _findRestColumn(
    Map<String, String> columnLookup,
    Iterable<String> candidates,
  ) {
    for (final candidate in candidates) {
      final column = columnLookup[candidate.toLowerCase()];
      if (column != null) return column;
    }
    return null;
  }

  DateTime? _parseRestDateParameter(String value) {
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return null;
    return parsed.isUtc ? parsed.toLocal() : parsed;
  }

  bool _isDateOnlyRestParameter(String value) =>
      RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value);

  /// GET /api/v1/data/{table} — Query a public table with validated
  /// pagination, incremental, date-range, and equality filters.
  Future<void> _apiQueryTable(
    HttpRequest request,
    DatabaseProvider db,
    String tableName,
    Map<String, String> params, {
    String? requestId,
  }) async {
    final isArticlesRequest = tableName == 'Articles';
    final queryStartedAt = DateTime.now();
    if (isArticlesRequest) {
      LoggingUtil.debug(
        '[REST Articles][${requestId ?? 'untracked'}] Query start params=$params',
      );
    }
    // Validate table name (prevent SQL injection)
    if (!_isValidRestTableName(tableName)) {
      request.response
        ..statusCode = HttpStatus.badRequest
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'error': 'Invalid table name'}))
        ..close();
      return;
    }

    // Check table exists
    try {
      if (isArticlesRequest) {
        LoggingUtil.debug(
          '[REST Articles][${requestId ?? 'untracked'}] Table existence query start',
        );
      }
      final exists = await db.rawQuery(
        "SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = ?",
        [tableName],
      );
      if (isArticlesRequest) {
        LoggingUtil.debug(
          '[REST Articles][${requestId ?? 'untracked'}] Table existence query complete '
          'rows=${exists.length} durationMs=${DateTime.now().difference(queryStartedAt).inMilliseconds}',
        );
      }
      if (exists.isEmpty) {
        request.response
          ..statusCode = HttpStatus.notFound
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'error': 'Table "$tableName" not found'}))
          ..close();
        return;
      }
    } catch (e, stackTrace) {
      if (isArticlesRequest) {
        LoggingUtil.error(
          '[REST Articles][${requestId ?? 'untracked'}] Table existence query failed',
          error: e,
          stackTrace: stackTrace,
        );
      }
      request.response
        ..statusCode = HttpStatus.internalServerError
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'error': 'Failed to check table existence'}))
        ..close();
      return;
    }

    // Get available columns to check for STOREId and date columns
    List<String> columns = [];
    try {
      final colRows = await db.rawQuery(
        "SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = ?",
        [tableName],
      );
      columns = colRows.map((r) => r['COLUMN_NAME'] as String).toList();
      if (isArticlesRequest) {
        LoggingUtil.debug(
          '[REST Articles][${requestId ?? 'untracked'}] Column query complete '
          'columns=${columns.length} durationMs=${DateTime.now().difference(queryStartedAt).inMilliseconds}',
        );
      }
    } catch (e, stackTrace) {
      if (isArticlesRequest) {
        LoggingUtil.warning(
          '[REST Articles][${requestId ?? 'untracked'}] Column query failed; continuing with no columns',
          error: e,
          stackTrace: stackTrace,
        );
      }
    }

    final columnLookup = {
      for (final column in columns) column.toLowerCase(): column,
    };

    const supportedParameters = {
      'storeId',
      'offset',
      'limit',
      'from',
      'to',
      'modifiedSince',
      'sinceId',
      'orderBy',
      'order',
      'articleCode',
      'barcode',
      'taxId',
      'series',
      'invoiceNumber',
      'invoiceStatus',
    };
    final unknownParameters = params.keys
        .where((parameter) => !supportedParameters.contains(parameter))
        .toList(growable: false);
    if (unknownParameters.isNotEmpty) {
      await _writeRestBadRequest(
        request,
        'Unsupported query parameter(s): ${unknownParameters.join(', ')}',
      );
      return;
    }

    final offset = int.tryParse(params['offset'] ?? '0');
    if (offset == null || offset < 0) {
      await _writeRestBadRequest(
          request, 'offset must be a non-negative integer');
      return;
    }
    final defaultLimit = tableName == 'Articles' ? 30 : 100;
    final limit = int.tryParse(params['limit'] ?? '$defaultLimit');
    if (limit == null || limit < 1 || limit > 1000) {
      await _writeRestBadRequest(
          request, 'limit must be an integer from 1 to 1000');
      return;
    }

    final requestedOrderBy = params['orderBy'] ?? 'ID';
    final validOrderBy =
        RegExp(r'^[a-zA-Z_][a-zA-Z0-9_]*$').hasMatch(requestedOrderBy)
            ? columnLookup[requestedOrderBy.toLowerCase()]
            : null;
    if (validOrderBy == null) {
      await _writeRestBadRequest(
          request, 'Unknown orderBy column "$requestedOrderBy"');
      return;
    }
    final requestedOrder = (params['order'] ?? 'asc').toUpperCase();
    if (requestedOrder != 'ASC' && requestedOrder != 'DESC') {
      await _writeRestBadRequest(request, 'order must be ASC or DESC');
      return;
    }

    final fromRaw = params['from'];
    final toRaw = params['to'];
    final fromDate = fromRaw == null ? null : _parseRestDateParameter(fromRaw);
    final toDate = toRaw == null ? null : _parseRestDateParameter(toRaw);
    if ((fromRaw != null && fromDate == null) ||
        (toRaw != null && toDate == null) ||
        (fromDate != null && toDate != null && fromDate.isAfter(toDate))) {
      await _writeRestBadRequest(
          request, 'from and to must be a valid ISO 8601 date range');
      return;
    }

    // Build WHERE clause with parameterized values (prevents SQL injection)
    final conditions = <String>[];
    final queryArgs = <dynamic>[];
    final storeFilter = params['storeId'];
    if (storeFilter != null && columns.contains('STOREId')) {
      conditions.add('[STOREId] = ?');
      queryArgs.add(storeFilter);
    } else if (storeFilter != null) {
      await _writeRestBadRequest(
          request, 'storeId is not supported for $tableName');
      return;
    }

    final rangeColumn = _findRestColumn(columnLookup, const [
      'IssueDate',
      'InvoiceDate',
      'SaleDate',
      'PaymentDate',
      'AccountDate',
      'CreatedAt',
      'Date',
      'Timestamp',
    ]);
    if ((fromDate != null || toDate != null) && rangeColumn == null) {
      await _writeRestBadRequest(
          request, 'from and to are not supported for $tableName');
      return;
    }
    if (fromDate != null) {
      conditions.add('[$rangeColumn] >= ?');
      queryArgs.add(fromDate.toIso8601String());
    }
    if (toDate != null) {
      if (_isDateOnlyRestParameter(toRaw!)) {
        conditions.add('[$rangeColumn] < ?');
        queryArgs.add(toDate.add(const Duration(days: 1)).toIso8601String());
      } else {
        conditions.add('[$rangeColumn] <= ?');
        queryArgs.add(toDate.toIso8601String());
      }
    }

    final sinceIdRaw = params['sinceId'];
    if (sinceIdRaw != null) {
      final sinceId = int.tryParse(sinceIdRaw);
      final idColumn = _findRestColumn(columnLookup, const ['ID']);
      if (sinceId == null || sinceId < 0 || idColumn == null) {
        await _writeRestBadRequest(
            request, 'sinceId requires a numeric ID column');
        return;
      }
      conditions.add('[$idColumn] > ?');
      queryArgs.add(sinceId);
    }

    final modifiedSinceRaw = params['modifiedSince'];
    if (modifiedSinceRaw != null) {
      final modifiedSince = _parseRestDateParameter(modifiedSinceRaw);
      final modificationCandidates = tableName == 'Invoices'
          ? const [
              'IssueDate',
              'ModifiedSince',
              'SourceLastModified',
              'UpdatedAt',
            ]
          : const ['ModifiedSince', 'SourceLastModified', 'UpdatedAt'];
      final modifiedColumn =
          _findRestColumn(columnLookup, modificationCandidates);
      if (modifiedSince == null || modifiedColumn == null) {
        await _writeRestBadRequest(
          request,
          'modifiedSince requires an ISO 8601 timestamp and a modification column',
        );
        return;
      }
      conditions.add('[$modifiedColumn] > ?');
      queryArgs.add(modifiedSince.toIso8601String());
    }

    Future<bool> addEqualityFilter(
        String parameter, List<String> candidates) async {
      final value = params[parameter];
      if (value == null) return true;
      final column = _findRestColumn(columnLookup, candidates);
      if (column == null) {
        await _writeRestBadRequest(
            request, '$parameter is not supported for $tableName');
        return false;
      }
      conditions.add('[$column] = ?');
      queryArgs.add(value);
      return true;
    }

    if (!await addEqualityFilter(
            'articleCode', const ['ArticleCode', 'ArticleId']) ||
        !await addEqualityFilter('barcode', const ['Barcode', 'EanCode']) ||
        !await addEqualityFilter('series', const ['Series']) ||
        !await addEqualityFilter('invoiceNumber', const ['InvoiceNumber'])) {
      return;
    }
    final invoiceStatus = params['invoiceStatus'];
    if (invoiceStatus != null) {
      final statusColumn =
          _findRestColumn(columnLookup, const ['InvoiceStatus']);
      final statusCode = _invoiceStatusCode(invoiceStatus);
      if (tableName != 'Invoices' ||
          statusColumn == null ||
          statusCode == null) {
        await _writeRestBadRequest(
          request,
          'invoiceStatus must be one of Proforma, Emitida, Pagada, Reembolsado, Anulada, Devolución parcial, Devolución total, or Sustituida por F.recapitulativa',
        );
        return;
      }
      conditions.add('[$statusColumn] = ?');
      queryArgs.add(statusCode);
    }
    final taxId = params['taxId'];
    if (taxId != null) {
      if (tableName != 'Clients') {
        await _writeRestBadRequest(
            request, 'taxId is only supported for Clients');
        return;
      }
      conditions.add(
          'EXISTS (SELECT 1 FROM [Entitys] e WHERE e.[ID] = [Clients].[ID] AND e.[TaxId] = ?)');
      queryArgs.add(taxId);
    }

    final whereClause =
        conditions.isNotEmpty ? 'WHERE ${conditions.join(' AND ')}' : '';

    try {
      // Get total count
      if (isArticlesRequest) {
        LoggingUtil.debug(
          '[REST Articles][${requestId ?? 'untracked'}] Count query start '
          'where=$whereClause args=${queryArgs.length}',
        );
      }
      final countRows = await db.rawQuery(
        'SELECT COUNT(*) AS cnt FROM [$tableName] $whereClause',
        queryArgs,
      );
      final totalCount =
          int.tryParse(countRows.first['cnt']?.toString() ?? '0') ?? 0;
      if (isArticlesRequest) {
        LoggingUtil.debug(
          '[REST Articles][${requestId ?? 'untracked'}] Count query complete '
          'total=$totalCount durationMs=${DateTime.now().difference(queryStartedAt).inMilliseconds}',
        );
      }

      // Get paginated data
      if (isArticlesRequest) {
        LoggingUtil.debug(
          '[REST Articles][${requestId ?? 'untracked'}] Page query start '
          'offset=$offset limit=$limit orderBy=$validOrderBy order=$requestedOrder',
        );
      }
      final dataRows = await db.rawQuery(
        'SELECT * FROM [$tableName] $whereClause '
        'ORDER BY [$validOrderBy] $requestedOrder '
        'OFFSET $offset ROWS FETCH NEXT $limit ROWS ONLY',
        queryArgs,
      );
      if (isArticlesRequest) {
        LoggingUtil.debug(
          '[REST Articles][${requestId ?? 'untracked'}] Page query complete '
          'rows=${dataRows.length} durationMs=${DateTime.now().difference(queryStartedAt).inMilliseconds}',
        );
      }

      // If querying Invoices, enrich each row with nested child tables
      if (tableName == 'Invoices') {
        for (final row in dataRows) {
          await _enrichRestRecord(db, tableName, row);
        }
      } else if (tableName == 'Articles') {
        LoggingUtil.debug(
          '[REST Articles][${requestId ?? 'untracked'}] Enrichment start rows=${dataRows.length}',
        );
        await _enrichArticleRows(db, dataRows, requestId: requestId);
        LoggingUtil.debug(
          '[REST Articles][${requestId ?? 'untracked'}] Enrichment complete '
          'durationMs=${DateTime.now().difference(queryStartedAt).inMilliseconds}',
        );
      } else if (tableName == 'Clients') {
        for (final row in dataRows) {
          await _enrichRestRecord(db, tableName, row);
        }
      }

      final responseBody = jsonEncode({
        'table': tableName,
        'data': dataRows,
        'totalCount': totalCount,
        'offset': offset,
        'limit': limit,
        'orderBy': validOrderBy,
        'order': requestedOrder,
        if (storeFilter != null) 'filteredByStore': storeFilter,
      });
      final responseByteLength = utf8.encode(responseBody).length;
      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.json
        ..headers.contentLength = responseByteLength
        ..write(responseBody);
      await request.response.close();
      if (isArticlesRequest) {
        LoggingUtil.info(
          '[REST Articles][${requestId ?? 'untracked'}] Response sent '
          'rows=${dataRows.length} total=$totalCount bytes=$responseByteLength '
          'durationMs=${DateTime.now().difference(queryStartedAt).inMilliseconds}',
        );
      }
    } catch (e, stackTrace) {
      if (isArticlesRequest) {
        LoggingUtil.error(
          '[REST Articles][${requestId ?? 'untracked'}] Query failed '
          'durationMs=${DateTime.now().difference(queryStartedAt).inMilliseconds}',
          error: e,
          stackTrace: stackTrace,
        );
      }
      request.response
        ..statusCode = HttpStatus.internalServerError
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'error': 'Query failed', 'details': e.toString()}))
        ..close();
    }
  }

  /// GET /api/v1/data/{table}/{id} — Get a single record by ID.
  /// Optional query param: storeId (for Tier 2 tables where ID is auto-gen).
  Future<void> _apiGetRecord(
    HttpRequest request,
    DatabaseProvider db,
    String tableName,
    int id,
    Map<String, String> params,
  ) async {
    if (!_isValidRestTableName(tableName)) {
      request.response
        ..statusCode = HttpStatus.badRequest
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'error': 'Invalid table name'}))
        ..close();
      return;
    }

    try {
      final record = await _loadRestRecord(db, tableName, id);
      if (record == null) {
        request.response
          ..statusCode = HttpStatus.notFound
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'error': 'Record not found'}))
          ..close();
        return;
      }

      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'table': tableName,
          'record': record,
        }))
        ..close();
    } catch (e) {
      request.response
        ..statusCode = HttpStatus.internalServerError
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'error': 'Query failed', 'details': e.toString()}))
        ..close();
    }
  }

  /// Enriches a single Invoice row with nested child tables.
  /// FK column in child tables is [Invoice] (not [InvoiceId]).
  /// InvoiceItemModifiers links through InvoiceItems via [InvoiceItem].
  Future<List<dynamic>> _invoiceLookupIdsForRest(
    DatabaseProvider db,
    Map<String, dynamic> invoice,
    dynamic masterInvoiceId,
  ) async {
    final lookupIds = <dynamic>{masterInvoiceId};
    final parsedMasterId = int.tryParse(masterInvoiceId.toString());
    final storeId = invoice['STOREId']?.toString().trim() ?? '';
    if (parsedMasterId == null || storeId.isEmpty) {
      return lookupIds.toList(growable: false);
    }

    try {
      final rows = await db.rawQuery(
        'SELECT TOP 1 [SourceRecordId] FROM [CentralMasterRecordMap] '
        'WHERE [TableName] = ? AND [SourceSTOREId] = ? '
        'AND [MasterRecordId] = ?',
        ['Invoices', storeId, parsedMasterId],
      );
      if (rows.isNotEmpty) {
        final sourceId = int.tryParse(
          rows.first['SourceRecordId']?.toString() ?? '',
        );
        if (sourceId != null) {
          lookupIds.add(sourceId);
        }
      }
    } catch (_) {}

    return lookupIds.toList(growable: false);
  }

  Future<void> _enrichInvoiceRow(
    DatabaseProvider db,
    Map<String, dynamic> row,
    dynamic invoiceId,
  ) async {
    print(
        '[REST] Enriching Invoice ID=$invoiceId (type: ${invoiceId.runtimeType})');
    final invoiceLookupIds = await _invoiceLookupIdsForRest(
      db,
      row,
      invoiceId,
    );
    final invoicePlaceholders =
        List.filled(invoiceLookupIds.length, '?').join(', ');
    final storeId = row['STOREId']?.toString().trim() ?? '';
    final storeCondition =
        storeId.isEmpty ? '' : ' AND ([STOREId] = ? OR [STOREId] IS NULL)';
    final childQueryArgs = [
      ...invoiceLookupIds,
      if (storeId.isNotEmpty) storeId,
    ];

    // Direct children: FK column is [Invoice]
    const directChildren = [
      'InvoiceItems',
      'InvoiceTaxes',
      'InvoicePayments',
      'InvoiceRelations',
    ];
    for (final child in directChildren) {
      try {
        final childRows = await db.rawQuery(
          'SELECT * FROM [$child] WHERE [Invoice] IN '
          '($invoicePlaceholders)$storeCondition',
          childQueryArgs,
        );
        if (child == 'InvoiceItems') {
          await _enrichInvoiceItems(db, childRows);
        } else if (child == 'InvoicePayments') {
          await _enrichInvoicePayments(
            db,
            childRows,
            row['CurrencyId'] ?? row['Currency'],
          );
        }
        print('[REST] $child: ${childRows.length} rows found');
        row[child] = childRows;
      } catch (e) {
        print('[REST] Error loading $child for Invoice $invoiceId: $e');
      }
    }

    // InvoiceItemModifiers: linked via InvoiceItems.ID → InvoiceItemModifiers.InvoiceItem
    try {
      final modifierRows = await db.rawQuery(
        'SELECT m.* FROM [InvoiceItemModifiers] m '
        'INNER JOIN [InvoiceItems] i ON m.[InvoiceItem] = i.[ID] '
        'WHERE i.[Invoice] IN ($invoicePlaceholders)'
        '${storeId.isEmpty ? '' : ' AND (i.[STOREId] = ? OR i.[STOREId] IS NULL)'}',
        childQueryArgs,
      );
      print('[REST] InvoiceItemModifiers: ${modifierRows.length} rows found');
      row['InvoiceItemModifiers'] = modifierRows;
    } catch (e) {
      print(
          '[REST] Error loading InvoiceItemModifiers for Invoice $invoiceId: $e');
    }

    _replaceInvoiceCodesWithText(row);
    await _enrichInvoiceReferenceFields(db, row);
  }

  void _replaceInvoiceCodesWithText(Map<String, dynamic> invoice) {
    final typeCode = invoice['InvoiceType'];
    if (typeCode != null) {
      final typeDescription =
          invoice['InvoiceTypeDescription']?.toString().trim();
      invoice['InvoiceTypeCode'] = typeCode;
      invoice['InvoiceType'] =
          typeDescription == null || typeDescription.isEmpty
              ? _invoiceTypeText(typeCode)
              : typeDescription;
    }

    final statusCode = invoice['InvoiceStatus'];
    if (statusCode != null) {
      final statusDescription =
          invoice['InvoiceStatusDescription']?.toString().trim();
      invoice['InvoiceStatusCode'] = statusCode;
      invoice['InvoiceStatus'] =
          statusDescription == null || statusDescription.isEmpty
              ? _invoiceStatusText(statusCode)
              : statusDescription;
    }
  }

  String _invoiceStatusText(dynamic code) {
    switch (code.toString().trim().toLowerCase()) {
      case '0':
      case 'proforma':
        return 'Proforma';
      case '1':
      case 'issued':
        return 'Emitida';
      case '2':
      case 'paid':
        return 'Pagada';
      case '3':
      case 'refunded':
        return 'Reembolsado';
      case '4':
      case 'anulled':
        return 'Anulada';
      case '5':
      case 'refundpartial':
        return 'Devolución parcial';
      case '6':
      case 'refundtotal':
        return 'Devolución total';
      case '7':
      case 'substituted':
        return 'Sustituida por F.recapitulativa';
      default:
        return 'Estado desconocido (código $code)';
    }
  }

  String _invoiceTypeText(dynamic code) {
    switch (code.toString().trim().toUpperCase()) {
      case '1':
      case 'F1':
        return 'F1 Factura';
      case '2':
      case 'F2':
        return 'F2 Factura Simplificada';
      case '3':
      case 'F3':
        return 'F3 Factura emitida en sustitución de facturas simplificadas';
      case '4':
      case 'R1':
        return 'R1 Factura Rectificativa (art. 80 Uno Dos y Seis LIVA)';
      case '5':
      case 'R2':
        return 'R2 Factura Rectificativa (art. 80.3)';
      case '6':
      case 'R3':
        return 'R3 Factura Rectificativa (art. 80.4)';
      case '7':
      case 'R4':
        return 'R4 Factura Rectificativa (Resto)';
      case '8':
      case 'R5':
        return 'R5 Factura Rectificativa en facturas simplificadas';
      default:
        return 'Tipo de factura desconocido (código $code)';
    }
  }

  int? _invoiceStatusCode(String value) {
    switch (value.trim().toLowerCase()) {
      case '0':
      case 'proforma':
        return 0;
      case '1':
      case 'emitida':
        return 1;
      case '2':
      case 'pagada':
      case 'paid':
        return 2;
      case '3':
      case 'reembolsado':
      case 'refunded':
        return 3;
      case '4':
      case 'anulada':
      case 'anulled':
        return 4;
      case '5':
      case 'devolución parcial':
      case 'refundpartial':
        return 5;
      case '6':
      case 'devolución total':
      case 'refundtotal':
        return 6;
      case '7':
      case 'sustituida por f.recapitulativa':
      case 'substituted':
        return 7;
      default:
        return null;
    }
  }

  Future<void> _enrichInvoiceReferenceFields(
    DatabaseProvider db,
    Map<String, dynamic> invoice,
  ) async {
    await _addReferenceDescription(
      db: db,
      target: invoice,
      foreignKey: invoice['Company'],
      table: 'Company',
      descriptionColumn: 'Name',
      descriptionField: 'CompanyDescription',
    );
    await _addReferenceDescription(
      db: db,
      target: invoice,
      foreignKey: invoice['PointOfSales'],
      table: 'PointOfSales',
      descriptionColumn: 'Name',
      descriptionField: 'PointOfSalesDescription',
    );
    await _enrichInvoiceClient(db, invoice);

    final currencyCode = invoice['CurrencyId'] ?? invoice['Currency'];
    if (currencyCode == null || currencyCode.toString().trim().isEmpty) {
      return;
    }
    try {
      final rows = await db.rawQuery(
        'SELECT [Name], [Symbol] FROM [Currencies] WHERE [IsoCode] = ?',
        [currencyCode],
      );
      if (rows.isEmpty) return;
      final currency = rows.first;
      final name = currency['Name']?.toString().trim();
      final symbol = currency['Symbol']?.toString().trim();
      if (name != null && name.isNotEmpty) {
        invoice['CurrencyDescription'] = name;
      }
      if (invoice['Currency'] == null ||
          invoice['Currency'].toString().trim().isEmpty) {
        invoice['Currency'] = currencyCode;
      }
      if (symbol != null && symbol.isNotEmpty) {
        invoice['CurrencySymbol'] = symbol;
      }
    } catch (_) {}
  }

  Future<void> _enrichInvoiceClient(
    DatabaseProvider db,
    Map<String, dynamic> invoice,
  ) async {
    final clientId = invoice['Client'];
    if (clientId == null || clientId.toString().trim().isEmpty) return;
    try {
      final rows = await db.rawQuery(
        'SELECT [Name], [TaxId], [TaxAddress] FROM [Entitys] WHERE [ID] = ?',
        [clientId],
      );
      if (rows.isEmpty) return;
      final client = rows.first;
      final name = client['Name']?.toString().trim();
      final taxId = client['TaxId']?.toString().trim();
      final address = client['TaxAddress']?.toString().trim();
      if (name != null && name.isNotEmpty) {
        invoice['ClientDescription'] = name;
        if (invoice['ClientName'] == null ||
            invoice['ClientName'].toString().trim().isEmpty) {
          invoice['ClientName'] = name;
        }
      }
      if ((invoice['ClientVATNumber'] == null ||
              invoice['ClientVATNumber'].toString().trim().isEmpty) &&
          taxId != null &&
          taxId.isNotEmpty) {
        invoice['ClientVATNumber'] = taxId;
      }
      if ((invoice['ClientAddress'] == null ||
              invoice['ClientAddress'].toString().trim().isEmpty) &&
          address != null &&
          address.isNotEmpty) {
        invoice['ClientAddress'] = address;
      }
    } catch (_) {}
  }

  Future<void> _enrichInvoiceItems(
    DatabaseProvider db,
    List<Map<String, dynamic>> items,
  ) async {
    for (final item in items) {
      _replaceInvoiceItemStatusWithText(item);
      final hasUnitOfMeasure =
          item['UnitOfMeasure']?.toString().trim().isNotEmpty == true;
      if (!hasUnitOfMeasure) {
        item['UnitOfMeasure'] = 'Unidad';
      }
      final itemId = item['ItemId'];
      if (itemId == null || itemId.toString().trim().isEmpty) continue;
      try {
        final rows = await db.rawQuery(
          'SELECT p.[Description], p.[ProductCode], p.[Barcode], '
          'u.[Name] AS [UnitName], u.[Unity] AS [UnitCode] '
          'FROM [ProductItem] p '
          'LEFT JOIN [Articles] a ON a.[ID] = p.[Article] '
          'LEFT JOIN [ArticleUnits] u ON u.[ID] = a.[Units] '
          'WHERE p.[ID] = ?',
          [itemId],
        );
        if (rows.isEmpty) continue;
        final product = rows.first;
        final description = product['Description']?.toString().trim();
        final productCode = product['ProductCode']?.toString().trim();
        final barcode = product['Barcode']?.toString().trim();
        final unitName = product['UnitName']?.toString().trim();
        final unitCode = product['UnitCode']?.toString().trim();
        if (description != null && description.isNotEmpty) {
          item['ItemDescription'] = description;
          if (item['Description'] == null ||
              item['Description'].toString().trim().isEmpty) {
            item['Description'] = description;
          }
        }
        if (productCode != null && productCode.isNotEmpty) {
          item['ProductCode'] = productCode;
        }
        if (barcode != null && barcode.isNotEmpty) {
          item['Barcode'] = barcode;
        }
        final unit = unitName?.isNotEmpty == true ? unitName : unitCode;
        if (!hasUnitOfMeasure && unit != null && unit.isNotEmpty) {
          item['UnitOfMeasure'] = unit;
        }
      } catch (_) {}
    }
  }

  void _replaceInvoiceItemStatusWithText(Map<String, dynamic> item) {
    final statusCode = item['ItemStatus'];
    if (statusCode == null) return;
    item['ItemStatusCode'] = statusCode;
    switch (statusCode.toString().trim().toLowerCase()) {
      case '0':
      case 'active':
        item['ItemStatus'] = 'Activo';
        break;
      case '1':
      case 'refunded':
        item['ItemStatus'] = 'Reembolsado';
        break;
      case '2':
      case 'anulled':
        item['ItemStatus'] = 'Anulado';
        break;
      default:
        item['ItemStatus'] =
            'Estado de línea desconocido (código $statusCode)';
    }
  }

  Future<void> _addReferenceDescription({
    required DatabaseProvider db,
    required Map<String, dynamic> target,
    required dynamic foreignKey,
    required String table,
    required String descriptionColumn,
    required String descriptionField,
  }) async {
    if (foreignKey == null || foreignKey.toString().trim().isEmpty) return;
    try {
      final rows = await db.rawQuery(
        'SELECT [$descriptionColumn] AS [Description] FROM [$table] WHERE [ID] = ?',
        [foreignKey],
      );
      final description =
          rows.isEmpty ? null : rows.first['Description']?.toString().trim();
      if (description != null && description.isNotEmpty) {
        target[descriptionField] = description;
      }
    } catch (_) {}
  }

  Future<void> _enrichInvoicePayments(
    DatabaseProvider db,
    List<Map<String, dynamic>> payments,
    dynamic invoiceCurrency,
  ) async {
    for (final payment in payments) {
      final paymentResultId = payment['PaymentResult'];
      if (paymentResultId == null ||
          paymentResultId.toString().trim().isEmpty) {
        continue;
      }

      try {
        final resultRows = await db.rawQuery(
          'SELECT [Amount], [Success], [PaymentMethodType], [TransactionReference], '
          '[AuthorizationCode], [CardType] FROM [PaymentResult] WHERE [ID] = ?',
          [paymentResultId],
        );
        if (resultRows.isEmpty) continue;

        final result = resultRows.first;
        final transactionReference = result['TransactionReference'];
        final refundedAmount = await _refundedAmountForTransaction(
          db,
          transactionReference,
        );
        if (refundedAmount != null && refundedAmount > 0) {
          payment['Amount'] = refundedAmount;
        } else if (_isZeroRestAmount(payment['Amount']) &&
            result['Amount'] != null) {
          payment['Amount'] = result['Amount'];
        }
        payment['PaymentResultSuccess'] = result['Success'];
        payment['PaymentMethodType'] = result['PaymentMethodType'];
        payment['TransactionReference'] = transactionReference;
        payment['AuthorizationCode'] = result['AuthorizationCode'];
        payment['CardType'] = result['CardType'];

        final paymentMethodType = result['PaymentMethodType'];
        if (paymentMethodType == null) continue;
        final methodRows = await db.rawQuery(
          'SELECT [Description] FROM [PaymentMethods] '
          'WHERE [PaymentMethodType] = ? '
          'AND ([Currency] = ? OR [Currency] IS NULL)',
          [paymentMethodType, invoiceCurrency],
        );
        final descriptions = methodRows
            .map((row) => row['Description']?.toString().trim())
            .whereType<String>()
            .where((description) => description.isNotEmpty)
            .toSet();
        if (descriptions.length == 1) {
          payment['PaymentMethodDescription'] = descriptions.single;
        }
      } catch (_) {}
    }
  }

  Future<num?> _refundedAmountForTransaction(
    DatabaseProvider db,
    dynamic transactionReference,
  ) async {
    final originalTransactionId = transactionReference?.toString().trim();
    if (originalTransactionId == null || originalTransactionId.isEmpty) {
      return null;
    }

    try {
      final rows = await db.rawQuery(
        'SELECT [rq].[Amount] AS [RequestedAmount], '
        'MAX(CASE WHEN [rr].[Success] = 1 THEN [rr].[Amount] END) '
        'AS [RefundedAmount] '
        'FROM [RefundRequest] rq '
        'LEFT JOIN [RefundResult] rr '
        'ON [rq].[ID] = [rr].[RefundRequest] '
        'WHERE [rq].[OriginalTransactionId] = ? '
        'OR [rq].[TransactionReference] = ? '
        'GROUP BY [rq].[ID], [rq].[Amount]',
        [originalTransactionId, originalTransactionId],
      );
      num? total;
      for (final row in rows) {
        final resultAmount =
            num.tryParse(row['RefundedAmount']?.toString() ?? '');
        final requestedAmount =
            num.tryParse(row['RequestedAmount']?.toString() ?? '');
        final amount = resultAmount != null && resultAmount > 0
            ? resultAmount
            : requestedAmount;
        if (amount != null) {
          total = (total ?? 0) + amount;
        }
      }
      return total;
    } catch (_) {
      return null;
    }
  }

  bool _isZeroRestAmount(dynamic value) {
    final amount = num.tryParse(value?.toString() ?? '');
    return amount == null || amount == 0;
  }

  Future<List<Map<String, dynamic>>> _queryRestRowsByIds(
    DatabaseProvider db, {
    required Iterable<dynamic> ids,
    required String sqlBeforeIn,
    String sqlAfterIn = '',
    String operation = 'article batch query',
    String? requestId,
  }) async {
    final distinctIds = <String, dynamic>{};
    for (final id in ids) {
      if (id == null || id.toString().trim().isEmpty) continue;
      distinctIds[id.toString()] = id;
    }
    if (distinctIds.isEmpty) return const <Map<String, dynamic>>[];

    final values = distinctIds.values.toList(growable: false);
    final rows = <Map<String, dynamic>>[];
    final logPrefix = '[REST Articles][${requestId ?? 'untracked'}]';
    for (var offset = 0; offset < values.length; offset += 900) {
      final chunk = values.skip(offset).take(900).toList(growable: false);
      final placeholders = List.filled(chunk.length, '?').join(', ');
      final startedAt = DateTime.now();
      LoggingUtil.debug(
        '$logPrefix $operation start offset=$offset ids=${chunk.length}',
      );
      try {
        final batchRows = await db.rawQuery(
          '$sqlBeforeIn ($placeholders)$sqlAfterIn',
          chunk,
        );
        rows.addAll(batchRows);
        LoggingUtil.debug(
          '$logPrefix $operation complete offset=$offset rows=${batchRows.length} '
          'durationMs=${DateTime.now().difference(startedAt).inMilliseconds}',
        );
      } catch (e, stackTrace) {
        LoggingUtil.warning(
          '$logPrefix $operation failed offset=$offset ids=${chunk.length}',
          error: e,
          stackTrace: stackTrace,
        );
        rethrow;
      }
    }
    return rows;
  }

  Future<Map<String, String>> _loadRestDescriptionsByIds(
    DatabaseProvider db, {
    required String table,
    required String descriptionColumn,
    required Iterable<dynamic> ids,
    String? requestId,
  }) async {
    try {
      final rows = await _queryRestRowsByIds(
        db,
        ids: ids,
        sqlBeforeIn:
            'SELECT [ID], [$descriptionColumn] AS [Description] FROM [$table] WHERE [ID] IN',
        operation: 'Load $table descriptions',
        requestId: requestId,
      );
      return {
        for (final row in rows)
          if (row['ID'] != null && row['Description'] != null)
            row['ID'].toString(): row['Description'].toString(),
      };
    } catch (_) {
      return const <String, String>{};
    }
  }

  Future<void> _enrichArticleRows(
    DatabaseProvider db,
    List<Map<String, dynamic>> rows, {
    String? requestId,
  }) async {
    if (rows.isEmpty) return;

    final articleIds = rows.map((row) => row['ID']);
    final categoryDescriptions = await _loadRestDescriptionsByIds(
      db,
      table: 'ArticleCategory',
      descriptionColumn: 'Description',
      ids: rows.expand((row) => [
            row['Category'],
            row['Family'],
            row['SubFamily'],
          ]),
      requestId: requestId,
    );
    final taxDescriptions = await _loadRestDescriptionsByIds(
      db,
      table: 'TaxTypes',
      descriptionColumn: 'Name',
      ids: rows.map((row) => row['Tax']),
      requestId: requestId,
    );
    final taxCategoryDescriptions = await _loadRestDescriptionsByIds(
      db,
      table: 'TaxCategories',
      descriptionColumn: 'Description',
      ids: rows.map((row) => row['TaxCategory']),
      requestId: requestId,
    );

    final productItemsByArticle = <String, List<Map<String, dynamic>>>{};
    try {
      final productItems = await _queryRestRowsByIds(
        db,
        ids: articleIds,
        sqlBeforeIn: 'SELECT * FROM [ProductItem] WHERE [Article] IN',
        operation: 'Load ProductItem rows',
        requestId: requestId,
      );
      for (final productItem in productItems) {
        final article = productItem['Article'];
        if (article != null) {
          productItemsByArticle
              .putIfAbsent(article.toString(), () => <Map<String, dynamic>>[])
              .add(productItem);
        }
      }
    } catch (_) {}

    final articleRestaurantsByArticle = <String, Map<String, dynamic>>{};
    try {
      final articleRestaurants = await _queryRestRowsByIds(
        db,
        ids: articleIds,
        sqlBeforeIn: 'SELECT * FROM [ArticleRestaurant] WHERE [ID] IN',
        operation: 'Load ArticleRestaurant rows',
        requestId: requestId,
      );
      for (final articleRestaurant in articleRestaurants) {
        final article = articleRestaurant['ID'];
        if (article != null) {
          articleRestaurantsByArticle[article.toString()] = articleRestaurant;
        }
      }
    } catch (_) {}

    final allergensByArticle = <String, List<Map<String, dynamic>>>{};
    try {
      final allergens = await _queryRestRowsByIds(
        db,
        ids: articleIds,
        sqlBeforeIn:
            'SELECT a.*, j.[Articles] AS [__ArticleId] FROM [Allergen] a '
            'INNER JOIN [ArticleRestaurantArticles_AllergenAllergens] j '
            'ON a.[ID] = j.[Allergens] WHERE j.[Articles] IN',
        operation: 'Load article allergen rows',
        requestId: requestId,
      );
      for (final allergen in allergens) {
        final article = allergen['__ArticleId'];
        final cleanAllergen = Map<String, dynamic>.from(allergen)
          ..remove('__ArticleId');
        if (article != null) {
          allergensByArticle
              .putIfAbsent(article.toString(), () => <Map<String, dynamic>>[])
              .add(cleanAllergen);
        }
      }
    } catch (_) {}

    final groupModifiersByArticle = <String, List<Map<String, dynamic>>>{};
    final groupModifierIds = <dynamic>[];
    try {
      final groupModifiers = await _queryRestRowsByIds(
        db,
        ids: articleIds,
        sqlBeforeIn: 'SELECT gm.*, j.[Articles] AS [__ArticleId] '
            'FROM [ArticleGroupModifier] gm '
            'INNER JOIN [ArticleRestaurantArticles_ArticleGroupModifierArticleGroupModifiers] j '
            'ON gm.[ID] = j.[ArticleGroupModifiers] '
            'WHERE j.[Articles] IN',
        operation: 'Load article group modifier rows',
        requestId: requestId,
      );
      for (final groupModifier in groupModifiers) {
        final article = groupModifier['__ArticleId'];
        final cleanGroupModifier = Map<String, dynamic>.from(groupModifier)
          ..remove('__ArticleId');
        final groupModifierId = cleanGroupModifier['ID'];
        if (groupModifierId != null) groupModifierIds.add(groupModifierId);
        if (article != null) {
          groupModifiersByArticle
              .putIfAbsent(article.toString(), () => <Map<String, dynamic>>[])
              .add(cleanGroupModifier);
        }
      }
    } catch (_) {}

    final modifierItemsByGroup = <String, List<Map<String, dynamic>>>{};
    try {
      final modifierItems = await _queryRestRowsByIds(
        db,
        ids: groupModifierIds,
        sqlBeforeIn:
            'SELECT * FROM [ArticleModifierItem] WHERE [ArticleGroupModifier] IN',
        operation: 'Load ArticleModifierItem rows',
        requestId: requestId,
      );
      for (final modifierItem in modifierItems) {
        final groupModifier = modifierItem['ArticleGroupModifier'];
        if (groupModifier != null) {
          modifierItemsByGroup
              .putIfAbsent(
                  groupModifier.toString(), () => <Map<String, dynamic>>[])
              .add(modifierItem);
        }
      }
    } catch (_) {}

    for (final row in rows) {
      final articleKey = row['ID']?.toString();
      final category = row['Category']?.toString();
      final family = row['Family']?.toString();
      final subFamily = row['SubFamily']?.toString();
      final tax = row['Tax']?.toString();
      final taxCategory = row['TaxCategory']?.toString();
      if (category != null && categoryDescriptions[category] != null) {
        row['CategoryDescription'] = categoryDescriptions[category];
      }
      if (family != null && categoryDescriptions[family] != null) {
        row['FamilyDescription'] = categoryDescriptions[family];
      }
      if (subFamily != null && categoryDescriptions[subFamily] != null) {
        row['SubFamilyDescription'] = categoryDescriptions[subFamily];
      }
      if (tax != null && taxDescriptions[tax] != null) {
        row['TaxDescription'] = taxDescriptions[tax];
      }
      if (taxCategory != null && taxCategoryDescriptions[taxCategory] != null) {
        row['TaxCategoryDescription'] = taxCategoryDescriptions[taxCategory];
      }

      row['ProductItem'] =
          productItemsByArticle[articleKey] ?? <Map<String, dynamic>>[];
      row['ArticleRestaurant'] = articleRestaurantsByArticle[articleKey];
      row['Allergens'] =
          allergensByArticle[articleKey] ?? <Map<String, dynamic>>[];
      final groupModifiers =
          groupModifiersByArticle[articleKey] ?? <Map<String, dynamic>>[];
      for (final groupModifier in groupModifiers) {
        final groupModifierId = groupModifier['ID'];
        groupModifier['ArticleModifierItems'] = groupModifierId == null
            ? <Map<String, dynamic>>[]
            : modifierItemsByGroup[groupModifierId.toString()] ??
                <Map<String, dynamic>>[];
      }
      row['ArticleGroupModifiers'] = groupModifiers;
    }
  }

  /// Enriches a single Article row with nested related data.
  /// Structure: Article → ProductItem, ArticleRestaurant, Allergens, ArticleModifierItems.
  Future<void> _enrichArticleRow(
    DatabaseProvider db,
    Map<String, dynamic> row,
    dynamic articleId,
  ) async {
    await _addReferenceDescription(
      db: db,
      target: row,
      foreignKey: row['Category'],
      table: 'ArticleCategory',
      descriptionColumn: 'Description',
      descriptionField: 'CategoryDescription',
    );
    await _addReferenceDescription(
      db: db,
      target: row,
      foreignKey: row['Family'],
      table: 'ArticleCategory',
      descriptionColumn: 'Description',
      descriptionField: 'FamilyDescription',
    );
    await _addReferenceDescription(
      db: db,
      target: row,
      foreignKey: row['SubFamily'],
      table: 'ArticleCategory',
      descriptionColumn: 'Description',
      descriptionField: 'SubFamilyDescription',
    );
    await _addReferenceDescription(
      db: db,
      target: row,
      foreignKey: row['Tax'],
      table: 'TaxTypes',
      descriptionColumn: 'Name',
      descriptionField: 'TaxDescription',
    );
    await _addReferenceDescription(
      db: db,
      target: row,
      foreignKey: row['TaxCategory'],
      table: 'TaxCategories',
      descriptionColumn: 'Description',
      descriptionField: 'TaxCategoryDescription',
    );

    // ProductItem: FK is ProductItem.Article → Articles.ID
    try {
      final productItems = await db.rawQuery(
        'SELECT * FROM [ProductItem] WHERE [Article] = ?',
        [articleId],
      );
      row['ProductItem'] = productItems;
    } catch (_) {}

    // ArticleRestaurant: shared PK (ArticleRestaurant.ID = Articles.ID)
    try {
      final artRest = await db.rawQuery(
        'SELECT * FROM [ArticleRestaurant] WHERE [ID] = ?',
        [articleId],
      );
      row['ArticleRestaurant'] = artRest.isNotEmpty ? artRest.first : null;
    } catch (_) {}

    // Allergens via junction table ArticleRestaurantArticles_AllergenAllergens
    try {
      final allergens = await db.rawQuery(
        'SELECT a.* FROM [Allergen] a '
        'INNER JOIN [ArticleRestaurantArticles_AllergenAllergens] j '
        'ON a.[ID] = j.[Allergens] '
        'WHERE j.[Articles] = ?',
        [articleId],
      );
      row['Allergens'] = allergens;
    } catch (_) {}

    // ArticleModifierItems via ArticleGroupModifier junction
    // First get the group modifiers linked to this article
    try {
      final groupModifiers = await db.rawQuery(
        'SELECT gm.* FROM [ArticleGroupModifier] gm '
        'INNER JOIN [ArticleRestaurantArticles_ArticleGroupModifierArticleGroupModifiers] j '
        'ON gm.[ID] = j.[ArticleGroupModifiers] '
        'WHERE j.[Articles] = ?',
        [articleId],
      );
      // For each group modifier, load its modifier items
      for (final gm in groupModifiers) {
        final gmId = gm['ID'];
        if (gmId == null) continue;
        try {
          final items = await db.rawQuery(
            'SELECT * FROM [ArticleModifierItem] WHERE [ArticleGroupModifier] = ?',
            [gmId],
          );
          gm['ArticleModifierItems'] = items;
        } catch (_) {}
      }
      row['ArticleGroupModifiers'] = groupModifiers;
    } catch (_) {}
  }

  /// Enriches a Client row with data from the Entitys table (shared PK).
  Future<void> _enrichClientRow(
    DatabaseProvider db,
    Map<String, dynamic> row,
    dynamic clientId,
  ) async {
    try {
      final entityRows = await db.rawQuery(
        'SELECT * FROM [Entitys] WHERE [ID] = ?',
        [clientId],
      );
      if (entityRows.isNotEmpty) {
        // Merge Entity fields directly into the Client row
        final entity = entityRows.first;
        for (final entry in entity.entries) {
          if (entry.key != 'ID') {
            row[entry.key] = entry.value;
          }
        }
      }
    } catch (_) {}
  }

  // ==================== OpenAPI Spec ====================

  /// Builds an OpenAPI 3.0.3 specification for the REST API.
  Map<String, dynamic> _buildOpenApiSpec({String publicPrefix = ''}) {
    const resources = CentralServerManager.availableResources;
    const invoiceChildren = CentralServerManager.invoiceChildTables;

    final paths = <String, dynamic>{};

    for (final res in resources) {
      final isInvoice = res == 'Invoices';

      // Collection endpoint: /api/v1/data/{Resource}
      paths['/api/v1/data/$res'] = {
        'get': {
          'tags': [res],
          'summary': 'List $res',
          'description': 'Query $res with pagination and optional filtering.'
              '${isInvoice ? ' Each Invoice includes nested child tables: ${invoiceChildren.join(", ")}.' : ''}',
          'parameters': [
            _qParam('storeId', 'Filter by STOREId (if column exists)', false),
            _qParam('offset', 'Pagination offset (default 0)', false),
            _qParam(
              'limit',
              'Page size 1-1000 (default ${res == 'Articles' ? 30 : 100})',
              false,
            ),
            _qParam('from', 'ISO 8601 lower date bound', false),
            _qParam(
                'to',
                'ISO 8601 upper date bound; a date-only value includes the entire day',
                false),
            _qParam('sinceId', 'Exclusive numeric ID cursor', false),
            _qParam(
                'modifiedSince',
                'Exclusive ISO 8601 timestamp; Invoices use IssueDate, other resources use a modification column',
                false),
            _qParam('articleCode',
                'Exact ArticleCode or ArticleId match when supported', false),
            _qParam('barcode', 'Exact Barcode or EanCode match when supported',
                false),
            _qParam('taxId', 'Exact Entitys.TaxId match for Clients', false),
            _qParam('series', 'Exact invoice series match', false),
            _qParam('invoiceNumber', 'Exact invoice number match', false),
            _qParam('invoiceStatus', 'Exact invoice status match', false),
            _qParam('orderBy', 'Column name to order by (default ID)', false),
            _qParam('order', 'asc or desc (default asc)', false),
          ],
          'responses': {
            '200': {
              'description': 'Paginated list of records',
              'content': {
                'application/json': {
                  'schema': {
                    'type': 'object',
                    'properties': {
                      'table': {'type': 'string', 'example': res},
                      'data': {
                        'type': 'array',
                        'items': {'\$ref': '#/components/schemas/${res}Record'},
                      },
                      'totalCount': {'type': 'integer'},
                      'offset': {'type': 'integer'},
                      'limit': {'type': 'integer'},
                      'orderBy': {'type': 'string'},
                      'order': {
                        'type': 'string',
                        'enum': ['ASC', 'DESC']
                      },
                    },
                  },
                },
              },
            },
            '400': {
              'description': 'Unknown, invalid, or unsupported query parameter',
            },
            '401': {'\$ref': '#/components/responses/Unauthorized'},
            '403': {'\$ref': '#/components/responses/Forbidden'},
            '404': {'\$ref': '#/components/responses/NotFound'},
          },
          'security': [
            {'BearerAuth': []}
          ],
        },
        'post': {
          'tags': [res],
          'summary': 'Create $res',
          'description':
              'Create a new $res record. Access requires POST permission for this resource. The write is queued for downstream data_sync fan-out. Non-reference resources must include storeId/STOREId or targetStoreId.',
          'parameters': [
            _qParam(
              'targetStoreIds',
              'Optional comma-separated target stores for reference-data fan-out',
              false,
            ),
            _qParam(
              'targetStoreId',
              'Required target store for non-reference writes when STOREId is not in the body',
              false,
            ),
          ],
          'requestBody': {
            'required': true,
            'content': {
              'application/json': {
                'schema': {'\$ref': '#/components/schemas/${res}RecordWrite'},
              },
            },
          },
          'responses': {
            '201': {
              'description': 'Created record',
              'content': {
                'application/json': {
                  'schema': {
                    'type': 'object',
                    'properties': {
                      'table': {'type': 'string', 'example': res},
                      'id': {'type': 'integer'},
                      'record': {'\$ref': '#/components/schemas/${res}Record'},
                      if (res == 'Articles')
                        'productItemFanout': {
                          'type': 'array',
                          'items': {'type': 'object'},
                        },
                    },
                  },
                },
              },
            },
            '400': {'\$ref': '#/components/responses/BadRequest'},
            '401': {'\$ref': '#/components/responses/Unauthorized'},
            '403': {'\$ref': '#/components/responses/Forbidden'},
          },
          'security': [
            {'BearerAuth': []}
          ],
        },
      };

      // Single record endpoint: /api/v1/data/{Resource}/{id}
      paths['/api/v1/data/$res/{id}'] = {
        'get': {
          'tags': [res],
          'summary': 'Get single $res by ID',
          'description': 'Returns a single record from $res by its primary key.'
              '${isInvoice ? ' Includes nested child tables: ${invoiceChildren.join(", ")}.' : ''}',
          'parameters': [
            {
              'name': 'id',
              'in': 'path',
              'required': true,
              'schema': {'type': 'integer'},
              'description': 'Primary key (ID) of the record',
            },
          ],
          'responses': {
            '200': {
              'description': 'Single record',
              'content': {
                'application/json': {
                  'schema': {
                    'type': 'object',
                    'properties': {
                      'table': {'type': 'string', 'example': res},
                      'record': {'\$ref': '#/components/schemas/${res}Record'},
                    },
                  },
                },
              },
            },
            '401': {'\$ref': '#/components/responses/Unauthorized'},
            '403': {'\$ref': '#/components/responses/Forbidden'},
            '404': {'\$ref': '#/components/responses/NotFound'},
          },
          'security': [
            {'BearerAuth': []}
          ],
        },
        'put': {
          'tags': [res],
          'summary': 'Update $res by ID',
          'description':
              'Update a $res record by primary key. Access requires PUT permission for this resource. The write is queued for downstream data_sync fan-out. Non-reference resources must include storeId/STOREId or targetStoreId when the row does not already contain STOREId.',
          'parameters': [
            {
              'name': 'id',
              'in': 'path',
              'required': true,
              'schema': {'type': 'integer'},
              'description': 'Primary key (ID) of the record',
            },
            _qParam(
              'targetStoreIds',
              'Optional comma-separated target stores for reference-data fan-out',
              false,
            ),
            _qParam(
              'targetStoreId',
              'Required target store for non-reference writes when STOREId is not in the row/body',
              false,
            ),
          ],
          'requestBody': {
            'required': true,
            'content': {
              'application/json': {
                'schema': {'\$ref': '#/components/schemas/${res}RecordWrite'},
              },
            },
          },
          'responses': {
            '200': {
              'description': 'Updated record',
              'content': {
                'application/json': {
                  'schema': {
                    'type': 'object',
                    'properties': {
                      'table': {'type': 'string', 'example': res},
                      'id': {'type': 'integer'},
                      'record': {'\$ref': '#/components/schemas/${res}Record'},
                    },
                  },
                },
              },
            },
            '400': {'\$ref': '#/components/responses/BadRequest'},
            '401': {'\$ref': '#/components/responses/Unauthorized'},
            '403': {'\$ref': '#/components/responses/Forbidden'},
            '404': {'\$ref': '#/components/responses/NotFound'},
          },
          'security': [
            {'BearerAuth': []}
          ],
        },
        'delete': {
          'tags': [res],
          'summary': 'Delete $res by ID',
          'description':
              'Delete a $res record by primary key. Access requires DELETE permission for this resource. The delete is queued for downstream data_sync fan-out. Non-reference resources must include targetStoreId when the row does not contain STOREId.',
          'parameters': [
            {
              'name': 'id',
              'in': 'path',
              'required': true,
              'schema': {'type': 'integer'},
              'description': 'Primary key (ID) of the record',
            },
            _qParam(
              'targetStoreIds',
              'Optional comma-separated target stores for reference-data fan-out',
              false,
            ),
            _qParam(
              'targetStoreId',
              'Required target store for non-reference deletes when STOREId is not in the row',
              false,
            ),
          ],
          'responses': {
            '200': {
              'description': 'Delete result',
              'content': {
                'application/json': {
                  'schema': {
                    'type': 'object',
                    'properties': {
                      'table': {'type': 'string', 'example': res},
                      'id': {'type': 'integer'},
                      'deleted': {'type': 'boolean'},
                    },
                  },
                },
              },
            },
            '401': {'\$ref': '#/components/responses/Unauthorized'},
            '403': {'\$ref': '#/components/responses/Forbidden'},
            '404': {'\$ref': '#/components/responses/NotFound'},
          },
          'security': [
            {'BearerAuth': []}
          ],
        },
      };
    }

    // Swagger spec endpoint itself (no auth)
    paths['/api/v1/swagger.json'] = {
      'get': {
        'tags': ['Documentation'],
        'summary': 'OpenAPI specification',
        'description':
            'Returns this OpenAPI 3.0 JSON specification. No authentication required.',
        'responses': {
          '200': {
            'description': 'OpenAPI JSON',
            'content': {
              'application/json': {
                'schema': {'type': 'object'}
              }
            },
          },
        },
        'security': [],
      },
    };

    paths['/api/v1/contract'] = {
      'get': {
        'tags': ['Documentation'],
        'summary': 'Contract metadata',
        'description':
            'Returns the current contract version and compatibility policy. Requires a valid REST API key but no resource permission.',
        'responses': {
          '200': {
            'description': 'Contract metadata',
            'content': {
              'application/json': {
                'schema': {
                  'type': 'object',
                  'properties': {
                    'contractVersion': {'type': 'string', 'example': '1.1.0'},
                    'openApiVersion': {'type': 'string', 'example': '3.0.3'},
                    'openApiUrl': {'type': 'string'},
                    'deprecationPolicy': {'type': 'string'},
                    'transportSecurityWarning': {'type': 'boolean'},
                  },
                },
              },
            },
          },
          '401': {'\$ref': '#/components/responses/Unauthorized'},
        },
        'security': [
          {'BearerAuth': []}
        ],
      },
    };

    return {
      'openapi': '3.0.3',
      'info': {
        'title': 'Central REST API',
        'description':
            'REST API for external ERP / BI integration with the Central sync server. '
                'Each API key is scoped to a single client and grants access only to that client\'s database. '
                'Available resources: ${resources.join(", ")}. '
                'Invoices automatically include nested child tables: ${invoiceChildren.join(", ")}.',
        'version': '1.0.0',
        'contact': {'name': 'Central Server'},
      },
      'servers': [
        {
          'url': publicPrefix.isEmpty ? '/' : publicPrefix,
          'description': 'Client "$clientId" sync server',
        },
      ],
      'paths': paths,
      'components': {
        'securitySchemes': {
          'BearerAuth': {
            'type': 'http',
            'scheme': 'bearer',
            'description': 'Use a REST API key (RK-...) as a Bearer token. '
                'In Swagger UI, paste only the raw key value without the word "Bearer". '
                'REST API keys have configurable per-resource permissions (GET/POST/PUT/DELETE). '
                'The X-API-Key header is also accepted for non-Swagger clients.',
          },
        },
        'schemas': {
          for (final resource in resources)
            '${resource}Record': _restResourceSchema(resource, writable: false),
          for (final resource in resources)
            '${resource}RecordWrite':
                _restResourceSchema(resource, writable: true),
          'Error': {
            'type': 'object',
            'properties': {
              'error': {'type': 'string'},
              'detail': {'type': 'string'},
            },
          },
        },
        'responses': {
          'BadRequest': {
            'description': 'Invalid request body or parameters',
            'content': {
              'application/json': {
                'schema': {'\$ref': '#/components/schemas/Error'},
                'example': {
                  'error': 'Request body does not contain any writable columns'
                },
              },
            },
          },
          'Unauthorized': {
            'description': 'Invalid or missing API key',
            'content': {
              'application/json': {
                'schema': {'\$ref': '#/components/schemas/Error'},
                'example': {'error': 'Invalid or missing API key'},
              },
            },
          },
          'Forbidden': {
            'description':
                'API key does not have permission for this operation',
            'content': {
              'application/json': {
                'schema': {'\$ref': '#/components/schemas/Error'},
                'example': {
                  'error': 'Forbidden',
                  'detail': 'Your API key does not have GET access to "Sales".',
                },
              },
            },
          },
          'NotFound': {
            'description': 'Resource or record not found',
            'content': {
              'application/json': {
                'schema': {'\$ref': '#/components/schemas/Error'},
                'example': {'error': 'Record not found'},
              },
            },
          },
        },
      },
      'tags': [
        for (final res in resources)
          {'name': res, 'description': '$res resource operations'},
        {
          'name': 'Documentation',
          'description': 'API documentation endpoints',
        },
      ],
    };
  }

  Map<String, dynamic> _restResourceSchema(
    String resource, {
    required bool writable,
  }) {
    const string = {'type': 'string'};
    const integer = {'type': 'integer'};
    const number = {'type': 'number', 'format': 'decimal'};
    const boolean = {'type': 'boolean'};
    const dateTime = {'type': 'string', 'format': 'date-time'};

    final properties = Map<String, dynamic>.from(<String, dynamic>{
          'Sales': {
            'ID': integer,
            'SaleDate': dateTime,
            'InvoiceNumber': string,
            'InvoiceId': integer,
            'ArticleCode': string,
            'ArticleDescription': string,
            'Quantity': number,
            'UnitPrice': number,
            'Discount': number,
            'TaxRate': number,
            'PaymentMethod': string,
            'PaymentDate': dateTime,
            'IsPaid': boolean,
            'IsCancelled': boolean,
            'STOREId': string,
          },
          'Invoices': {
            'ID': integer,
            'InvoiceId': integer,
            'Series': string,
            'InvoiceNumber': string,
            'InvoiceType': string,
            'InvoiceTypeCode': integer,
            'InvoiceStatus': string,
            'InvoiceStatusCode': integer,
            'IssueDate': dateTime,
            'TaxDate': dateTime,
            'CurrencyId': string,
            'ExchangeRate': number,
            'Description': string,
            'Comments': string,
            'CompanyId': string,
            'CompanyVATNumber': string,
            'CompanyLegalName': string,
            'CompanyAddress': string,
            'ClientId': string,
            'ClientVATNumber': string,
            'ClientName': string,
            'ClientAddress': string,
            'ClientDescription': string,
            'PointOfSalesId': string,
            'Subtotal': number,
            'Discounts': number,
            'TaxableBase': number,
            'Total': number,
            'Company': integer,
            'Client': integer,
            'PointOfSales': integer,
            'Currency': string,
            'STOREId': string,
            'TERMId': string,
            'AccountDate': {'type': 'string', 'format': 'date'},
            'Turn': integer,
            'CompanyDescription': string,
            'PointOfSalesDescription': string,
            'CurrencyDescription': string,
            'CurrencySymbol': string,
            'InvoiceItems': {'type': 'array'},
            'InvoiceItemModifiers': {'type': 'array'},
            'InvoiceTaxes': {'type': 'array'},
            'InvoicePayments': {'type': 'array'},
            'InvoiceRelations': {'type': 'array'},
          },
          'Articles': {
            'ID': integer,
            'ArticleId': string,
            'EanCode': string,
            'Category': integer,
            'CategoryDescription': string,
            'Family': integer,
            'FamilyDescription': string,
            'SubFamily': integer,
            'SubFamilyDescription': string,
            'Price': number,
            'Tax': integer,
            'TaxDescription': string,
            'TaxCategory': integer,
            'TaxCategoryDescription': string,
            'Description': string,
            'LongDescription': string,
            'Units': integer,
            'Barcode': string,
            'Inactive': boolean,
            'StopSales': boolean,
            'CostPrice': number,
          },
          'ArticleCategories': {
            'ID': integer,
            'Description': string,
            'Parent': integer,
            'ParentCategory': integer,
            'ArticleType': integer,
            'DefaultTaxType': integer,
            'DefaultUnit': integer,
            'StopSales': boolean,
            'ImageName': string,
            'Inactive': boolean,
            'isWeb': boolean,
            'CategoryType': integer,
            'Color': string,
            'Order': integer,
          },
          'TaxTypes': {
            'ID': integer,
            'Name': string,
            'Rate': number,
            'TaxSubType': integer,
            'BaseVatTax': integer,
            'Inactive': boolean,
            'TaxAgencyCode': string,
            'IsVAT': boolean,
            'IsVATDefault': boolean,
            'IsGrossIncome': boolean,
            'SumTax': boolean,
          },
          'TaxCategories': {
            'ID': integer,
            'Description': string,
            'PriceIncludesVAT': boolean,
            'Subtype': string,
            'Inactive': boolean,
            'without_net': boolean,
            'abrev': string,
            'TaxAgencyCode': integer,
          },
          'Clients': {
            'ID': integer,
            'Name': string,
            'TaxId': string,
            'TaxAddress': string,
            'Email': string,
            'Phone': string,
            'DefaultCurrency': string,
            'PaymentTerms': integer,
            'Discount': number,
            'Inactive': boolean,
          },
          'Companies': {
            'ID': integer,
            'Name': string,
            'Phone': string,
            'Phone2': string,
            'Address': string,
            'Web': string,
            'TaxId': string,
            'TaxCategory': integer,
            'Country': integer,
            'Inactive': boolean,
          },
          'PaymentMethods': {
            'ID': integer,
            'Description': string,
            'Currency': string,
            'PaymentMethodType': integer,
            'View': string,
            'Inactive': boolean,
          },
          'PaymentResult': {
            'ID': integer,
            'PaymentRequest': integer,
            'Success': boolean,
            'Amount': number,
            'TransactionReference': string,
            'AuthorizationCode': string,
            'PaymentMethodType': integer,
            'CardNumber': string,
            'CardType': string,
            'Timestamp': dateTime,
            'ErrorCode': string,
            'ErrorMessage': string,
            'Tip': number,
            'AmountReceived': number,
            'AmountChange': number,
            'STOREId': string,
            'TERMId': string,
            'AccountDate': {'type': 'string', 'format': 'date'},
          },
          'RefundResult': {
            'ID': integer,
            'Success': boolean,
            'Amount': number,
            'TransactionReference': string,
            'Timestamp': dateTime,
            'ErrorCode': string,
            'ErrorMessage': string,
            'STOREId': string,
            'TERMId': string,
          },
        }[resource] ??
        <String, dynamic>{});

    if (writable) {
      properties.remove('ID');
      final writableDescriptionFields = switch (resource) {
        'Articles' => const {'Description', 'LongDescription'},
        'ArticleCategories' => const {'Description'},
        _ => const <String>{},
      };
      properties.removeWhere((key, _) =>
          (key.endsWith('Description') &&
              !writableDescriptionFields.contains(key)) ||
          key == 'CurrencySymbol' ||
          key.startsWith('Invoice'));
      for (final field in const [
        'CompanyLegalName',
        'CompanyVATNumber',
        'CompanyAddress',
        'ClientVATNumber',
        'ClientName',
        'ClientAddress',
      ]) {
        properties.remove(field);
      }
      if (resource == 'Articles') {
        final productItemSchema = {
          'type': 'object',
          'properties': {
            'SalePrice': number,
            'ProductCode': string,
          },
          'additionalProperties': true,
        };
        properties['ProductItem'] = {
          'description':
              'Create linked ProductItem rows on POST using Articles POST permission; Article is set automatically.',
          'oneOf': [
            productItemSchema,
            {'type': 'array', 'items': productItemSchema},
          ],
        };
      }
    }

    return {
      'type': 'object',
      'description': writable
          ? resource == 'Articles'
            ? 'Writable scalar columns for Articles plus ProductItem on POST only. Identity and derived fields are read-only; unknown fields are ignored.'
            : 'Writable scalar columns for $resource. Identity, nested, and derived fields are read-only; unknown fields are ignored.'
          : 'Read model for $resource. Nullable fields can be omitted or returned as null.',
      'properties': properties,
      'additionalProperties': true,
    };
  }

  /// Helper to build a query parameter definition.
  Map<String, dynamic> _qParam(String name, String desc, bool required) => {
        'name': name,
        'in': 'query',
        'required': required,
        'schema': {'type': 'string'},
        'description': desc,
      };

  /// Returns an HTML page that renders Swagger UI from CDN.
  String _swaggerUiHtml({String swaggerSpecUrl = 'swagger.json'}) => '''
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <title>Central REST API – Swagger UI</title>
  <link rel="stylesheet" href="https://unpkg.com/swagger-ui-dist@5/swagger-ui.css">
  <style>
    html { box-sizing: border-box; overflow-y: scroll; }
    *, *::before, *::after { box-sizing: inherit; }
    body { margin: 0; background: #fafafa; }
  </style>
</head>
<body>
  <div id="swagger-ui"></div>
  <script src="https://unpkg.com/swagger-ui-dist@5/swagger-ui-bundle.js"></script>
  <script>
    SwaggerUIBundle({
      url: ${jsonEncode(swaggerSpecUrl)},
      dom_id: '#swagger-ui',
      deepLinking: true,
      presets: [
        SwaggerUIBundle.presets.apis,
        SwaggerUIBundle.SwaggerUIStandalonePreset,
      ],
      layout: 'BaseLayout',
    });
  </script>
</body>
</html>
''';

  /// Broadcasts a message to all connected devices (encrypted per-connection)
  Future<void> broadcast(Map<String, dynamic> message) async {
    message['messageId'] ??= _uuid.v4();
    await Future.wait(
      _connections.keys.toList().map((id) => _sendToDevice(id, message)),
    );
  }

  /// Sends a system event to all devices
  void broadcastSystemEvent(String eventType, Map<String, dynamic> eventData) {
    broadcast({
      'type': 'SystemEvent',
      'eventType': eventType,
      'data': eventData,
    });
  }

  /// Sends a system event to connected devices for a specific store.
  ///
  /// Optionally filters by connection key type so Central can target only
  /// store-server devices and skip control app connections.
  Future<void> broadcastSystemEventToStore(
    String storeId,
    String eventType,
    Map<String, dynamic> eventData, {
    String? requiredKeyType,
    String? excludeDeviceId,
    Set<String>? excludeDeviceIds,
  }) async {
    final message = {
      'type': 'SystemEvent',
      'messageId': _uuid.v4(),
      'eventType': eventType,
      'data': eventData,
    };

    final sends = <Future<bool>>[];
    for (final entry in _deviceConnections.entries.toList()) {
      final deviceId = entry.key;
      if (!shouldDeliverSystemEventToDevice(
        deviceId: deviceId,
        deviceStoreId: _deviceStoreIds[deviceId],
        targetStoreId: storeId,
        deviceKeyType: _deviceKeyTypes[deviceId],
        requiredKeyType: requiredKeyType,
        excludeDeviceId: excludeDeviceId,
        excludeDeviceIds: excludeDeviceIds,
      )) {
        continue;
      }

      final connectionId = entry.value.connectionId;
      final buffer = _restoreLiveEvents[deviceId];
      if (buffer != null &&
          (eventType == 'data_sync' || eventType == 'table_state_changed')) {
        if (!_failingRestores.contains(deviceId)) {
          try {
            buffer.add(message);
          } catch (error) {
            unawaited(_failRestoreLiveReplay(
              deviceId,
              connectionId,
              currentRestoreRequestId(deviceId)!,
              error,
            ));
          }
        }
        continue;
      }
      sends.add(_sendToDevice(connectionId, message));
    }
    await Future.wait(sends);
  }

  String? _extractStoreIdFromMessage(Map<String, dynamic> message) {
    final directStoreId =
        message['storeId'] as String? ?? message['sourceSTOREId'] as String?;
    if (directStoreId != null && directStoreId.isNotEmpty) {
      return directStoreId;
    }

    final nestedData = message['data'];
    if (nestedData is Map<String, dynamic>) {
      final nestedStoreId = nestedData['storeId'] as String? ??
          nestedData['sourceSTOREId'] as String?;
      if (nestedStoreId != null && nestedStoreId.isNotEmpty) {
        return nestedStoreId;
      }
    } else if (nestedData is Map) {
      final nestedStoreId = nestedData['storeId']?.toString() ??
          nestedData['sourceSTOREId']?.toString();
      if (nestedStoreId != null && nestedStoreId.isNotEmpty) {
        return nestedStoreId;
      }
    }

    return null;
  }

  /// Forwards a message to all connected devices except the sender (encrypted)
  Future<void> _forwardToOtherDevices(
    String senderDeviceId,
    Map<String, dynamic> message, {
    String? targetStoreId,
  }) async {
    message['messageId'] ??= _uuid.v4();
    final sends = <Future<bool>>[];
    for (final entry in _deviceConnections.entries.toList()) {
      if (entry.key != senderDeviceId) {
        final recipientStoreId = _deviceStoreIds[entry.key];
        if (targetStoreId != null &&
            targetStoreId.isNotEmpty &&
            recipientStoreId != targetStoreId) {
          continue;
        }
        final connId = entry.value.connectionId;
        sends.add(_sendToDevice(connId, message));
      }
    }
    await Future.wait(sends);
  }

  /// Sends invoice number response back to the requesting device
  void sendInvoiceNumberResponse(
      String connectionId, Map<String, dynamic> response) {
    _sendToDevice(connectionId, {
      'type': 'invoice_number_response',
      ...response,
    });
  }

  /// Sends table states response back to the requesting device
  void sendTableStatesResponse(
      String connectionId, List<Map<String, dynamic>> states) {
    _sendToDevice(connectionId, {
      'type': 'table_states_response',
      'states': states,
    });
  }

  /// Handles device disconnection
  void _handleDisconnect(String connectionId, String deviceId) {
    _connections.remove(connectionId);
    _cryptoSessions[connectionId]?.close();
    _cryptoSessions.remove(connectionId);
    final currentConnectionId = _deviceConnections[deviceId]?.connectionId;
    if (currentConnectionId == connectionId) {
      _failRemoteTpvRequestsForDevice(deviceId);
      abortRestoreSessionsForDevice(deviceId);
      _deviceConnections.remove(deviceId);
      _deviceStoreIds.remove(deviceId);
      _deviceKeyTypes.remove(deviceId);
    } else if (currentConnectionId != null) {
      print(
        '[ClientSyncServer] Ignoring stale disconnect for "$deviceId" '
        '(closed="$connectionId", current="$currentConnectionId")',
      );
    }
    print(
        '[ClientSyncServer] Device "$deviceId" disconnected from client "$clientId"');
  }

  void _failRemoteTpvRequestsForDevice(String deviceId) {
    final requestIds = _remoteTpvRequestDeviceIds.entries
        .where((entry) => entry.value == deviceId)
        .map((entry) => entry.key)
        .toList(growable: false);
    for (final requestId in requestIds) {
      _remoteTpvRequestDeviceIds.remove(requestId);
      _pendingRemoteTpvHttpResponses.remove(requestId)?.complete(null);
    }
  }

  /// Evicts connections whose lastHeartbeat is older than 90 seconds
  void _evictStaleConnections() {
    final cutoff = DateTime.now().subtract(const Duration(seconds: 90));
    final staleDevices = <String>[];
    for (final entry in _deviceConnections.entries) {
      if (entry.value.lastHeartbeat.isBefore(cutoff)) {
        staleDevices.add(entry.key);
      }
    }
    for (final deviceId in staleDevices) {
      print(
          '[ClientSyncServer] Evicting stale connection for device "$deviceId" (no heartbeat >90s)');
      final connId = _deviceConnections[deviceId]?.connectionId;
      if (connId != null) {
        try {
          _connections[connId]?.close();
        } catch (_) {}
        _connections.remove(connId);
        _cryptoSessions[connId]?.close();
        _cryptoSessions.remove(connId);
      }
      _failRemoteTpvRequestsForDevice(deviceId);
      abortRestoreSessionsForDevice(deviceId);
      _deviceConnections.remove(deviceId);
      _deviceStoreIds.remove(deviceId);
      _deviceKeyTypes.remove(deviceId);
    }
  }

  /// Stops the server
  Future<void> stop() async {
    _isRunning = false;
    _staleConnectionTimer?.cancel();
    _staleConnectionTimer = null;
    for (final deviceId in _activeRestoreRequestsByDevice.keys.toList()) {
      abortRestoreSessionsForDevice(deviceId);
    }
    for (final completer in _pendingRemoteTpvHttpResponses.values) {
      completer.complete(null);
    }
    _pendingRemoteTpvHttpResponses.clear();
    _remoteTpvRequestDeviceIds.clear();
    for (final session in _cryptoSessions.values) {
      session.close();
    }
    _cryptoSessions.clear();
    for (final ws in _connections.values) {
      try {
        await ws.close();
      } catch (_) {}
    }
    _connections.clear();
    _deviceConnections.clear();
    _deviceStoreIds.clear();
    _deviceKeyTypes.clear();
    _controlReplicaPreparations.clear();
    await _httpServer?.close(force: true);
    _httpServer = null;
    print(
        '[ClientSyncServer] Server stopped for client "$clientId" on port $port');
  }

  /// Disposes resources
  Future<void> dispose() async {
    await stop();
    await _tableStateChanges.close();
    await _saleCreatedEvents.close();
    await _articleChangedEvents.close();
    await _orderChangeEvents.close();
    await _tableLockRequests.close();
    await _tableUnlockRequests.close();
    await _invoiceNumberRequests.close();
    await _tableStatesRequests.close();
    await _initialSyncRequests.close();
    await _dataSyncEvents.close();
    await _restoreRequestEvents.close();
    await _consistencyRequestEvents.close();
    await _migrationSyncEvents.close();
    await _centralOverwriteRequestEvents.close();
    await _centralOverwriteCompleteEvents.close();
    await _liveStateCaptureEvents.close();
  }
}

/// Owns a single TCP listener and dispatches requests to per-client servers by
/// API key. This allows multiple Central clients to reuse the same port while
/// preserving each client's independent DB callbacks and WebSocket state.
class ClientSyncPortMultiplexer {
  final int port;
  final RestApiKeyRepository? restApiKeyRepo;
  final ConnectionApiKeyRepository? connectionApiKeyRepo;
  final Map<String, ClientSyncServer> _clients = {};
  HttpServer? _httpServer;
  bool _isRunning = false;

  ClientSyncPortMultiplexer({
    required this.port,
    this.restApiKeyRepo,
    this.connectionApiKeyRepo,
  });

  bool get isRunning => _isRunning;
  bool get hasClients => _clients.isNotEmpty;
  int? get boundPort => _httpServer?.port;

  Future<void> start() async {
    if (_isRunning) return;

    _httpServer = await HttpServer.bind('0.0.0.0', port);
    _isRunning = true;
    print('[ClientSyncPortMultiplexer] Listening on shared port $port');
    _httpServer!.listen(_handleRequest);
  }

  Future<void> addClient(ClientSyncServer server) async {
    if (server.port != port) {
      throw ArgumentError(
        'Cannot attach client "${server.clientId}" on port ${server.port} '
        'to multiplexer port $port',
      );
    }
    _clients[server.clientId] = server;
    await server.start(bindToPort: false);
    print(
      '[ClientSyncPortMultiplexer] Routed client "${server.clientId}" through shared port $port',
    );
  }

  void removeClient(String clientId) {
    _clients.remove(clientId);
  }

  Future<void> stop() async {
    _isRunning = false;
    await _httpServer?.close(force: true);
    _httpServer = null;
    print('[ClientSyncPortMultiplexer] Shared port $port stopped');
  }

  Future<void> _handleRequest(HttpRequest request) async {
    try {
      final path = request.uri.path;

      final remoteTpvRoute =
          _matchPrefixedRemoteTpvRoute(request.uri.pathSegments);
      final qrRoute = _matchPrefixedPedidosQrRoute(request.uri.pathSegments);
      if (remoteTpvRoute != null) {
        final server = _clients[remoteTpvRoute.clientId];
        if (server == null) {
          _writeRouteFailure(request, statusCode: HttpStatus.notFound);
          return;
        }
        await server.handleRemoteTpvRequest(
          request,
          forwardedPath: remoteTpvRoute.forwardedPath,
        );
        return;
      }
      if (qrRoute != null) {
        final server = _clients[qrRoute.clientId];
        if (server == null) {
          _writeRouteFailure(request, statusCode: HttpStatus.notFound);
          return;
        }
        await server.handlePedidosQrTunnelRequest(
          request,
          forwardedPath: qrRoute.forwardedPath,
          publicPrefix: qrRoute.publicPrefix,
        );
        return;
      }

      if (path == '/api/Sync/authenticate' && request.method == 'POST') {
        await _routeAuthentication(request);
        return;
      }

      if (path == '/api/control/stores' && request.method == 'POST') {
        await _routeControlStores(request);
        return;
      }

      if (path.startsWith('/api/Sync/') && request.method == 'POST') {
        await _routeSyncPost(request);
        return;
      }

      final server = await _resolveServerForRequest(request);
      if (server == null) {
        _writeRouteFailure(request);
        return;
      }

      await server.handleRequest(request);
    } catch (e) {
      print('[ClientSyncPortMultiplexer] Error handling request: $e');
      try {
        request.response
          ..statusCode = HttpStatus.internalServerError
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'error': 'Internal server error',
            'detail': 'Shared port router failed to process the request',
          }))
          ..close();
      } catch (_) {}
    }
  }

  Future<void> _routeAuthentication(HttpRequest request) async {
    final data = await _readJsonObjectBody(request);
    final apiKey = data['apiKey']?.toString();
    final termId = data['termId']?.toString();
    final server = await _resolveConnectionServer(apiKey, termId: termId);
    if (server == null) {
      _writeRouteFailure(request, statusCode: HttpStatus.forbidden);
      return;
    }
    await server._handleAuthenticationData(request, data);
  }

  Future<void> _routeControlStores(HttpRequest request) async {
    final data = await _readJsonObjectBody(request, allowEmpty: true);
    final apiKey = data['apiKey']?.toString();
    final termId = data['termId']?.toString();
    final server = await _resolveConnectionServer(apiKey, termId: termId);
    if (server == null) {
      _writeRouteFailure(request, statusCode: HttpStatus.forbidden);
      return;
    }
    await server._handleControlStoresData(request, data);
  }

  Future<void> _routeSyncPost(HttpRequest request) async {
    dynamic decodedBody;
    try {
      final rawBody = await utf8.decoder.bind(request).join();
      decodedBody =
          rawBody.trim().isEmpty ? <String, dynamic>{} : jsonDecode(rawBody);
    } catch (_) {
      decodedBody = <String, dynamic>{};
    }

    final apiKey =
        _extractRoutingApiKey(request) ?? _extractApiKey(decodedBody);
    final server = await _resolveConnectionServer(apiKey);
    if (server == null) {
      _writeRouteFailure(request);
      return;
    }
    await server._handleSyncApi(request, decodedBody: decodedBody);
  }

  Future<ClientSyncServer?> _resolveServerForRequest(
    HttpRequest request,
  ) async {
    if (_clients.isEmpty) return null;

    final prefixedRestRoute = _matchPrefixedRestApiRoute(
      request.uri.pathSegments,
    );
    if (prefixedRestRoute != null) {
      return _clients[prefixedRestRoute.clientId];
    }

    final path = request.uri.path;
    if (path == '/ws' && WebSocketTransformer.isUpgradeRequest(request)) {
      final token = request.uri.queryParameters['token'];
      if (token == null || token.isEmpty) return null;
      for (final server in _clients.values) {
        if (server._hasPendingWsToken(token)) {
          return server;
        }
      }
      return null;
    }

    if (path.startsWith('/api/v1/')) {
      if (request.method == 'OPTIONS') {
        return _singleOrFirstClient();
      }
      return _resolveRestServer(_extractRoutingApiKey(request));
    }

    if (path.startsWith('/api/InitialSync/') || path.startsWith('/api/Sync/')) {
      final apiKey = _extractRoutingApiKey(request);
      if (apiKey != null) {
        return _resolveConnectionServer(apiKey);
      }
    }

    return _singleClientOrNull();
  }

  Future<ClientSyncServer?> _resolveConnectionServer(
    String? apiKey, {
    String? termId,
  }) async {
    final normalizedApiKey = apiKey?.trim();
    if (normalizedApiKey == null || normalizedApiKey.isEmpty) {
      return _singleClientOrNull();
    }
    if (connectionApiKeyRepo == null) return _singleClientOrNull();

    final key = termId != null && termId.trim().isNotEmpty
        ? await connectionApiKeyRepo!.getByKeyAndTermId(
              normalizedApiKey,
              termId.trim(),
            ) ??
            await connectionApiKeyRepo!.getByKey(normalizedApiKey)
        : await connectionApiKeyRepo!.getByKey(normalizedApiKey);
    if (key == null) return null;
    return _clients[key.clientId];
  }

  Future<ClientSyncServer?> _resolveRestServer(String? apiKey) async {
    final normalizedApiKey = apiKey?.trim();
    if (normalizedApiKey == null || normalizedApiKey.isEmpty) {
      return _singleClientOrNull();
    }
    if (restApiKeyRepo == null) return _singleClientOrNull();

    final key = await restApiKeyRepo!.getByKey(normalizedApiKey);
    if (key == null) return null;
    return _clients[key.clientId];
  }

  ClientSyncServer? _singleClientOrNull() {
    return _clients.length == 1 ? _clients.values.first : null;
  }

  ClientSyncServer? _singleOrFirstClient() {
    return _clients.isEmpty ? null : _clients.values.first;
  }

  Future<Map<String, dynamic>> _readJsonObjectBody(
    HttpRequest request, {
    bool allowEmpty = false,
  }) async {
    final rawBody = await utf8.decoder.bind(request).join();
    if (rawBody.trim().isEmpty) {
      return allowEmpty ? <String, dynamic>{} : throw const FormatException();
    }
    final decoded = jsonDecode(rawBody);
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
    throw const FormatException();
  }

  String? _extractRoutingApiKey(HttpRequest request) {
    final authHeader = request.headers.value(HttpHeaders.authorizationHeader);
    final authKey = _normalizeApiKeyCandidate(authHeader);
    if (authKey != null) return authKey;

    final xApiKey = request.headers.value('x-api-key');
    final xHeaderKey = _normalizeApiKeyCandidate(xApiKey);
    if (xHeaderKey != null) return xHeaderKey;

    for (final key in const ['apiKey', 'apikey', 'key']) {
      final fromQuery =
          _normalizeApiKeyCandidate(request.uri.queryParameters[key]);
      if (fromQuery != null) return fromQuery;
    }
    return null;
  }

  String? _extractApiKey(dynamic decodedBody) {
    if (decodedBody is Map<String, dynamic>) {
      return _normalizeApiKeyCandidate(decodedBody['apiKey']?.toString());
    }
    if (decodedBody is Map) {
      return _normalizeApiKeyCandidate(decodedBody['apiKey']?.toString());
    }
    return null;
  }

  String? _normalizeApiKeyCandidate(String? value) {
    if (value == null) return null;
    var candidate = value.trim();
    if (candidate.isEmpty) return null;

    if ((candidate.startsWith('"') && candidate.endsWith('"')) ||
        (candidate.startsWith("'") && candidate.endsWith("'"))) {
      candidate = candidate.substring(1, candidate.length - 1).trim();
    }

    final bearerPrefix = RegExp(r'^bearer\s+', caseSensitive: false);
    while (bearerPrefix.hasMatch(candidate)) {
      candidate = candidate.replaceFirst(bearerPrefix, '').trim();
    }

    if (candidate.isEmpty) return null;
    if (candidate.toUpperCase().startsWith('RK-')) {
      return candidate.toUpperCase();
    }
    return candidate;
  }

  void _writeRouteFailure(
    HttpRequest request, {
    int statusCode = HttpStatus.unauthorized,
  }) {
    request.response
      ..statusCode = statusCode
      ..headers.contentType = ContentType.json
      ..write(jsonEncode({
        'error': 'Unable to route request',
        'detail':
            'This port is shared by multiple Central clients. Send a valid API key for the target client.',
      }))
      ..close();
  }

  _PrefixedPedidosQrRoute? _matchPrefixedPedidosQrRoute(
    List<String> segments,
  ) {
    if (segments.length < 2) return null;
    final entry = _resolvePedidosQrRouteClient(segments.first);
    if (entry == null) return null;
    final second = segments[1];
    if (second == 'pedidos-qr') {
      return _PrefixedPedidosQrRoute(
        clientId: entry.key,
        forwardedPath: _pedidosQrForwardedPath(segments.skip(1)),
        publicPrefix: _pedidosQrPublicPrefix(segments.first),
      );
    }
    if (second == 'invoice-QR') {
      return _PrefixedPedidosQrRoute(
        clientId: entry.key,
        forwardedPath: _pedidosQrForwardedPath(segments.skip(1)),
        publicPrefix: _pedidosQrPublicPrefix(segments.first),
      );
    }
    if (second == 'api' &&
        segments.length >= 3 &&
        segments[2] == 'pedidos-qr') {
      return _PrefixedPedidosQrRoute(
        clientId: entry.key,
        forwardedPath: _pedidosQrForwardedPath(segments.skip(1)),
        publicPrefix: _pedidosQrPublicPrefix(segments.first),
      );
    }
    if (second == 'api' &&
        segments.length >= 3 &&
        segments[2] == 'invoice-qr') {
      return _PrefixedPedidosQrRoute(
        clientId: entry.key,
        forwardedPath: _pedidosQrForwardedPath(segments.skip(1)),
        publicPrefix: _pedidosQrPublicPrefix(segments.first),
      );
    }
    return null;
  }

  _PrefixedRemoteTpvRoute? _matchPrefixedRemoteTpvRoute(
    List<String> segments,
  ) {
    if (segments.length < 4 ||
        segments[1] != 'api' ||
        segments[2] != 'remote-tpv' ||
        segments[3] != 'v1') {
      return null;
    }
    final routeClient = _resolveRemoteTpvRouteClient(segments.first);
    if (routeClient == null) return null;
    return _PrefixedRemoteTpvRoute(
      clientId: routeClient.key,
      forwardedPath: _pedidosQrForwardedPath(segments.skip(1)),
    );
  }

  _PrefixedRestApiRoute? _matchPrefixedRestApiRoute(
    List<String> segments,
  ) {
    if (segments.length < 4 || segments[1] != 'api' || segments[2] != 'v1') {
      return null;
    }
    final entry = _resolvePedidosQrRouteClient(segments.first);
    if (entry == null) return null;
    return _PrefixedRestApiRoute(
      clientId: entry.key,
      forwardedPath: _pedidosQrForwardedPath(segments.skip(1)),
      publicPrefix: _pedidosQrPublicPrefix(segments.first),
    );
  }

  MapEntry<String, ClientSyncServer>? _resolvePedidosQrRouteClient(
    String segment,
  ) {
    final normalizedSegment = _normalizePedidosQrPathSegment(segment);
    final direct = _clients[normalizedSegment];
    if (direct != null) {
      return MapEntry(normalizedSegment, direct);
    }
    for (final entry in _clients.entries) {
      if (entry.value._matchesPedidosQrClientPrefix(segment)) {
        return entry;
      }
    }
    return null;
  }

  MapEntry<String, ClientSyncServer>? _resolveRemoteTpvRouteClient(
    String segment,
  ) {
    final normalizedSegment = _normalizePedidosQrPathSegment(segment);
    final direct = _clients[normalizedSegment];
    if (direct != null && direct._matchesPedidosQrClientPrefix(segment)) {
      return MapEntry(normalizedSegment, direct);
    }
    for (final entry in _clients.entries) {
      if (entry.value._matchesPedidosQrClientPrefix(segment)) {
        return entry;
      }
    }
    return null;
  }
}

class _PrefixedPedidosQrRoute {
  final String clientId;
  final String forwardedPath;
  final String publicPrefix;

  const _PrefixedPedidosQrRoute({
    required this.clientId,
    required this.forwardedPath,
    required this.publicPrefix,
  });
}

class _PrefixedRestApiRoute {
  final String clientId;
  final String forwardedPath;
  final String publicPrefix;

  const _PrefixedRestApiRoute({
    required this.clientId,
    required this.forwardedPath,
    required this.publicPrefix,
  });
}

class _PrefixedRemoteTpvRoute {
  final String clientId;
  final String forwardedPath;

  const _PrefixedRemoteTpvRoute({
    required this.clientId,
    required this.forwardedPath,
  });
}

String _normalizePedidosQrPathSegment(String segment) {
  var normalized = segment.trim();
  try {
    normalized = Uri.decodeComponent(normalized);
  } catch (_) {}
  return normalized.trim();
}

String _pedidosQrPublicPrefix(String segment) {
  return '/${Uri.encodeComponent(_normalizePedidosQrPathSegment(segment))}';
}

String _pedidosQrForwardedPath(Iterable<String> segments) {
  return '/${segments.map(_pedidosQrForwardedPathSegment).join('/')}';
}

String _pedidosQrForwardedPathSegment(String segment) {
  return Uri.encodeComponent(_normalizePedidosQrPathSegment(segment));
}

class _DeviceConnection {
  final String connectionId;
  final String deviceId;
  final DateTime connectedAt;
  DateTime lastHeartbeat;

  /// Negotiated wire format for this connection.
  /// Defaults to [WireProtocol.v1Json] (legacy JSON).
  /// Upgraded to [WireProtocol.v2Protobuf] after a successful
  /// `wire_format_upgrade` / `wire_format_ack` exchange.
  int wireFormat;
  bool supportsTransferBatchAck;

  _DeviceConnection({
    required this.connectionId,
    required this.deviceId,
    required this.connectedAt,
    this.wireFormat = WireProtocol.v1Json,
    this.supportsTransferBatchAck = false,
  }) : lastHeartbeat = connectedAt;
}

class _PendingWsToken {
  final String termId;
  final String apiKeyHash;
  final DateTime expiresAt;
  const _PendingWsToken(
      {required this.termId,
      required this.apiKeyHash,
      required this.expiresAt});
}
