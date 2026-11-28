import 'dart:convert';

import 'package:central/services/remote_tpv_protocol.dart';
import 'package:flutter_test/flutter_test.dart';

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

  test('round trips the authenticated remote tables request', () {
    final request = RemoteTpvHttpRequest(
      requestId: 'request-1',
      method: 'GET',
      path: '/api/remote-tpv/v1/tables',
      query: 'areaId=2',
      headers: const <String, String>{
        'accept': 'application/json',
        'if-none-match': '"tables-7"',
      },
      bodyBytes: const <int>[],
      authContext: authContext,
    );

    final decoded = RemoteTpvHttpRequest.fromJson(
      jsonDecode(jsonEncode(request.toJson())) as Map<String, dynamic>,
    );

    expect(decoded.path, '/api/remote-tpv/v1/tables');
    expect(decoded.authContext.storeId, 'store-1');
    expect(decoded.headers['if-none-match'], '"tables-7"');
  });

  test('does not forward browser credentials', () {
    final headers = sanitizeRemoteTpvHeaders({
      'Accept': 'application/json',
      'Authorization': 'Bearer browser-token',
      'Cookie': 'session=browser-cookie',
      'If-Match': '"v3"',
      'X-Correlation-Id': 'corr-2',
    });

    expect(headers, {
      'accept': 'application/json',
      'if-match': '"v3"',
      'x-correlation-id': 'corr-2',
    });
  });
}