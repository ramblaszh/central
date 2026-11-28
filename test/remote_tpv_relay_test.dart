import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random;
import 'dart:typed_data';

import 'package:central/data/database_provider.dart';
import 'package:central/repositories/connection_api_key_repository.dart';
import 'package:central/services/client_sync_server.dart';
import 'package:central/services/encrypted_session.dart' show appSecret;
import 'package:central/services/remote_tpv_protocol.dart';
import 'package:central/services/sync/wire_compression.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

class _ConnectionKeyDatabase implements DatabaseProvider {
  @override
  bool get isSqlServer => false;

  @override
  Future<void> init() async {}

  @override
  Future<List<Map<String, dynamic>>> query(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    if (table != 'ConnectionApiKeys') {
      return const <Map<String, dynamic>>[];
    }
    return [
      {
        'ID': 1,
        'ClientId': 'client-1',
        'ApiKey': 'store-key',
        'KeyType': 'servidor_tienda',
        'TERMId': 'store-device',
        'STOREId': 'store-1',
        'IsActive': 1,
      },
      {
        'ID': 2,
        'ClientId': 'client-1',
        'ApiKey': 'control-key',
        'KeyType': 'aplicacion_control',
        'TERMId': 'control-device',
        'STOREId': 'store-1',
        'IsActive': 1,
      },
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> rawQuery(
    String sql, [
    List<dynamic>? arguments,
  ]) async => const <Map<String, dynamic>>[];

  @override
  Future<int> insert(String table, Map<String, dynamic> values) async => 1;

  @override
  Future<int> update(
    String table,
    Map<String, dynamic> values, {
    String? where,
    List<dynamic>? whereArgs,
  }) async => 1;

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
  }) async => 1;

  @override
  Future<void> execute(String sql, [List<dynamic>? arguments]) async {}

  @override
  Future<T> withTransaction<T>(Future<T> Function() action) => action();

  @override
  Future<List<int>?> queryBinaryColumn(
    String table,
    String column,
    String idColumn,
    int id,
  ) async => null;

  @override
  Future<void> dispose() async {}
}

class _EncryptedStoreDevice {
  static final _x25519 = X25519();
  static final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
  static final _aesGcm = AesGcm.with256bits(nonceLength: 12);

  final WebSocket socket;
  final SecretKey sessionKey;
  final StreamController<Map<String, dynamic>> _requests =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _messages =
      StreamController<Map<String, dynamic>>.broadcast();
  late final StreamSubscription<dynamic> _subscription;

  _EncryptedStoreDevice._({required this.socket, required this.sessionKey});

  Stream<Map<String, dynamic>> get requests => _requests.stream;
  Stream<Map<String, dynamic>> get messages => _messages.stream;

  static Future<_EncryptedStoreDevice> connect(
    WebSocket socket, {
    required String apiKey,
  }) async {
    final messages = socket.asBroadcastStream();
    final serverHelloFuture = messages.first;
    final clientKeyPair = await _x25519.newKeyPair();
    final clientPublicKey = await clientKeyPair.extractPublicKey();
    final clientNonce = Uint8List.fromList(
      List<int>.generate(32, (_) => Random.secure().nextInt(256)),
    );
    final secretHash = await Sha256().hash(appSecret);
    socket.add(
      jsonEncode({
        'type': 'client_hello',
        'client_public_key': base64Encode(clientPublicKey.bytes),
        'client_nonce': base64Encode(clientNonce),
        'app_secret_hash': base64Encode(secretHash.bytes),
        'api_key_hash': crypto.sha256.convert(utf8.encode(apiKey)).toString(),
      }),
    );

    final serverHello =
        jsonDecode(await serverHelloFuture) as Map<String, dynamic>;
    expect(serverHello['type'], 'server_hello');
    final serverPublicKey = SimplePublicKey(
      base64Decode(serverHello['server_public_key'] as String),
      type: KeyPairType.x25519,
    );
    final serverNonce = base64Decode(serverHello['server_nonce'] as String);
    final sharedSecret = await _x25519.sharedSecretKey(
      keyPair: clientKeyPair,
      remotePublicKey: serverPublicKey,
    );
    final salt = Uint8List(64)
      ..setAll(0, clientNonce)
      ..setAll(32, serverNonce);
    final info = Uint8List.fromList([
      ...appSecret,
      ...utf8.encode('ws-session-key'),
    ]);
    final sessionKey = await _hkdf.deriveKey(
      secretKey: sharedSecret,
      nonce: salt,
      info: info,
    );

    final device = _EncryptedStoreDevice._(
      socket: socket,
      sessionKey: sessionKey,
    );
    device._subscription = messages.listen(device._handleMessage);
    return device;
  }

