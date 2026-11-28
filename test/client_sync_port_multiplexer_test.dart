import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:central/data/database_provider.dart';
import 'package:central/models/sync_tiers.dart';
import 'package:central/repositories/connection_api_key_repository.dart';
import 'package:central/services/central_server_manager.dart';
import 'package:central/services/client_sync_server.dart';
import 'package:flutter_test/flutter_test.dart';

class _ConnectionKeyDatabaseProvider extends DatabaseProvider {
  final rows = <Map<String, dynamic>>[];

  @override
  bool get isSqlServer => true;

  @override
  Future<void> init() async {}

  @override
  Future<void> execute(String sql, [List<dynamic>? arguments]) async {}

  @override
  Future<List<Map<String, dynamic>>> query(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    if (table != 'ConnectionApiKeys') return const [];
    return rows
        .where((row) {
          if (where == null) return true;
          if (where == 'ApiKey = ?') {
            return row['ApiKey'] == whereArgs?[0];
          }
          if (where == 'ApiKey = ? AND TERMId = ?') {
            return row['ApiKey'] == whereArgs?[0] &&
                row['TERMId'] == whereArgs?[1];
          }
          if (where == 'ApiKey = ? AND TERMId = ? AND ClientId = ?') {
            return row['ApiKey'] == whereArgs?[0] &&
                row['TERMId'] == whereArgs?[1] &&
                row['ClientId'] == whereArgs?[2];
          }
          if (where == 'ClientId = ?') {
            return row['ClientId'] == whereArgs?[0];
          }
          return false;
        })
        .map(Map<String, dynamic>.from)
        .toList(growable: false);
  }

  @override
  Future<List<Map<String, dynamic>>> rawQuery(
    String sql, [
    List<dynamic>? arguments,
  ]) async =>
      const [];

  @override
  Future<int> insert(String table, Map<String, dynamic> values) async => 1;

  @override
  Future<int> update(
    String table,
    Map<String, dynamic> values, {
    String? where,
    List<dynamic>? whereArgs,
  }) async =>
      1;

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
  }) async =>
      1;

  @override
  Future<void> dispose() async {}
}

