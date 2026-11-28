import 'dart:convert';
import 'dart:io';

import 'package:central/data/database_provider.dart';
import 'package:central/services/client_sync_server.dart';
import 'package:central/services/remote_tpv_auth_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryDatabaseProvider implements DatabaseProvider {
  final Map<String, List<Map<String, dynamic>>> _tables = {};
  final Map<String, int> _nextIds = {};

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
    final rows = _tables[table] ?? const <Map<String, dynamic>>[];
    return rows
        .where((row) => _matches(row, where, whereArgs))
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> rawQuery(
    String sql, [
    List<dynamic>? arguments,
  ]) async => <Map<String, dynamic>>[];

  @override
  Future<int> insert(String table, Map<String, dynamic> values) async {
    final id = (_nextIds[table] ?? 0) + 1;
    _nextIds[table] = id;
    final row = Map<String, dynamic>.from(values)..['ID'] = id;
    if (table == 'CentralUsers') {
      row.putIfAbsent('IsActive', () => 1);
      row.putIfAbsent('FailedLoginCount', () => 0);
    }
    if (table == 'CentralUserClientGrants' ||
        table == 'CentralUserPermissions') {
      row.putIfAbsent('IsActive', () => 1);
    }
    _tables.putIfAbsent(table, () => []).add(row);
    return id;
  }

  @override
  Future<int> update(
    String table,
    Map<String, dynamic> values, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    var count = 0;
    for (final row in _tables[table] ?? <Map<String, dynamic>>[]) {
      if (_matches(row, where, whereArgs)) {
        row.addAll(values);
        count++;
      }
    }
    return count;
  }

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    final rows = _tables[table] ?? <Map<String, dynamic>>[];
    final before = rows.length;
    rows.removeWhere((row) => _matches(row, where, whereArgs));
    return before - rows.length;
  }

  @override
  Future<void> execute(String sql, [List<dynamic>? arguments]) async {}

  @override
  Future<void> dispose() async {}

  @override
  Future<T> withTransaction<T>(Future<T> Function() action) => action();

  bool _matches(
    Map<String, dynamic> row,
    String? where,
    List<dynamic>? whereArgs,
  ) {
    if (where == null || where.trim().isEmpty) return true;
    final args = whereArgs ?? const <dynamic>[];
    var argIndex = 0;
    for (final expression in where.split(RegExp(r'\s+AND\s+', caseSensitive: false))) {
      final match = RegExp(
        r'^\s*\[?([A-Za-z0-9_]+)\]?\s*=\s*(\?|[0-9]+)\s*$',
        caseSensitive: false,
      ).firstMatch(expression);
      if (match == null) return false;
      final column = match.group(1)!;
      final literal = match.group(2)!;
      final expected = literal == '?'
          ? argIndex < args.length
              ? args[argIndex++]
              : null
          : int.parse(literal);
      if (row[column]?.toString() != expected?.toString()) return false;
    }
    return true;
  }
}

