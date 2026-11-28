import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random;

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:uuid/uuid.dart';

import '../data/database_provider.dart';
import '../data/db_utils.dart';
import '../models/remote_tpv_user.dart';
import 'remote_tpv_protocol.dart';

const _sessionLifetime = Duration(hours: 8);
const _lockoutDuration = Duration(minutes: 15);
const _maxFailedLoginAttempts = 5;
const _passwordIterations = 120000;
const _sessionCookiePrefix = 'remote_tpv_session_';
const _csrfCookiePrefix = 'remote_tpv_csrf_';
const _legacyPermissionAliases = <String, String>{
  'departments.read': 'catalog.read',
  'departments.write': 'catalog.departments.write',
  'articles.read': 'catalog.articles.read',
  'articles.write': 'catalog.articles.write',
  'menus.read': 'catalog.menus.read',
  'menus.write': 'catalog.menus.write',
  'modifiers.read': 'catalog.modifiers.read',
  'modifiers.write': 'catalog.modifiers.write',
};

class RemoteTpvAuthService {
  final DatabaseProvider _db;
  final Random _random;
  final Uuid _uuid;

  RemoteTpvAuthService(
    this._db, {
    Random? random,
    Uuid? uuid,
  })  : _random = random ?? Random.secure(),
        _uuid = uuid ?? const Uuid();

  String cookieName(String clientId) =>
      '$_sessionCookiePrefix${_safeCookiePart(clientId)}';

  Future<void> ensureTables() async {
    await _db.execute('''
      IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'CentralUsers')
      CREATE TABLE [dbo].[CentralUsers] (
        [ID] [int] IDENTITY(1,1) NOT NULL PRIMARY KEY,
        [Username] [nvarchar](160) NOT NULL,
        [DisplayName] [nvarchar](200) NOT NULL,
        [PasswordHash] [nvarchar](128) NOT NULL,
        [PasswordSalt] [nvarchar](128) NOT NULL,
        [IsActive] [bit] NOT NULL DEFAULT 1,
        [FailedLoginCount] [int] NOT NULL DEFAULT 0,
        [LockedUntil] [datetime2] NULL,
        [CreatedAt] [datetime2] NOT NULL DEFAULT SYSUTCDATETIME(),
        [LastLoginAt] [datetime2] NULL,
        CONSTRAINT [UQ_CentralUsers_Username] UNIQUE ([Username])
      )
    ''');
    await _db.execute('''
      IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'CentralUserClientGrants')
      CREATE TABLE [dbo].[CentralUserClientGrants] (
        [ID] [int] IDENTITY(1,1) NOT NULL PRIMARY KEY,
        [UserId] [int] NOT NULL,
        [ClientId] [nvarchar](100) NOT NULL,
        [StoreId] [nvarchar](100) NOT NULL,
        [IsActive] [bit] NOT NULL DEFAULT 1,
        [CreatedAt] [datetime2] NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT [UQ_CentralUserClientGrants_UserClientStore]
          UNIQUE ([UserId], [ClientId], [StoreId])
      )
    ''');
    await _db.execute('''
      IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'CentralUserPermissions')
      CREATE TABLE [dbo].[CentralUserPermissions] (
        [ID] [int] IDENTITY(1,1) NOT NULL PRIMARY KEY,
        [UserId] [int] NOT NULL,
        [Permission] [nvarchar](160) NOT NULL,
        [IsActive] [bit] NOT NULL DEFAULT 1,
        CONSTRAINT [UQ_CentralUserPermissions_UserPermission]
          UNIQUE ([UserId], [Permission])
      )
    ''');
    await _db.execute('''
      IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'CentralSessions')
      CREATE TABLE [dbo].[CentralSessions] (
        [ID] [int] IDENTITY(1,1) NOT NULL PRIMARY KEY,
        [SessionHash] [nvarchar](128) NOT NULL,
        [UserId] [int] NOT NULL,
        [ClientId] [nvarchar](100) NOT NULL,
        [StoreId] [nvarchar](100) NOT NULL,
        [CsrfTokenHash] [nvarchar](128) NOT NULL,
        [CreatedAt] [datetime2] NOT NULL DEFAULT SYSUTCDATETIME(),
        [LastSeenAt] [datetime2] NOT NULL DEFAULT SYSUTCDATETIME(),
        [ExpiresAt] [datetime2] NOT NULL,
        [UserAgent] [nvarchar](500) NULL,
        [RemoteAddress] [nvarchar](100) NULL,
        [RevokedAt] [datetime2] NULL,
        CONSTRAINT [UQ_CentralSessions_SessionHash] UNIQUE ([SessionHash])
      )
    ''');
    await _db.execute('''
      IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'CentralRemoteTpvAuditLog')
      CREATE TABLE [dbo].[CentralRemoteTpvAuditLog] (
        [ID] [bigint] IDENTITY(1,1) NOT NULL PRIMARY KEY,
        [UserId] [int] NULL,
        [ClientId] [nvarchar](100) NULL,
        [StoreId] [nvarchar](100) NULL,
        [Action] [nvarchar](80) NOT NULL,
        [RequestPath] [nvarchar](500) NULL,
        [CorrelationId] [nvarchar](100) NULL,
        [RemoteAddress] [nvarchar](100) NULL,
        [CreatedAt] [datetime2] NOT NULL DEFAULT SYSUTCDATETIME(),
        [Details] [nvarchar](2000) NULL
      )
    ''');
  }