void main() {
  for (final setupFails in [false, true]) {
    test('Control replica polling ${setupFails ? 'reports failure without a token' : 'returns promptly and runs preparation only once'}', () async {
      final db = _ConnectionKeyDatabaseProvider()
        ..rows.add({
          'ID': 1, 'ClientId': 'CLIENT-A', 'ApiKey': 'CK-CONTROL',
          'KeyType': 'aplicacion_control', 'TERMId': 'T-888',
          'STOREId': 'S1', 'IsActive': 1,
        });
      final keyRepository = ConnectionApiKeyRepository(db);
      final multiplexer = ClientSyncPortMultiplexer(port: 0, connectionApiKeyRepo: keyRepository);
      final releasePreparation = Completer<void>();
      var preparationCalls = 0;
      final server = ClientSyncServer(
        clientId: 'CLIENT-A',
        port: 0,
        connectionApiKeyRepo: keyRepository,
        onDeviceAuthenticated: (deviceId, {storeId, keyType}) async {
          expect(deviceId, 'T-888');
          expect(storeId, 'S1');
          expect(keyType, 'aplicacion_control');
          preparationCalls++;
          await releasePreparation.future;
          if (setupFails) throw StateError('Replica verification failed');
        },
      );
      final httpClient = HttpClient();
      Future<(int, Map<String, dynamic>)> authenticate({String apiKey = 'CK-CONTROL', String storeId = 'S1'}) async {
        final request = await httpClient.post('127.0.0.1', multiplexer.boundPort!, '/api/Sync/authenticate');
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode({
          'apiKey': apiKey, 'termId': 'T-888', 'storeId': storeId,
          'supportsReplicaPreparationPolling': true,
        }));
        final response = await request.close();
        final body = jsonDecode(await utf8.decoder.bind(response).join()) as Map<String, dynamic>;
        return (response.statusCode, body);
      }
      try {
        await multiplexer.start();
        await multiplexer.addClient(server);
        for (var poll = 0; poll < 2; poll++) {
          final (status, body) = await authenticate().timeout(const Duration(seconds: 2));
          expect(status, HttpStatus.accepted);
          expect(body['replicaPreparationPending'], isTrue);
          expect(body, isNot(contains('wsToken')));
          expect(releasePreparation.isCompleted, isFalse);
          expect(preparationCalls, 1);
        }
        final (invalidStatus, invalidBody) = await authenticate(apiKey: 'INVALID');
        expect(invalidStatus, HttpStatus.forbidden);
        expect(invalidBody, isNot(contains('wsToken')));
        expect(preparationCalls, 1);
        final (invalidStoreStatus, invalidStoreBody) = await authenticate(storeId: 'S2');
        expect(invalidStoreStatus, HttpStatus.forbidden);
        expect(invalidStoreBody, isNot(contains('wsToken')));
        expect(preparationCalls, 1);

        releasePreparation.complete();
        await Future<void>.delayed(Duration.zero);
        final (status, body) = await authenticate();
        expect(status, setupFails ? HttpStatus.serviceUnavailable : HttpStatus.ok);
        expect(body['success'], !setupFails);
        expect(preparationCalls, 1);
        expect(body.containsKey('wsToken'), !setupFails);
      } finally {
        if (!releasePreparation.isCompleted) releasePreparation.complete();
        httpClient.close(force: true);
        await server.dispose();
        await multiplexer.stop();
      }
    });
  }

  for (final setupFails in [false, true]) {
    test('Control replica preparation ${setupFails ? 'failure rejects authentication' : 'finishes before authentication succeeds'}', () async {
      final db = _ConnectionKeyDatabaseProvider()
        ..rows.add({
          'ID': 1,
          'ClientId': 'CLIENT-A',
          'ApiKey': 'CK-CONTROL',
          'KeyType': 'aplicacion_control',
          'TERMId': 'T-888',
          'STOREId': 'S1',
          'IsActive': 1,
        });
      final keyRepository = ConnectionApiKeyRepository(db);
      final multiplexer = ClientSyncPortMultiplexer(
        port: 0,
        connectionApiKeyRepo: keyRepository,
      );
      var setupCompleted = false;
      final server = ClientSyncServer(
        clientId: 'CLIENT-A',
        port: 0,
        connectionApiKeyRepo: keyRepository,
        onDeviceAuthenticated: createControlReplicaAuthenticationHandler(
          synchronizeReplica: ({required controlTermId, required sourceStoreId, required tables}) async {
            expect(controlTermId, 'T-888');
            expect(sourceStoreId, 'S1');
            expect(tables, orderedEquals(kControlReplicaTables));
            await Future<void>.value();
            if (setupFails) throw StateError('Replica verification failed');
            setupCompleted = true;
          },
        ),
      );
      final httpClient = HttpClient();
      try {
        await multiplexer.start();
        await multiplexer.addClient(server);
        final request = await httpClient.post(
          '127.0.0.1', multiplexer.boundPort!, '/api/Sync/authenticate',
        );
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode({
          'apiKey': 'CK-CONTROL', 'termId': 'T-888', 'storeId': 'S1',
        }));
        final response = await request.close();
        final decoded = jsonDecode(await utf8.decoder.bind(response).join()) as Map<String, dynamic>;

        expect(response.statusCode, setupFails ? HttpStatus.serviceUnavailable : HttpStatus.ok);
        expect(decoded['success'], !setupFails);
        expect(setupCompleted, !setupFails);
        if (setupFails) {
          expect(decoded, isNot(contains('wsToken')));
        } else {
          expect(decoded['wsToken'], isA<String>());
        }
      } finally {
        httpClient.close(force: true);
        await server.dispose();
        await multiplexer.stop();
      }
    });
  }

  test('shared port routes sync authentication by connection API key',
      () async {
    final db = _ConnectionKeyDatabaseProvider()
      ..rows.addAll([
        {
          'ID': 1,
          'ClientId': 'CLIENT-A',
          'ApiKey': 'CK-A',
          'KeyType': 'servidor_tienda',
          'TERMId': 'TPV-A',
          'STOREId': 'STORE-A',
          'IsActive': 1,
        },
        {
          'ID': 2,
          'ClientId': 'CLIENT-B',
          'ApiKey': 'CK-B',
          'KeyType': 'servidor_tienda',
          'TERMId': 'TPV-B',
          'STOREId': 'STORE-B',
          'IsActive': 1,
        },
      ]);
    final keyRepository = ConnectionApiKeyRepository(db);
    final multiplexer = ClientSyncPortMultiplexer(
      port: 0,
      connectionApiKeyRepo: keyRepository,
    );
    final serverA = ClientSyncServer(
      clientId: 'CLIENT-A',
      port: 0,
      connectionApiKeyRepo: keyRepository,
    );
    final serverB = ClientSyncServer(
      clientId: 'CLIENT-B',
      port: 0,
      connectionApiKeyRepo: keyRepository,
    );
    final httpClient = HttpClient();

    try {
      await multiplexer.start();
      await multiplexer.addClient(serverA);
      await multiplexer.addClient(serverB);

      final request = await httpClient.post(
        '127.0.0.1',
        multiplexer.boundPort!,
        '/api/Sync/authenticate',
      );
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode({
        'apiKey': 'CK-B',
        'termId': 'TPV-B',
        'storeId': 'STORE-B',
      }));

      final response = await request.close();
      final responseBody = await utf8.decoder.bind(response).join();
      final decoded = jsonDecode(responseBody) as Map<String, dynamic>;

      expect(response.statusCode, HttpStatus.ok);
      expect(decoded['success'], isTrue);
      expect(decoded['wsToken'], isA<String>());
    } finally {
      httpClient.close(force: true);
      await serverA.dispose();
      await serverB.dispose();
      await multiplexer.stop();
    }
  });

  test('shared port serves client-prefixed REST docs and spec', () async {
    final multiplexer = ClientSyncPortMultiplexer(port: 0);
    final serverA = ClientSyncServer(
      clientId: ClientSyncServer.swaggerDocsClientId,
      port: 0,
    );
    final serverB = ClientSyncServer(clientId: 'CLIENT-B', port: 0);
    final httpClient = HttpClient();

    try {
      await multiplexer.start();
      await multiplexer.addClient(serverA);
      await multiplexer.addClient(serverB);

      final specRequest = await httpClient.get(
        '127.0.0.1',
        multiplexer.boundPort!,
        '/${ClientSyncServer.swaggerDocsClientId}/api/v1/swagger.json',
      );
      final specResponse = await specRequest.close();
      final specBody = await utf8.decoder.bind(specResponse).join();
      expect(specResponse.statusCode, HttpStatus.ok, reason: specBody);
      final specJson = jsonDecode(specBody) as Map<String, dynamic>;
      final servers = specJson['servers'] as List<dynamic>;
      final firstServer = servers.first as Map<String, dynamic>;

      expect(specResponse.statusCode, HttpStatus.ok);
      expect(
        firstServer['url'],
        '/${ClientSyncServer.swaggerDocsClientId}',
      );
      expect(
        firstServer['description'],
        contains(ClientSyncServer.swaggerDocsClientId),
      );

      final schemas =
          (specJson['components'] as Map<String, dynamic>)['schemas']
              as Map<String, dynamic>;
      final articlesWrite =
          schemas['ArticlesRecordWrite'] as Map<String, dynamic>;
      final articleCategoriesWrite =
          schemas['ArticleCategoriesRecordWrite'] as Map<String, dynamic>;
      expect(
        (articlesWrite['properties'] as Map<String, dynamic>)['Description'],
        isNotNull,
      );
      expect(
        (articlesWrite['properties'] as Map<String, dynamic>)['ProductItem'],
        isNotNull,
      );
      expect(
        (articleCategoriesWrite['properties'] as Map<String, dynamic>)['Description'],
        isNotNull,
      );
      final articlesRead = schemas['ArticlesRecord'] as Map<String, dynamic>;
      expect(
        (articlesRead['properties'] as Map<String, dynamic>)['FamilyDescription'],
        isNotNull,
      );
        final articlePut = (specJson['paths'] as Map<String, dynamic>)
          ['/api/v1/data/Articles/{id}'] as Map<String, dynamic>;
        final articlePutResponses =
          articlePut['put'] as Map<String, dynamic>;
        final articlePutResponse =
          (articlePutResponses['responses'] as Map<String, dynamic>)['200']
            as Map<String, dynamic>;
        final articlePutRecord =
          (((articlePutResponse['content'] as Map<String, dynamic>)
                ['application/json'] as Map<String, dynamic>)['schema']
              as Map<String, dynamic>)['properties']
            as Map<String, dynamic>;
        expect(
        (articlePutRecord['record'] as Map<String, dynamic>)['\$ref'],
        '#/components/schemas/ArticlesRecord',
        );
      final articleCategoriesRead =
          schemas['ArticleCategoriesRecord'] as Map<String, dynamic>;
      expect(
        (articleCategoriesRead['properties'] as Map<String, dynamic>)['CategoryType'],
        isNotNull,
      );
      expect(schemas, contains('TaxTypesRecord'));
      expect(schemas, contains('TaxCategoriesRecord'));

      final docsRequest = await httpClient.get(
        '127.0.0.1',
        multiplexer.boundPort!,
        '/${ClientSyncServer.swaggerDocsClientId}/api/v1/docs',
      );
      final docsResponse = await docsRequest.close();
      final docsBody = await utf8.decoder.bind(docsResponse).join();

      expect(docsResponse.statusCode, HttpStatus.ok);
      expect(docsBody, contains('url: "swagger.json"'));

      final disabledClientDocsRequest = await httpClient.get(
        '127.0.0.1',
        multiplexer.boundPort!,
        '/CLIENT-B/api/v1/docs',
      );
      final disabledClientDocsResponse = await disabledClientDocsRequest.close();

      expect(disabledClientDocsResponse.statusCode, HttpStatus.notFound);

      final legacyDocsRequest = await httpClient.get(
        '127.0.0.1',
        multiplexer.boundPort!,
        '/api/v1/docs',
      );
      final legacyDocsResponse = await legacyDocsRequest.close();

      expect(legacyDocsResponse.statusCode, HttpStatus.unauthorized);
    } finally {
      httpClient.close(force: true);
      await serverA.dispose();
      await serverB.dispose();
      await multiplexer.stop();
    }
  });
}