  Future<void> send(Map<String, dynamic> message) async {
    final payload = WireCompression.compressBytes(
      Uint8List.fromList(utf8.encode(jsonEncode(message))),
    );
    final secretBox = await _aesGcm.encrypt(payload, secretKey: sessionKey);
    final encrypted = Uint8List(12 + secretBox.cipherText.length + 16)
      ..setAll(0, secretBox.nonce)
      ..setAll(12, secretBox.cipherText)
      ..setAll(12 + secretBox.cipherText.length, secretBox.mac.bytes);
    socket.add(encrypted);
  }

  Future<void> close() async {
    await _subscription.cancel();
    await _requests.close();
    await _messages.close();
    await socket.close();
  }

  Future<void> _handleMessage(dynamic data) async {
    if (data is! List<int>) return;
    final bytes = Uint8List.fromList(data);
    if (bytes.length < 28) return;
    final secretBox = SecretBox(
      bytes.sublist(12, bytes.length - 16),
      nonce: bytes.sublist(0, 12),
      mac: Mac(bytes.sublist(bytes.length - 16)),
    );
    final payload = await _aesGcm.decrypt(secretBox, secretKey: sessionKey);
    final message =
        jsonDecode(
              utf8.decode(
                WireCompression.decompressBytes(Uint8List.fromList(payload)),
              ),
            )
            as Map<String, dynamic>;
    _messages.add(message);
    if (message['type'] == remoteTpvHttpRequestMessageType) {
      _requests.add(message);
    }
  }
}

class _HttpResult {
  final int statusCode;
  final String body;

  const _HttpResult(this.statusCode, this.body);
}

class _ObservedSyncServer extends ClientSyncServer {
  _ObservedSyncServer({
    required super.clientId,
    required super.port,
    required super.defaultStoreId,
    required super.connectionApiKeyRepo,
    required super.remoteTpvAuthContextResolver,
  });

  int snapshotBroadcasts = 0;

  @override
  Future<void> broadcastSystemEventToStore(
    String storeId,
    String eventType,
    Map<String, dynamic> eventData, {
    String? requiredKeyType,
    String? excludeDeviceId,
    Set<String>? excludeDeviceIds,
  }) async {
    if (eventType == 'table_state_changed') snapshotBroadcasts++;
    await super.broadcastSystemEventToStore(
      storeId,
      eventType,
      eventData,
      requiredKeyType: requiredKeyType,
      excludeDeviceId: excludeDeviceId,
      excludeDeviceIds: excludeDeviceIds,
    );
  }
}