void main() {
  late HttpServer httpServer;
  late HttpClient httpClient;
  late ClientSyncServer clientServer;
  late _MemoryDatabaseProvider database;
  late RemoteTpvAuthService authService;

  setUp(() async {
    database = _MemoryDatabaseProvider();
    authService = RemoteTpvAuthService(database);
    await authService.ensureTables();
    await authService.ensureBootstrapAdmin(
      username: 'admin',
      password: 'correct horse battery staple',
    );
    await database.insert('CentralUserClientGrants', {
      'UserId': 1,
      'ClientId': 'client-1',
      'StoreId': 'store-1',
    });
    clientServer = ClientSyncServer(
      clientId: 'client-1',
      port: 0,
      remoteTpvAuthService: authService,
      remoteTpvAuthContextResolver: authService.resolve,
    );
    httpServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    httpServer.listen(clientServer.handleRequest);
    httpClient = HttpClient();
  });

  tearDown(() async {
    httpClient.close(force: true);
    await httpServer.close(force: true);
    await clientServer.dispose();
  });

  Future<_Response> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
  }) async {
    final httpRequest = await httpClient.openUrl(
      method,
      Uri.parse('http://127.0.0.1:${httpServer.port}$path'),
    );
    headers?.forEach(httpRequest.headers.set);
    if (body != null) {
      httpRequest.headers.contentType = ContentType.json;
      httpRequest.write(jsonEncode(body));
    }
    final response = await httpRequest.close();
    return _Response(
      response.statusCode,
      await utf8.decoder.bind(response).join(),
      response.headers[HttpHeaders.setCookieHeader] ?? const <String>[],
    );
  }

  test('login returns session and reloadable CSRF cookies', () async {
    final login = await request(
      'POST',
      '/client-1/api/remote-tpv/v1/auth/login',
      body: {
        'username': 'admin',
        'password': 'correct horse battery staple',
        'storeId': 'store-1',
      },
    );
    final loginBody = jsonDecode(login.body) as Map<String, dynamic>;

    expect(login.statusCode, HttpStatus.ok);
    expect(loginBody['storeId'], 'store-1');
    expect(loginBody['csrfToken'], isNotEmpty);
    expect(login.setCookies, hasLength(2));

    final cookies = login.setCookies
        .map((cookie) => cookie.split(';').first)
        .join('; ');
    final session = await request(
      'GET',
      '/client-1/api/remote-tpv/v1/auth/session',
      headers: {HttpHeaders.cookieHeader: cookies},
    );
    final sessionBody = jsonDecode(session.body) as Map<String, dynamic>;

    expect(session.statusCode, HttpStatus.ok);
    expect(sessionBody['storeId'], 'store-1');
    expect(sessionBody['csrfToken'], loginBody['csrfToken']);
  });

  test('logout requires CSRF and invalidates the session', () async {
    final login = await request(
      'POST',
      '/client-1/api/remote-tpv/v1/auth/login',
      body: {
        'username': 'admin',
        'password': 'correct horse battery staple',
        'storeId': 'store-1',
      },
    );
    final cookies = login.setCookies
        .map((cookie) => cookie.split(';').first)
        .join('; ');
    final csrf = (jsonDecode(login.body) as Map<String, dynamic>)['csrfToken'];

    final withoutCsrf = await request(
      'POST',
      '/client-1/api/remote-tpv/v1/auth/logout',
      headers: {HttpHeaders.cookieHeader: cookies},
    );
    expect(withoutCsrf.statusCode, HttpStatus.unauthorized);

    final logout = await request(
      'POST',
      '/client-1/api/remote-tpv/v1/auth/logout',
      headers: {
        HttpHeaders.cookieHeader: cookies,
        'x-csrf-token': csrf.toString(),
      },
    );
    expect(logout.statusCode, HttpStatus.ok);

    final session = await request(
      'GET',
      '/client-1/api/remote-tpv/v1/auth/session',
      headers: {HttpHeaders.cookieHeader: cookies},
    );
    expect(session.statusCode, HttpStatus.unauthorized);
  });

  test('a session cannot change its selected store through the query', () async {
    final login = await request(
      'POST',
      '/client-1/api/remote-tpv/v1/auth/login',
      body: {
        'username': 'admin',
        'password': 'correct horse battery staple',
        'storeId': 'store-1',
      },
    );
    final cookies = login.setCookies
        .map((cookie) => cookie.split(';').first)
        .join('; ');

    final response = await request(
      'GET',
      '/client-1/api/remote-tpv/v1/tables?storeId=store-2',
      headers: {HttpHeaders.cookieHeader: cookies},
    );
    expect(response.statusCode, HttpStatus.unauthorized);
  });

  test('creates and updates users within a client scope', () async {
    final created = await authService.createUser(
      username: 'operator',
      displayName: 'Store Operator',
      password: 'operator-password',
      clientId: 'client-1',
      storeIds: ['store-1', 'store-2'],
      permissions: ['remote_tpv.access', 'tables.read', 'articles.read'],
    );

    expect(created.username, 'operator');
    expect(created.storeIds, ['store-1', 'store-2']);
    expect(created.permissions, [
      'catalog.articles.read',
      'remote_tpv.access',
      'tables.read',
    ]);
    expect(
      (await authService.getUsersForClient('client-2')),
      isEmpty,
    );
    final allClientUsers = await authService.getUsersForClient(
      'client-2',
      includeUnassigned: true,
    );
    expect(
      allClientUsers.map((user) => user.username),
      containsAll(<String>['admin', 'operator']),
    );
    expect(
      allClientUsers
          .firstWhere((user) => user.username == 'operator')
          .storeIds,
      isEmpty,
    );

    final updated = await authService.updateUser(
      userId: created.userId,
      username: 'operator',
      displayName: 'Senior Operator',
      password: 'new-operator-password',
      clientId: 'client-1',
      storeIds: ['store-3'],
      permissions: ['remote_tpv.access', 'menus.read'],
      isActive: false,
    );

    expect(updated.displayName, 'Senior Operator');
    expect(updated.isActive, isFalse);
    expect(updated.storeIds, ['store-3']);
    expect(updated.permissions, [
      'catalog.menus.read',
      'remote_tpv.access',
    ]);
  });

  test('session permissions normalize legacy catalog names', () async {
    final legacyUser = await authService.createUser(
      username: 'legacy-operator',
      displayName: 'Legacy Operator',
      password: 'legacy-password',
      clientId: 'client-1',
      storeIds: ['store-1'],
      permissions: ['remote_tpv.access'],
    );
    await database.insert('CentralUserPermissions', {
      'UserId': legacyUser.userId,
      'Permission': 'articles.read',
    });

    final login = await request(
      'POST',
      '/client-1/api/remote-tpv/v1/auth/login',
      body: {
        'username': 'legacy-operator',
        'password': 'legacy-password',
        'storeId': 'store-1',
      },
    );
    final cookies = login.setCookies
        .map((cookie) => cookie.split(';').first)
        .join('; ');
    final session = await request(
      'GET',
      '/client-1/api/remote-tpv/v1/auth/session',
      headers: {HttpHeaders.cookieHeader: cookies},
    );
    final sessionBody = jsonDecode(session.body) as Map<String, dynamic>;
    final permissions = (sessionBody['permissions'] as List<dynamic>)
        .map((permission) => permission.toString())
        .toList();

    expect(login.statusCode, HttpStatus.ok);
    expect(session.statusCode, HttpStatus.ok);
    expect(permissions, contains('catalog.articles.read'));
    expect(permissions, isNot(contains('articles.read')));
  });

}

class _Response {
  final int statusCode;
  final String body;
  final List<String> setCookies;

  const _Response(this.statusCode, this.body, this.setCookies);
}