  Future<void> ensureBootstrapAdmin({
    required String username,
    required String password,
    String displayName = 'Remote TPV Administrator',
  }) async {
    final normalizedUsername = username.trim();
    if (normalizedUsername.isEmpty || password.isEmpty) return;
    final existing = await _db.query(
      'CentralUsers',
      where: 'Username = ?',
      whereArgs: [normalizedUsername],
    );
    if (existing.isNotEmpty) return;

    final salt = _randomBytes(32);
    final passwordHash = await _hashPassword(password, salt);
    final userId = await _db.insert('CentralUsers', {
      'Username': normalizedUsername,
      'DisplayName': displayName.trim().isEmpty
          ? 'Remote TPV Administrator'
          : displayName.trim(),
      'PasswordHash': base64Url.encode(passwordHash),
      'PasswordSalt': base64Url.encode(salt),
    });
    const permissions = [
      'remote_tpv.access',
      'tables.read',
      'orders.read',
      'invoices.read',
      'reports.read',
      'sales.read',
      'dashboard.read',
      'catalog.read',
      'catalog.write',
    ];
    for (final permission in permissions) {
      await _db.insert('CentralUserPermissions', {
        'UserId': userId,
        'Permission': permission,
      });
    }
  }

  Future<List<RemoteTpvUser>> getUsersForClient(
    String clientId, {
    bool includeUnassigned = false,
  }) async {
    final normalizedClientId = _requireClientId(clientId);
    final userRows = await _db.query('CentralUsers');
    final grantRows = await _db.query(
      'CentralUserClientGrants',
      where: 'ClientId = ? AND IsActive = 1',
      whereArgs: [normalizedClientId],
    );
    final permissionRows = await _db.query(
      'CentralUserPermissions',
      where: 'IsActive = 1',
    );
    final storesByUser = <int, Set<String>>{};
    for (final row in grantRows) {
      final userId = parseInt(row['UserId']);
      final storeId = row['StoreId']?.toString().trim() ?? '';
      if (userId == null || storeId.isEmpty) continue;
      storesByUser.putIfAbsent(userId, () => <String>{}).add(storeId);
    }
    final permissionsByUser = <int, Set<String>>{};
    for (final row in permissionRows) {
      final userId = parseInt(row['UserId']);
      final permission = _canonicalPermission(row['Permission']);
      if (userId == null || permission.isEmpty) continue;
      permissionsByUser.putIfAbsent(userId, () => <String>{}).add(permission);
    }

    final users = <RemoteTpvUser>[];
    for (final row in userRows) {
      final userId = parseInt(row['ID']);
      if (userId == null ||
          (!includeUnassigned && !storesByUser.containsKey(userId))) {
        continue;
      }
      users.add(_toRemoteTpvUser(
        row,
        storesByUser[userId] ?? const <String>{},
        permissionsByUser[userId] ?? const <String>{},
      ));
    }
    users.sort((left, right) => left.username.compareTo(right.username));
    return users;
  }