void main() {
  const authContext = RemoteTpvAuthContext(
    userId: 'user-1',
    displayName: 'Remote Admin',
    clientId: 'client-1',
    storeId: 'store-1',
    sessionId: 'session-1',
    correlationId: 'corr-1',
    permissions: <String>['remote_tpv.access', 'tables.read'],
  );

  late HttpClient httpClient;
  late ClientSyncServer clientServer;
  late ClientSyncPortMultiplexer multiplexer;
  late _EncryptedStoreDevice storeDevice;

  setUp(() async {
    final keyRepository = ConnectionApiKeyRepository(_ConnectionKeyDatabase());
    await keyRepository.ensureTables();
    clientServer = _ObservedSyncServer(
      clientId: 'client-1',
      port: 0,
      defaultStoreId: 'store-1',
      connectionApiKeyRepo: keyRepository,
      remoteTpvAuthContextResolver:
          (
            HttpRequest request, {
            required String clientId,
            required String? requestedStoreId,
          }) async => authContext,
    );
    multiplexer = ClientSyncPortMultiplexer(
      port: 0,
      connectionApiKeyRepo: keyRepository,
    );
    await multiplexer.addClient(clientServer);
    await multiplexer.start();
    httpClient = HttpClient();

    final authenticationRequest = await httpClient.postUrl(
      Uri.parse(
        'http://127.0.0.1:${multiplexer.boundPort}/api/Sync/authenticate',
      ),
    );
    authenticationRequest.headers.contentType = ContentType.json;
    authenticationRequest.write(
      jsonEncode({
        'apiKey': 'store-key',
        'termId': 'store-device',
        'storeId': 'store-1',
      }),
    );
    final authenticationResponse = await authenticationRequest.close();
    final authenticationBody =
        jsonDecode(await utf8.decoder.bind(authenticationResponse).join())
            as Map<String, dynamic>;
    expect(authenticationResponse.statusCode, HttpStatus.ok);

    final socket = await WebSocket.connect(
      'ws://127.0.0.1:${multiplexer.boundPort}/ws?deviceId=store-device&token=${Uri.encodeQueryComponent(authenticationBody['wsToken'] as String)}',
    );
    storeDevice = await _EncryptedStoreDevice.connect(
      socket,
      apiKey: 'store-key',
    );
  });

  test(
    'snapshot transport binds its sender and defers fanout to persistence',
    () async {
      final received = clientServer.tableStateChanges.first;
      await storeDevice.send({
        'type': 'SystemEvent',
        'eventType': 'table_state_changed',
        'data': {
          'tableId': 1,
          '_deviceId': 'untrusted-device',
          'ordersIntent': 'clear',
          'snapshotVersion': 9,
          'snapshotClock': 123456,
          'sourceRuntimeId': 'runtime-a',
          'changeNo': 90,
          'tableState': {'Orders': [], 'Subtables': []},
        },
      });
      final snapshot = await received.timeout(const Duration(seconds: 5));
      expect(snapshot['_deviceId'], 'store-device');
      expect(snapshot['sourceSTOREId'], 'store-1');
      expect(snapshot['_boundStoreId'], 'store-1');
      expect(snapshot['ordersIntent'], 'clear');
      expect(snapshot['snapshotVersion'], 9);
      expect(snapshot['snapshotClock'], 123456);
      expect(snapshot['sourceRuntimeId'], 'runtime-a');
      expect(snapshot['changeNo'], 90);
      expect((clientServer as _ObservedSyncServer).snapshotBroadcasts, 0);
    },
  );

  tearDown(() async {
    await storeDevice.close();
    httpClient.close(force: true);
    await multiplexer.stop();
    await clientServer.dispose();
  });

  Future<_EncryptedStoreDevice> connectControlDevice() async {
    final authenticationRequest = await httpClient.postUrl(
      Uri.parse(
        'http://127.0.0.1:${multiplexer.boundPort}/api/Sync/authenticate',
      ),
    );
    authenticationRequest.headers.contentType = ContentType.json;
    authenticationRequest.write(
      jsonEncode({
        'apiKey': 'control-key',
        'termId': 'control-device',
        'storeId': 'store-1',
      }),
    );
    final response = await authenticationRequest.close();
    expect(response.statusCode, HttpStatus.ok);
    final body = jsonDecode(await utf8.decoder.bind(response).join()) as Map;
    final socket = await WebSocket.connect(
      'ws://127.0.0.1:${multiplexer.boundPort}/ws?deviceId=control-device'
      '&token=${Uri.encodeQueryComponent(body['wsToken'] as String)}',
    );
    final device = await _EncryptedStoreDevice.connect(
      socket,
      apiKey: 'control-key',
    );
    addTearDown(device.close);
    expect(clientServer.isControlDevice('control-device'), isTrue);
    return device;
  }

  Future<void> beginControlRestore(
    _EncryptedStoreDevice controlDevice,
    String requestId,
  ) async {
    final requested = clientServer.restoreRequestEvents.first;
    await controlDevice.send({
      'type': 'restore_request',
      'requestId': requestId,
      'capabilities': {'restoreReadCut': true, 'transferBatchAck': true},
    });
    final request = await requested.timeout(const Duration(seconds: 5));
    clientServer.beginRestoreSession(
      request['_deviceId'] as String,
      requestId,
      supportsRestoreReadCut: request['capabilities']['restoreReadCut'] == true,
    );
  }

  test('capture capability probes are nonmutating, authenticated and retryable', () async {
    final captures = <Map<String, dynamic>>[];
    final overwrites = <Map<String, dynamic>>[];
    final captureSubscription = clientServer.liveStateCaptureEvents.listen(captures.add);
    final overwriteSubscription = clientServer.centralOverwriteRequestEvents.listen(overwrites.add);
    addTearDown(captureSubscription.cancel);
    addTearDown(overwriteSubscription.cancel);
    for (var attempt = 0; attempt < 2; attempt++) {
      final response = storeDevice.messages.firstWhere((message) =>
          message['type'] == 'live_state_capture_capabilities_ack');
      await storeDevice.send({
        'type': 'live_state_capture_capabilities',
        'requestId': 'probe-1', 'messageId': 'same-read-only-probe',
      });
      expect(await response.timeout(const Duration(seconds: 5)), containsPair('requestId', 'probe-1'));
    }
    final response = storeDevice.messages.firstWhere((message) =>
        message['type'] == 'live_state_capture_capabilities_ack');
    await storeDevice.send({'type': 'live_state_capture_capabilities', 'requestId': 'probe-2'});
    final ack = await response.timeout(const Duration(seconds: 5));
    expect(ack['protocolVersion'], 1);
    expect(ack['supported'], true);
    expect(ack['storeId'], 'store-1');
    expect(ack['resetRequestType'], 'central_overwrite_request');
    expect(ack['resetRequiresNewSourceDatabaseId'], true);
    expect(captures, isEmpty);
    expect(overwrites, isEmpty);
    final rejected = storeDevice.messages.firstWhere((message) =>
        message['type'] == 'live_state_capture_error');
    await storeDevice.send({'type': 'live_state_capture_capabilities', 'requestId': ''});
    expect((await rejected.timeout(const Duration(seconds: 5)))['code'], 'invalid_capability_request');
  });

  test('capture capability probe rejects Control credentials without touching state', () async {
    final control = await connectControlDevice();
    final rejected = control.messages.firstWhere((message) =>
        message['type'] == 'live_state_capture_error');
    await control.send({'type': 'live_state_capture_capabilities', 'requestId': 'control-probe'});
    expect((await rejected.timeout(const Duration(seconds: 5)))['code'], 'unauthorized_source');
  });

  test(
    'capture transport binds role and store, keeps immutable bytes, and retries reach receiver',
    () async {
      final received = <Map<String, dynamic>>[];
      final subscription = clientServer.liveStateCaptureEvents.listen(
        received.add,
      );
      addTearDown(subscription.cancel);
      const chunk = {
        'type': 'live_state_capture_chunk',
        'messageId': 'same-transport-message',
        'protocolVersion': 1,
        'requestId': 'capture-1',
        'sourceDatabaseId': '001',
        'captureRevision': '9007199254740993',
        'previousRevision': '0',
        'chunkNumber': 1,
        'recordsJson': '[ {"ID":1,"Quantity":-1} ]',
        'sha256': 'immutable-hash',
        '_deviceId': 'forged',
        '_boundStoreId': 'forged',
      };
      await storeDevice.send(chunk);
      await storeDevice.send(chunk);
      for (
        var attempts = 0;
        received.length < 2 && attempts < 100;
        attempts++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(received, hasLength(2));
      expect(received.first['_deviceId'], 'store-device');
      expect(received.first['_boundStoreId'], 'store-1');
      expect(received.first['recordsJson'], chunk['recordsJson']);
      expect(received.first['captureRevision'], chunk['captureRevision']);
      final ack = storeDevice.messages.firstWhere(
        (message) => message['type'] == 'live_state_capture_chunk_ack',
      );
      await clientServer.sendCaptureResponse(
        received.first['_connectionId'] as String,
        'store-device',
        {
          'type': 'live_state_capture_chunk_ack',
          'requestId': 'capture-1',
          'captureRevision': '9007199254740993',
          'sha256': 'immutable-hash',
        },
      );
      expect(
        (await ack.timeout(const Duration(seconds: 5)))['captureRevision'],
        '9007199254740993',
      );
      final rejected = storeDevice.messages.firstWhere(
        (message) => message['type'] == 'live_state_capture_error',
      );
      await storeDevice.send({...chunk, 'storeId': 'other-store'});
      expect(
        (await rejected.timeout(const Duration(seconds: 5)))['code'],
        'unauthorized_source',
      );
      expect(received, hasLength(2));
    },
  );

  test('authenticated Control cannot publish authoritative captures', () async {
    final control = await connectControlDevice();
    final received = <Map<String, dynamic>>[];
    final subscription = clientServer.liveStateCaptureEvents.listen(
      received.add,
    );
    addTearDown(subscription.cancel);
    final rejected = control.messages.firstWhere(
      (message) => message['type'] == 'live_state_capture_error',
    );
    await control.send({
      'type': 'live_state_capture_begin',
      'requestId': 'forged-authority',
      'sourceDatabaseId': 'database-1',
      'captureRevision': '1',
    });
    expect(
      (await rejected.timeout(const Duration(seconds: 5)))['code'],
      'unauthorized_source',
    );
    expect(received, isEmpty);
  });

  test(
    'restore completion precedes buffered mixed live events over encrypted wire',
    () async {
      final controlDevice = await connectControlDevice();
      final messages = <Map<String, dynamic>>[];
      final subscription = controlDevice.messages
          .where(
            (message) =>
                message['type'] == 'restore_complete' ||
                message['eventType'] == 'data_sync' ||
                message['eventType'] == 'table_state_changed',
          )
          .listen(messages.add);
      addTearDown(subscription.cancel);
      await beginControlRestore(controlDevice, 'restore-1');
      await clientServer.broadcastSystemEventToStore('store-1', 'data_sync', {
        'sequence': 1,
      });
      await clientServer.broadcastSystemEventToStore(
        'store-1',
        'table_state_changed',
        {'sequence': 2, 'ordersIntent': 'clear', 'snapshotVersion': 3},
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(messages, isEmpty);
      clientServer.sendRestoreComplete(
        'stale-connection',
        requestId: 'restore-1',
        totalTables: 4,
        totalRows: 2,
        deviceId: 'control-device',
      );
      final received = controlDevice.messages
          .where((message) => message['eventType'] == 'table_state_changed')
          .first;
      await clientServer.endRestoreSession('control-device', 'restore-1');
      await received.timeout(const Duration(seconds: 5));
      expect(messages.map((message) => message['type']), [
        'restore_complete',
        'SystemEvent',
        'SystemEvent',
      ]);
      expect(messages.skip(1).map((message) => message['data']['sequence']), [
        1,
        2,
      ]);
      expect(clientServer.isRestoreInProgress('control-device'), isFalse);
    },
  );

  test(
    'superseded restore cannot release the newer session live backlog',
    () async {
      final controlDevice = await connectControlDevice();
      await beginControlRestore(controlDevice, 'older');
      await clientServer.broadcastSystemEventToStore('store-1', 'data_sync', {
        'sequence': 1,
      });
      expect(
        () => clientServer.beginRestoreSession('control-device', 'unsupported'),
        throwsStateError,
      );
      expect(clientServer.currentRestoreRequestId('control-device'), 'older');
      await beginControlRestore(controlDevice, 'newer');
      await clientServer.endRestoreSession('control-device', 'older');
      expect(clientServer.currentRestoreRequestId('control-device'), 'newer');
      final received = controlDevice.messages
          .where((message) => message['eventType'] == 'data_sync')
          .first;
      await clientServer.endRestoreSession('control-device', 'newer');
      expect(
        (await received.timeout(
          const Duration(seconds: 5),
        ))['data']['sequence'],
        1,
      );
      expect(clientServer.isRestoreInProgress('control-device'), isFalse);
    },
  );

  test(
    'negotiated Control backlog overflow reports failure and closes for recovery',
    () async {
      final controlDevice = await connectControlDevice();
      final received = controlDevice.messages
          .where((message) => message['type'] == 'restore_error')
          .first;
      await beginControlRestore(controlDevice, 'overflow');
      for (var index = 0; index <= 1000; index++) {
        await clientServer.broadcastSystemEventToStore('store-1', 'data_sync', {
          'sequence': index,
        });
      }
      final error = await received.timeout(const Duration(seconds: 5));
      expect(error['requestId'], 'overflow');
      expect(error['requiresRestore'], isTrue);
      await controlDevice.socket.done.timeout(const Duration(seconds: 5));
      expect(controlDevice.socket.closeCode, WebSocketStatus.policyViolation);
    },
  );

  test(
    'read-cut ACK fences the client prefix before any restore rows',
    () async {
      final controlDevice = await connectControlDevice();
      await beginControlRestore(controlDevice, 'pinned');
      final marker = controlDevice.messages
          .where((message) => message['type'] == 'restore_read_cut')
          .first;
      final restored = controlDevice.messages
          .where((message) => message['type'] == 'restore_data')
          .first;
      final boundaryAck = clientServer.waitForRestoreBatchAck(
        deviceId: 'control-device',
        requestId: 'pinned',
        tableName: '__read_cut__',
        batchNumber: 1,
        timeout: const Duration(seconds: 5),
      );
      var rowsSent = false;
      final transfer = boundaryAck.then((ack) {
        expect(ack, isNotNull);
        rowsSent = true;
        clientServer.sendRestoreData(
          'stale-connection',
          requestId: 'pinned',
          tableName: 'OrderArticle',
          records: [
            {'ID': 102, 'Quantity': 2},
          ],
          batchNumber: 1,
          totalBatches: 1,
          deviceId: 'control-device',
        );
      });
      await clientServer.sendRestoreReadCut(
        'stale-connection',
        deviceId: 'control-device',
        requestId: 'pinned',
        tables: [
          'RestaurantTable',
          'RestaurantSubTable',
          'TableOrder',
          'OrderArticle',
        ],
      );
      expect((await marker)['requestId'], 'pinned');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(rowsSent, isFalse);
      await controlDevice.send({
        'type': 'restore_batch_ack',
        'requestId': 'pinned',
        'tableName': '__read_cut__',
        'batchNumber': 1,
      });
      await transfer;
      expect((await restored.timeout(const Duration(seconds: 5)))['records'], [
        {'ID': 102, 'Quantity': 2},
      ]);
      await clientServer.endRestoreSession('control-device', 'pinned');
    },
  );

  for (final scenario in [
    (deviceId: 'store-device', advertised: false),
    (deviceId: 'store-device', advertised: true),
    (deviceId: 'control-device', advertised: false),
  ]) {
    test(
      '${scenario.deviceId} restore without negotiated Control replay '
      '(advertised=${scenario.advertised}) stays live past buffer limit',
      () async {
        final device = scenario.deviceId == 'store-device'
            ? storeDevice
            : await connectControlDevice();
        clientServer.beginRestoreSession(
          scenario.deviceId,
          'manual',
          supportsRestoreReadCut: scenario.advertised,
        );
        expect(
          () =>
              clientServer.captureRestoreReplayCut(scenario.deviceId, 'manual'),
          throwsStateError,
        );
        final received = device.messages
            .where(
              (message) =>
                  message['eventType'] == 'data_sync' ||
                  message['eventType'] == 'table_state_changed',
            )
            .take(1001)
            .toList();
        for (var index = 0; index <= 1000; index++) {
          await clientServer.broadcastSystemEventToStore(
            'store-1',
            index.isEven ? 'data_sync' : 'table_state_changed',
            {'sequence': index},
          );
        }
        final delivered = await received.timeout(const Duration(seconds: 10));
        expect(
          delivered.map((message) => message['data']['sequence']),
          List.generate(1001, (index) => index),
        );
        expect(device.socket.readyState, WebSocket.open);
        expect(clientServer.isRestoreInProgress(scenario.deviceId), isTrue);
        await clientServer.endRestoreSession(scenario.deviceId, 'manual');
        expect(clientServer.isRestoreInProgress(scenario.deviceId), isFalse);
        expect(device.socket.readyState, WebSocket.open);
      },
    );
  }

  test(
    'manual restore failure reports error without closing its socket',
    () async {
      clientServer.beginRestoreSession('store-device', 'manual-failure');
      final received = storeDevice.messages
          .where((message) => message['type'] == 'restore_error')
          .first;
      await clientServer.failRestoreSession(
        'store-device',
        'manual-failure',
        StateError('Read failed'),
      );
      expect(
        (await received.timeout(const Duration(seconds: 5)))['requestId'],
        'manual-failure',
      );
      expect(clientServer.isRestoreInProgress('store-device'), isFalse);
      expect(storeDevice.socket.readyState, WebSocket.open);
    },
  );

  Future<_HttpResult> request(String method, String path) async {
    final request = await httpClient.openUrl(
      method,
      Uri.parse('http://127.0.0.1:${multiplexer.boundPort}$path'),
    );
    final response = await request.close();
    return _HttpResult(
      response.statusCode,
      await utf8.decoder.bind(response).join(),
    );
  }

  Map<String, dynamic> successfulResponse(Map<String, dynamic> bridgeRequest) {
    return {
      'type': remoteTpvHttpResponseMessageType,
      'version': remoteTpvProtocolVersion,
      'requestId': bridgeRequest['requestId'],
      'statusCode': HttpStatus.ok,
      'headers': {'content-type': 'application/json; charset=utf-8'},
      'bodyBase64': base64Encode(utf8.encode(jsonEncode({'ok': true}))),
    };
  }

  test('relays an authenticated request to the selected store', () async {
    final bridgeRequestFuture = storeDevice.requests.first;
    final browserRequestFuture = request(
      'GET',
      '/client-1/api/remote-tpv/v1/table-state?storeId=store-1&limit=1',
    );
    final bridgeRequest = await bridgeRequestFuture;

    expect(bridgeRequest['path'], '$remoteTpvApiPrefix/table-state');
    expect(bridgeRequest['query'], 'storeId=store-1&limit=1');
    expect(bridgeRequest['authContext']['storeId'], 'store-1');
    await storeDevice.send(successfulResponse(bridgeRequest));

    final browserResponse = await browserRequestFuture;
    expect(browserResponse.statusCode, HttpStatus.ok);
    expect(jsonDecode(browserResponse.body), {'ok': true});
  });

  test('does not allow the browser query to switch the fixed store', () async {
    final browserResponse = await request(
      'GET',
      '/client-1/api/remote-tpv/v1/table-state?storeId=store-2',
    );
    final body = jsonDecode(browserResponse.body) as Map<String, dynamic>;

    expect(browserResponse.statusCode, HttpStatus.forbidden);
    expect(body['error']['code'], 'remote_tpv_store_scope_denied');
  });

  test(
    'rejects a mismatched store response without waiting for timeout',
    () async {
      final bridgeRequestFuture = storeDevice.requests.first;
      final browserRequestFuture = request(
        'GET',
        '/client-1/api/remote-tpv/v1/table-state',
      );
      final bridgeRequest = await bridgeRequestFuture;
      await storeDevice.send({
        ...successfulResponse(bridgeRequest),
        'requestId': 'unrelated-request',
      });

      final browserResponse = await browserRequestFuture;
      final body = jsonDecode(browserResponse.body) as Map<String, dynamic>;
      expect(browserResponse.statusCode, HttpStatus.badGateway);
      expect(body['error']['code'], 'remote_tpv_response_id_mismatch');
    },
  );

  test('completes a browser request when the store disconnects', () async {
    final bridgeRequestFuture = storeDevice.requests.first;
    final browserRequestFuture = request(
      'GET',
      '/client-1/api/remote-tpv/v1/table-state',
    );
    await bridgeRequestFuture;
    await storeDevice.close();

    final browserResponse = await browserRequestFuture;
    final body = jsonDecode(browserResponse.body) as Map<String, dynamic>;
    expect(browserResponse.statusCode, HttpStatus.badGateway);
    expect(body['error']['code'], 'empty_store_response');
  });
}
