import 'dart:convert';
import 'dart:io';

import 'package:central/services/remote_tpv_api_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late HttpServer server;
  late RemoteTpvApiClient client;
  late List<Map<String, dynamic>> associationRequests;

  setUp(() async {
    associationRequests = <Map<String, dynamic>>[];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
        if (request.uri.path == '/client-1/api/remote-tpv/v1/auth/login' &&
          request.method == 'POST') {
        request.response.headers.add(
          HttpHeaders.setCookieHeader,
          'remote_tpv_session_client-1=session-value; Path=/; HttpOnly',
        );
        request.response.headers.add(
          HttpHeaders.setCookieHeader,
          'remote_tpv_csrf_client-1=csrf-value; Path=/',
        );
        request.response
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'csrfToken': 'csrf-value'}));
        } else if (request.uri.path == '/client-1/api/remote-tpv/v1/bootstrap' &&
          request.method == 'GET') {
          final expectedEtag = request.uri.queryParameters['scope'] == 'second'
              ? '"bootstrap-2"'
              : '"bootstrap-1"';
          if (request.headers.value('if-none-match') == expectedEtag) {
          request.response.statusCode = HttpStatus.notModified;
        } else {
          request.response
              ..headers.set('etag', expectedEtag)
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'storeId': 'store-1'}));
        }
            } else if (request.uri.path ==
                    '/client-1/api/remote-tpv/v1/catalog-write' &&
          request.method == 'POST') {
        request.response
                ..statusCode = request.headers.value('x-csrf-token') == 'csrf-value' &&
                        request.headers.value('idempotency-key') == 'create-1'
              ? HttpStatus.ok
              : HttpStatus.forbidden
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'ok': true}));
      } else if (request.uri.path ==
              '/client-1/api/remote-tpv/v1/menus/7/plates/8/items/9' &&
          request.method == 'PATCH') {
        final body = jsonDecode(await utf8.decoder.bind(request).join());
        associationRequests.add(Map<String, dynamic>.from(body as Map));
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'ok': true}));
      } else {
        request.response.statusCode = HttpStatus.notFound;
      }
      await request.response.close();
    });
    client = RemoteTpvApiClient(
      port: server.port,
      clientAlias: 'client-1',
    );
  });

  tearDown(() async {
    client.dispose();
    await server.close(force: true);
  });

  test('keeps session and csrf cookies for mutations', () async {
    final login = await client.login(
      username: 'admin',
      password: 'password',
      storeId: 'store-1',
    );

    expect(login.statusCode, HttpStatus.ok);
    expect(client.csrfToken, 'csrf-value');

    final response = await client.request(
      'POST',
      '/catalog-write',
      idempotencyKey: 'create-1',
    );

    expect(response.statusCode, HttpStatus.ok);
  });

  test('reuses a cached ETag for conditional reads', () async {
    final first = await client.get('/bootstrap');
    final second = await client.get('/bootstrap');

    expect(first.statusCode, HttpStatus.ok);
    expect(first.etag, '"bootstrap-1"');
    expect(second.isNotModified, isTrue);
  });

  test('keeps ETags separate for different query filters', () async {
    final first = await client.get(
      '/bootstrap',
      queryParameters: {'scope': 'first'},
    );
    final second = await client.get(
      '/bootstrap',
      queryParameters: {'scope': 'second'},
    );
    final third = await client.get(
      '/bootstrap',
      queryParameters: {'scope': 'first'},
    );

    expect(first.etag, '"bootstrap-1"');
    expect(second.etag, '"bootstrap-2"');
    expect(third.isNotModified, isTrue);
  });

  test('supports nested menu item modifier association replacement', () async {
    final response = await client.request(
      'PATCH',
      '/menus/7/plates/8/items/9',
      body: {
        'articleGroupModifiers': [101, 202],
      },
    );

    expect(response.statusCode, HttpStatus.ok);
    expect(associationRequests, [
      {
        'articleGroupModifiers': [101, 202],
      },
    ]);
  });
}