  Future<RemoteTpvUser> createUser({
    required String username,
    required String displayName,
    required String password,
    required String clientId,
    required Iterable<String> storeIds,
    required Iterable<String> permissions,
    bool isActive = true,
  }) async {
    final normalizedUsername = _requireUsername(username);
    final normalizedDisplayName = _requireDisplayName(displayName);
    _validatePassword(password);
    final normalizedClientId = _requireClientId(clientId);
    final normalizedStoreIds = _normalizeValues(storeIds);
    if (normalizedStoreIds.isEmpty) {
      throw ArgumentError('At least one store is required.');
    }
    final normalizedPermissions = _normalizePermissions(permissions);
    final existing = await _db.query(
      'CentralUsers',
      where: 'Username = ?',
      whereArgs: [normalizedUsername],
    );
    if (existing.isNotEmpty) {
      throw StateError('A user with that username already exists.');
    }

    return _db.withTransaction(() async {
      final salt = _randomBytes(32);
      final passwordHash = await _hashPassword(password, salt);
      final userId = await _db.insert('CentralUsers', {
        'Username': normalizedUsername,
        'DisplayName': normalizedDisplayName,
        'PasswordHash': base64Url.encode(passwordHash),
        'PasswordSalt': base64Url.encode(salt),
        'IsActive': isActive ? 1 : 0,
        'FailedLoginCount': 0,
        'LockedUntil': null,
      });
      await _replaceUserScope(
        userId: userId,
        clientId: normalizedClientId,
        storeIds: normalizedStoreIds,
        permissions: normalizedPermissions,
      );
      return _getUserForClient(normalizedClientId, userId);
    });
  }

  Future<RemoteTpvUser> updateUser({
    required int userId,
    required String username,
    required String displayName,
    required String clientId,
    required Iterable<String> storeIds,
    required Iterable<String> permissions,
    String? password,
    bool isActive = true,
  }) async {
    final normalizedUsername = _requireUsername(username);
    final normalizedDisplayName = _requireDisplayName(displayName);
    final normalizedClientId = _requireClientId(clientId);
    final normalizedStoreIds = _normalizeValues(storeIds);
    if (normalizedStoreIds.isEmpty) {
      throw ArgumentError('At least one store is required.');
    }
    final normalizedPermissions = _normalizePermissions(permissions);
    final currentRows = await _db.query(
      'CentralUsers',
      where: 'ID = ?',
      whereArgs: [userId],
    );
    if (currentRows.isEmpty) throw StateError('Remote TPV user not found.');
    final duplicateRows = await _db.query(
      'CentralUsers',
      where: 'Username = ?',
      whereArgs: [normalizedUsername],
    );
    if (duplicateRows.any((row) => parseInt(row['ID']) != userId)) {
      throw StateError('A user with that username already exists.');
    }
    if (password != null && password.isNotEmpty) _validatePassword(password);

    return _db.withTransaction(() async {
      final values = <String, dynamic>{
        'Username': normalizedUsername,
        'DisplayName': normalizedDisplayName,
        'IsActive': isActive ? 1 : 0,
      };
      if (password != null && password.isNotEmpty) {
        final salt = _randomBytes(32);
        final passwordHash = await _hashPassword(password, salt);
        values['PasswordHash'] = base64Url.encode(passwordHash);
        values['PasswordSalt'] = base64Url.encode(salt);
        values['FailedLoginCount'] = 0;
        values['LockedUntil'] = null;
      }
      await _db.update(
        'CentralUsers',
        values,
        where: 'ID = ?',
        whereArgs: [userId],
      );
      await _replaceUserScope(
        userId: userId,
        clientId: normalizedClientId,
        storeIds: normalizedStoreIds,
        permissions: normalizedPermissions,
      );
      return _getUserForClient(normalizedClientId, userId);
    });
  }

