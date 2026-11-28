import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:central/services/client_sync_server.dart';

void main() {
  late HttpServer httpServer;
  late HttpClient httpClient;

  setUp(() async {
    final clientServer = ClientSyncServer(
      clientId: 'client-1',
      port: 0,
    );
    httpServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    httpServer.listen(clientServer.handleRequest);
    httpClient = HttpClient();
  });

  tearDown(() async {
    httpClient.close(force: true);
    await httpServer.close(force: true);
  });

  test('routes the client-prefixed Remote TPV version path to auth', () async {
    final request = await httpClient.getUrl(
      Uri.parse(
        'http://127.0.0.1:${httpServer.port}/client-1/api/remote-tpv/v1',
      ),
    );
    final response = await request.close();
    final body = jsonDecode(await utf8.decoder.bind(response).join())
        as Map<String, dynamic>;

    expect(response.statusCode, HttpStatus.unauthorized);
    expect(body['error']['code'], 'remote_tpv_authentication_required');
  });

  test('does not treat Remote TPV paths as generic REST paths', () async {
    final request = await httpClient.getUrl(
      Uri.parse(
        'http://127.0.0.1:${httpServer.port}/client-1/api/remote-tpv/v1/tables',
      ),
    );
    final response = await request.close();

    expect(response.statusCode, HttpStatus.unauthorized);
  });
}