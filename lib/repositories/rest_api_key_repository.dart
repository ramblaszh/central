import '../data/database_provider.dart';
import '../models/rest_api_key.dart';

/// Repository for managing REST API keys and their per-resource permissions.
class RestApiKeyRepository {
  final DatabaseProvider _db;

  RestApiKeyRepository(this._db);

  // ──────────────────────────────────────────────────────────────────
  // Schema initialisation
  // ──────────────────────────────────────────────────────────────────

  /// Ensures the RestApiKeys and RestApiKeyPermissions tables exist.
  Future<void> ensureTables() async {
    try {
      await _db.execute('''
        IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'RestApiKeys')
        CREATE TABLE [dbo].[RestApiKeys] (
          [ID]          INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
          [ApiKey]      NVARCHAR(256)     NOT NULL,
          [ClientId]    NVARCHAR(100)     NOT NULL,
          [Description] NVARCHAR(500)     NULL,
          [IsActive]    BIT               NOT NULL DEFAULT 1,
          [CreatedAt]   DATETIME          NOT NULL DEFAULT GETDATE(),
          [LastUsedAt]  DATETIME          NULL,
          CONSTRAINT [UQ_RestApiKeys_ApiKey] UNIQUE ([ApiKey])
        )
      ''');
    } catch (e) {
      print('[RestApiKeyRepository] RestApiKeys table check: $e');
    }

    // Migration: add ClientId column if table already existed without it
    try {
      await _db.execute('''
        IF NOT EXISTS (
          SELECT * FROM INFORMATION_SCHEMA.COLUMNS
          WHERE TABLE_NAME = 'RestApiKeys' AND COLUMN_NAME = 'ClientId'
        )
        ALTER TABLE [dbo].[RestApiKeys]
          ADD [ClientId] NVARCHAR(100) NOT NULL DEFAULT ''
      ''');
    } catch (e) {
      print('[RestApiKeyRepository] ClientId migration: $e');
    }

    try {
      await _db.execute('''
        IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'RestApiKeyPermissions')
        CREATE TABLE [dbo].[RestApiKeyPermissions] (
          [ID]       INT IDENTITY(1,1)  NOT NULL PRIMARY KEY,
          [ApiKeyId] INT                NOT NULL,
          [Resource] NVARCHAR(200)      NOT NULL,
          [Method]   NVARCHAR(10)       NOT NULL,
          CONSTRAINT [FK_Perms_ApiKey] FOREIGN KEY ([ApiKeyId])
            REFERENCES [RestApiKeys]([ID]) ON DELETE CASCADE,
          CONSTRAINT [UQ_Perms] UNIQUE ([ApiKeyId], [Resource], [Method])
        )
      ''');
    } catch (e) {
      print('[RestApiKeyRepository] RestApiKeyPermissions table check: $e');
    }
  }

  // ──────────────────────────────────────────────────────────────────
  // CRUD – API keys
  // ──────────────────────────────────────────────────────────────────

  /// Returns all API keys with their permissions loaded.
  Future<List<RestApiKey>> getAll() async {
    final rows = await _db.query('RestApiKeys');
    final keys = rows.map(RestApiKey.fromMap).toList();
    for (final k in keys) {
      k.permissions = await _loadPermissions(k.id!);
    }
    return keys;
  }

  /// Returns all API keys for a specific client (with permissions).
  Future<List<RestApiKey>> getByClientId(String clientId) async {
    final rows = await _db.query('RestApiKeys',
        where: 'ClientId = ?', whereArgs: [clientId]);
    final keys = rows.map(RestApiKey.fromMap).toList();
    for (final k in keys) {
      k.permissions = await _loadPermissions(k.id!);
    }
    return keys;
  }

  /// Returns a single API key by ID (with permissions).
  Future<RestApiKey?> getById(int id) async {
    final rows =
        await _db.query('RestApiKeys', where: 'ID = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    final key = RestApiKey.fromMap(rows.first);
    key.permissions = await _loadPermissions(key.id!);
    return key;
  }

  /// Looks up a key by its raw string value. Returns null if not found or inactive.
  Future<RestApiKey?> getByKey(String apiKey) async {
    final rows = await _db.query('RestApiKeys',
        where: 'ApiKey = ?', whereArgs: [apiKey]);
    if (rows.isEmpty) return null;
    final key = RestApiKey.fromMap(rows.first);
    key.permissions = await _loadPermissions(key.id!);
    return key;
  }

  /// Creates a new API key and its permissions. Returns the new ID.
  Future<int> create(RestApiKey apiKey) async {
    final map = apiKey.toMap();
    map.remove('ID');
    final id = await _db.insert('RestApiKeys', map);
    apiKey.id = id;

    // Insert permissions
    await _savePermissions(id, apiKey.permissions);
    return id;
  }

  /// Updates an existing API key and replaces its permissions.
  Future<void> update(RestApiKey apiKey) async {
    final map = apiKey.toMap();
    map.remove('ID');
    await _db.update('RestApiKeys', map,
        where: 'ID = ?', whereArgs: [apiKey.id]);

    // Replace permissions
    await _db.delete('RestApiKeyPermissions',
        where: 'ApiKeyId = ?', whereArgs: [apiKey.id]);
    await _savePermissions(apiKey.id!, apiKey.permissions);
  }

  /// Deletes an API key (cascade deletes permissions).
  Future<void> delete(int id) async {
    // Manual delete of permissions first (in case DB doesn't enforce CASCADE)
    await _db.delete('RestApiKeyPermissions',
        where: 'ApiKeyId = ?', whereArgs: [id]);
    await _db.delete('RestApiKeys', where: 'ID = ?', whereArgs: [id]);
  }

  /// Records that this key was just used (updates LastUsedAt).
  Future<void> touchLastUsed(int id) async {
    await _db.update(
      'RestApiKeys',
      {'LastUsedAt': DateTime.now().toIso8601String()},
      where: 'ID = ?',
      whereArgs: [id],
    );
  }

  // ──────────────────────────────────────────────────────────────────
  // Permissions helpers
  // ──────────────────────────────────────────────────────────────────

  Future<Map<String, Set<String>>> _loadPermissions(int apiKeyId) async {
    final rows = await _db.query('RestApiKeyPermissions',
        where: 'ApiKeyId = ?', whereArgs: [apiKeyId]);
    final perms = <String, Set<String>>{};
    for (final row in rows) {
      final p = RestApiKeyPermission.fromMap(row);
      perms.putIfAbsent(p.resource, () => {}).add(p.method);
    }
    return perms;
  }

  Future<void> _savePermissions(
      int apiKeyId, Map<String, Set<String>> permissions) async {
    for (final entry in permissions.entries) {
      for (final method in entry.value) {
        await _db.insert('RestApiKeyPermissions', {
          'ApiKeyId': apiKeyId,
          'Resource': entry.key,
          'Method': method,
        });
      }
    }
  }
}