  String _requireClientId(String clientId) {
    final value = clientId.trim();
    if (value.isEmpty) throw ArgumentError('Client ID is required.');
    return value;
  }

  String _requireUsername(String username) {
    final value = username.trim();
    if (value.isEmpty) throw ArgumentError('Username is required.');
    if (value.length > 160) throw ArgumentError('Username is too long.');
    return value;
  }

  String _requireDisplayName(String displayName) {
    final value = displayName.trim();
    if (value.isEmpty) throw ArgumentError('Display name is required.');
    if (value.length > 200) throw ArgumentError('Display name is too long.');
    return value;
  }

  void _validatePassword(String password) {
    if (password.length < 8) {
      throw ArgumentError('Password must contain at least 8 characters.');
    }
  }

  List<String> _normalizeValues(Iterable<String> values) {
    return values
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList(growable: false);
  }

  List<String> _normalizePermissions(Iterable<String> permissions) {
    return _normalizeValues(permissions.map(_canonicalPermission));
  }

  String _canonicalPermission(String? permission) {
    final value = permission?.trim() ?? '';
    return _legacyPermissionAliases[value] ?? value;
  }

  Future<void> _replaceUserScope({
    required int userId,
    required String clientId,
    required Iterable<String> storeIds,
    required Iterable<String> permissions,
  }) async {
    await _db.delete(
      'CentralUserClientGrants',
      where: 'UserId = ? AND ClientId = ?',
      whereArgs: [userId, clientId],
    );
    for (final storeId in storeIds) {
      await _db.insert('CentralUserClientGrants', {
        'UserId': userId,
        'ClientId': clientId,
        'StoreId': storeId,
        'IsActive': 1,
      });
    }
    await _db.delete(
      'CentralUserPermissions',
      where: 'UserId = ?',
      whereArgs: [userId],
    );
    for (final permission in permissions) {
      await _db.insert('CentralUserPermissions', {
        'UserId': userId,
        'Permission': permission,
        'IsActive': 1,
      });
    }
  }

  Future<RemoteTpvUser> _getUserForClient(String clientId, int userId) async {
    final users = await getUsersForClient(clientId);
    return users.firstWhere(
      (user) => user.userId == userId,
      orElse: () => throw StateError('Remote TPV user not found.'),
    );
  }

  RemoteTpvUser _toRemoteTpvUser(
    Map<String, dynamic> row,
    Iterable<String> storeIds,
    Iterable<String> permissions,
  ) {
    return RemoteTpvUser(
      userId: parseInt(row['ID'])!,
      username: row['Username']?.toString() ?? '',
      displayName: row['DisplayName']?.toString() ?? '',
      isActive: parseBool(row['IsActive'], defaultValue: true),
      failedLoginCount: parseInt(row['FailedLoginCount']) ?? 0,
      createdAt: parseDateTime(row['CreatedAt']),
      lastLoginAt: parseDateTime(row['LastLoginAt']),
      lockedUntil: parseDateTime(row['LockedUntil']),
      storeIds: List.unmodifiable(_normalizeValues(storeIds)..sort()),
      permissions: List.unmodifiable(_normalizeValues(permissions)..sort()),
    );
  }

  Future<void> handleLogin(
    HttpRequest request, {
    required String clientId,
    required List<int> bodyBytes,
  }) async {
    if (!_isSameOrigin(request)) {
      await _writeJson(
        request,
        HttpStatus.forbidden,
        {'error': _error('same_origin_required', 'A same-origin request is required.')},
      );
      return;
    }

    Map<String, dynamic> body;
    try {
      final decoded = jsonDecode(utf8.decode(bodyBytes));
      if (decoded is! Map) throw const FormatException('invalid_login_body');
      body = Map<String, dynamic>.from(decoded);
    } on FormatException {
      await _writeJson(
        request,
        HttpStatus.badRequest,
        {'error': _error('invalid_login_body', 'The login body is invalid.')},
      );
      return;
    } catch (_) {
      await _writeJson(
        request,
        HttpStatus.badRequest,
        {'error': _error('invalid_login_body', 'The login body is invalid.')},
      );
      return;
    }

    final username = body['username']?.toString().trim() ?? '';
    final password = body['password']?.toString() ?? '';
    final requestedStoreId = body['storeId']?.toString().trim();
    if (username.isEmpty || password.isEmpty) {
      await _writeJson(
        request,
        HttpStatus.badRequest,
        {'error': _error('credentials_required', 'Username and password are required.')},
      );
      return;
    }

    final rows = await _db.query(
      'CentralUsers',
      where: 'Username = ?',
      whereArgs: [username],
    );
    if (rows.isEmpty) {
      await _recordAudit(
        action: 'login_failed',
        clientId: clientId,
        request: request,
        details: 'unknown_user',
      );
      await _writeLoginFailure(request);
      return;
    }

    final user = rows.first;
    final userId = parseInt(user['ID']);
    final lockedUntil = parseDateTime(user['LockedUntil']);
    if (userId == null || !parseBool(user['IsActive'], defaultValue: true)) {
      await _writeLoginFailure(request);
      return;
    }
    if (lockedUntil != null && lockedUntil.isAfter(DateTime.now().toUtc())) {
      await _writeJson(
        request,
        HttpStatus.tooManyRequests,
        {'error': _error('account_locked', 'The account is temporarily locked.')},
      );
      return;
    }

    final salt = _decodeToken(user['PasswordSalt']);
    final expectedHash = _decodeToken(user['PasswordHash']);
    final actualHash = await _hashPassword(password, salt);
    if (!_constantTimeEquals(actualHash, expectedHash)) {
      await _recordFailedLogin(userId);
      await _recordAudit(
        userId: userId,
        action: 'login_failed',
        clientId: clientId,
        request: request,
        details: 'invalid_password',
      );
      await _writeLoginFailure(request);
      return;
    }

    final grants = await _activeGrants(userId, clientId);
    if (grants.isEmpty) {
      await _recordAudit(
        userId: userId,
        action: 'login_denied',
        clientId: clientId,
        request: request,
        details: 'no_store_grant',
      );
      await _writeJson(
        request,
        HttpStatus.forbidden,
        {'error': _error('remote_tpv_scope_denied', 'The user has no store assignment for this client.')},
      );
      return;
    }

    final storeIds = grants
        .map((row) => row['StoreId']?.toString().trim() ?? '')
        .where((storeId) => storeId.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final selectedStoreId = requestedStoreId?.isNotEmpty == true
        ? requestedStoreId
        : storeIds.length == 1
            ? storeIds.single
            : null;
    if (selectedStoreId == null) {
      await _writeJson(
        request,
        HttpStatus.conflict,
        {
          'error': _error('store_selection_required', 'Select a store before signing in.'),
          'stores': storeIds.map((storeId) => {'storeId': storeId}).toList(),
        },
      );
      return;
    }
    if (!storeIds.contains(selectedStoreId)) {
      await _writeJson(
        request,
        HttpStatus.forbidden,
        {'error': _error('remote_tpv_scope_denied', 'The user is not assigned to this store.')},
      );
      return;
    }

    final sessionId = _randomToken();
    final csrfToken = _randomToken();
    final now = DateTime.now().toUtc();
    await _db.insert('CentralSessions', {
      'SessionHash': _sha256Token(sessionId),
      'UserId': userId,
      'ClientId': clientId,
      'StoreId': selectedStoreId,
      'CsrfTokenHash': _sha256Token(csrfToken),
      'CreatedAt': now.toIso8601String(),
      'LastSeenAt': now.toIso8601String(),
      'ExpiresAt': now.add(_sessionLifetime).toIso8601String(),
      'UserAgent': request.headers.value(HttpHeaders.userAgentHeader),
      'RemoteAddress': request.connectionInfo?.remoteAddress.address,
    });
    await _db.update(
      'CentralUsers',
      {
        'FailedLoginCount': 0,
        'LockedUntil': null,
        'LastLoginAt': now.toIso8601String(),
      },
      where: 'ID = ?',
      whereArgs: [userId],
    );
    await _recordAudit(
      userId: userId,
      action: 'login_succeeded',
      clientId: clientId,
      storeId: selectedStoreId,
      request: request,
    );

    await _writeJson(
      request,
      HttpStatus.ok,
      {
        'user': {
          'userId': userId.toString(),
          'displayName': user['DisplayName']?.toString() ?? username,
        },
        'storeId': selectedStoreId,
        'csrfToken': csrfToken,
        'expiresAt': now.add(_sessionLifetime).toIso8601String(),
        'transportSecurityWarning': request.uri.scheme != 'https',
      },
      setCookies: [
        _sessionCookie(clientId, sessionId),
        _csrfCookie(clientId, csrfToken),
      ],
    );
  }

  Future<void> handleSession(
    HttpRequest request, {
    required String clientId,
  }) async {
    final session = await _readSession(request, clientId);
    if (session == null) {
      await _writeJson(
        request,
        HttpStatus.unauthorized,
        {'error': _error('remote_tpv_authentication_required', 'The browser session is missing or expired.')},
      );
      return;
    }
    final user = await _userById(parseInt(session['UserId']));
    if (user == null) {
      await _writeJson(
        request,
        HttpStatus.unauthorized,
        {'error': _error('remote_tpv_authentication_required', 'The browser session is invalid.')},
      );
      return;
    }
    final permissions = await _permissions(parseInt(session['UserId'])!);
    await _writeJson(request, HttpStatus.ok, {
      'user': {
        'userId': session['UserId'].toString(),
        'displayName': user['DisplayName']?.toString() ?? '',
      },
      'clientId': clientId,
      'storeId': session['StoreId']?.toString() ?? '',
      'permissions': permissions,
      'csrfToken': _cookieValue(request, _csrfCookieName(clientId)),
      'transportSecurityWarning': request.uri.scheme != 'https',
    });
  }

  Future<void> handleLogout(
    HttpRequest request, {
    required String clientId,
  }) async {
    final session = await _readSession(request, clientId, requireCsrf: true);
    if (session == null) {
      await _writeJson(
        request,
        HttpStatus.unauthorized,
        {'error': _error('remote_tpv_authentication_required', 'The browser session is missing or expired.')},
      );
      return;
    }
    await _db.update(
      'CentralSessions',
      {'RevokedAt': DateTime.now().toUtc().toIso8601String()},
      where: 'ID = ?',
      whereArgs: [session['ID']],
    );
    await _recordAudit(
      userId: parseInt(session['UserId']),
      action: 'logout',
      clientId: clientId,
      storeId: session['StoreId']?.toString(),
      request: request,
    );
    await _writeJson(
      request,
      HttpStatus.ok,
      {'ok': true},
      setCookies: [
        _expiredSessionCookie(clientId),
        _expiredCsrfCookie(clientId),
      ],
    );
  }

  Future<RemoteTpvAuthContext?> resolve(
    HttpRequest request, {
    required String clientId,
    required String? requestedStoreId,
  }) async {
    final session = await _readSession(
      request,
      clientId,
      requireCsrf: request.method.toUpperCase() != 'GET' &&
          request.method.toUpperCase() != 'HEAD',
    );
    if (session == null) return null;
    final userId = parseInt(session['UserId']);
    if (userId == null) return null;
    final sessionStoreId = session['StoreId']?.toString().trim() ?? '';
    final storeId = requestedStoreId?.trim().isNotEmpty == true
        ? requestedStoreId!.trim()
        : sessionStoreId;
    if (storeId.isEmpty) return null;
    if (storeId != sessionStoreId) return null;

    final grants = await _db.query(
      'CentralUserClientGrants',
      where: 'UserId = ? AND ClientId = ? AND StoreId = ? AND IsActive = 1',
      whereArgs: [userId, clientId, storeId],
    );
    if (grants.isEmpty) return null;

    final user = await _userById(userId);
    if (user == null) return null;
    await _db.update(
      'CentralSessions',
      {'LastSeenAt': DateTime.now().toUtc().toIso8601String()},
      where: 'ID = ?',
      whereArgs: [session['ID']],
    );
    return RemoteTpvAuthContext(
      userId: userId.toString(),
      displayName: user['DisplayName']?.toString() ?? '',
      clientId: clientId,
      storeId: storeId,
      sessionId: _sessionIdForContext(session),
      correlationId: _uuid.v4(),
      permissions: await _permissions(userId),
    );
  }

  Future<Map<String, dynamic>?> _readSession(
    HttpRequest request,
    String clientId, {
    bool requireCsrf = false,
  }) async {
    if (!_isSameOrigin(request)) return null;
    final cookie = request.cookies
        .where((item) => item.name == cookieName(clientId))
        .cast<Cookie?>()
        .firstWhere((item) => item != null, orElse: () => null);
    final sessionId = cookie?.value;
    if (sessionId == null || sessionId.isEmpty) return null;
    final rows = await _db.query(
      'CentralSessions',
      where: 'SessionHash = ? AND ClientId = ?',
      whereArgs: [_sha256Token(sessionId), clientId],
    );
    if (rows.isEmpty) return null;
    final session = rows.first;
    final now = DateTime.now().toUtc();
    final expiresAt = parseDateTime(session['ExpiresAt']);
    final revokedAt = parseDateTime(session['RevokedAt']);
    if (expiresAt == null || !expiresAt.isAfter(now) || revokedAt != null) {
      return null;
    }
    if (requireCsrf) {
      final csrfToken = request.headers.value('x-csrf-token') ?? '';
      if (csrfToken.isEmpty ||
          _sha256Token(csrfToken) != session['CsrfTokenHash']?.toString()) {
        return null;
      }
    }
    return session;
  }

  String? _cookieValue(HttpRequest request, String name) {
    for (final cookie in request.cookies) {
      if (cookie.name == name) return cookie.value;
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> _activeGrants(
    int userId,
    String clientId,
  ) {
    return _db.query(
      'CentralUserClientGrants',
      where: 'UserId = ? AND ClientId = ? AND IsActive = 1',
      whereArgs: [userId, clientId],
    );
  }

  Future<Map<String, dynamic>?> _userById(int? userId) async {
    if (userId == null) return null;
    final rows = await _db.query(
      'CentralUsers',
      where: 'ID = ?',
      whereArgs: [userId],
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<List<String>> _permissions(int userId) async {
    final rows = await _db.query(
      'CentralUserPermissions',
      where: 'UserId = ? AND IsActive = 1',
      whereArgs: [userId],
    );
    return rows
        .map((row) => _canonicalPermission(row['Permission']))
        .where((permission) => permission.isNotEmpty)
        .toSet()
        .toList(growable: false);
  }

  Future<void> _recordFailedLogin(int userId) async {
    final rows = await _db.query(
      'CentralUsers',
      where: 'ID = ?',
      whereArgs: [userId],
    );
    if (rows.isEmpty) return;
    final attempts = (parseInt(rows.first['FailedLoginCount']) ?? 0) + 1;
    await _db.update(
      'CentralUsers',
      {
        'FailedLoginCount': attempts,
        'LockedUntil': attempts >= _maxFailedLoginAttempts
            ? DateTime.now().toUtc().add(_lockoutDuration).toIso8601String()
            : null,
      },
      where: 'ID = ?',
      whereArgs: [userId],
    );
  }

  Future<void> _writeLoginFailure(HttpRequest request) {
    return _writeJson(
      request,
      HttpStatus.unauthorized,
      {'error': _error('invalid_credentials', 'The username or password is invalid.')},
    );
  }

  Future<void> _recordAudit({
    int? userId,
    required String action,
    String? clientId,
    String? storeId,
    required HttpRequest request,
    String? details,
  }) async {
    try {
      await _db.insert('CentralRemoteTpvAuditLog', {
        'UserId': userId,
        'ClientId': clientId,
        'StoreId': storeId,
        'Action': action,
        'RequestPath': request.uri.path,
        'CorrelationId': request.headers.value('x-correlation-id'),
        'RemoteAddress': request.connectionInfo?.remoteAddress.address,
        'Details': details,
      });
    } catch (_) {
      // An audit failure must not turn a valid authentication response into a 500.
    }
  }

  Future<void> _writeJson(
    HttpRequest request,
    int statusCode,
    Map<String, dynamic> body, {
    String? setCookie,
    Iterable<String> setCookies = const <String>[],
  }) async {
    request.response
      ..statusCode = statusCode
      ..headers.contentType = ContentType.json
      ..headers.set(HttpHeaders.cacheControlHeader, 'no-store');
    if (setCookie != null) {
      request.response.headers.add(HttpHeaders.setCookieHeader, setCookie);
    }
    for (final cookie in setCookies) {
      request.response.headers.add(HttpHeaders.setCookieHeader, cookie);
    }
    if (request.method.toUpperCase() != 'HEAD') {
      request.response.write(jsonEncode(body));
    }
    await request.response.close();
  }

  String _sessionCookie(String clientId, String value) =>
      '${cookieName(clientId)}=$value; Max-Age=${_sessionLifetime.inSeconds}; Path=/; HttpOnly; SameSite=Lax';

  String _expiredSessionCookie(String clientId) =>
      '${cookieName(clientId)}=; Max-Age=0; Path=/; HttpOnly; SameSite=Lax';

    String _csrfCookieName(String clientId) =>
      '$_csrfCookiePrefix${_safeCookiePart(clientId)}';

    String _csrfCookie(String clientId, String value) =>
      '${_csrfCookieName(clientId)}=$value; Max-Age=${_sessionLifetime.inSeconds}; Path=/; SameSite=Lax';

    String _expiredCsrfCookie(String clientId) =>
      '${_csrfCookieName(clientId)}=; Max-Age=0; Path=/; SameSite=Lax';

  bool _isSameOrigin(HttpRequest request) {
    final origin = request.headers.value('origin');
    final referer = request.headers.value(HttpHeaders.refererHeader);
    final source = origin ?? referer;
    if (source == null || source.isEmpty) {
      return request.connectionInfo?.remoteAddress.isLoopback ?? false;
    }
    final sourceUri = Uri.tryParse(source);
    if (sourceUri == null || sourceUri.host.isEmpty) return false;
    return sourceUri.scheme == request.uri.scheme &&
        sourceUri.host == request.uri.host &&
        _effectivePort(sourceUri) == _effectivePort(request.uri);
  }

  int _effectivePort(Uri uri) {
    if (uri.hasPort) return uri.port;
    return uri.scheme == 'https' ? 443 : 80;
  }

  List<int> _randomBytes(int length) =>
      List<int>.generate(length, (_) => _random.nextInt(256), growable: false);

  String _randomToken() => base64Url.encode(_randomBytes(32));

  String _sha256Token(String value) => sha256.convert(utf8.encode(value)).toString();

  List<int> _decodeToken(dynamic value) {
    final text = value?.toString() ?? '';
    if (text.isEmpty) return const <int>[];
    try {
      return base64Url.decode(text);
    } catch (_) {
      return const <int>[];
    }
  }

  Future<List<int>> _hashPassword(String password, List<int> salt) async {
    final key = await Pbkdf2.hmacSha256(
      iterations: _passwordIterations,
      bits: 256,
    ).deriveKeyFromPassword(password: password, nonce: salt);
    return await key.extractBytes();
  }

  bool _constantTimeEquals(List<int> left, List<int> right) {
    var difference = left.length ^ right.length;
    final length = left.length < right.length ? left.length : right.length;
    for (var index = 0; index < length; index++) {
      difference |= left[index] ^ right[index];
    }
    return difference == 0;
  }

  String _sessionIdForContext(Map<String, dynamic> session) =>
      session['SessionHash']?.toString() ?? '';

  Map<String, dynamic> _error(String code, String message) => {
        'code': code,
        'message': message,
      };

  String _safeCookiePart(String value) => value.replaceAll(RegExp(r'[^A-Za-z0-9_]'), '_');
}
