import '../data/database_provider.dart';
import '../models/connection_api_key.dart';

/// Repository for connection API keys used for TPV sync authentication.
///
/// Separate from RestApiKeyRepository (which handles REST API access keys).
class ConnectionApiKeyRepository {
  final DatabaseProvider _db;
  bool _cacheLoaded = false;
  Future<void>? _cacheLoadFuture;
  final Map<int, ConnectionApiKey> _keysById = {};
  final Map<String, ConnectionApiKey> _keysByApiKey = {};
  final Map<String, List<ConnectionApiKey>> _keysByClientId = {};
  final Map<String, ConnectionApiKey> _keysByClientTermStore = {};

  ConnectionApiKeyRepository(this._db);

  ConnectionApiKey _copyKey(ConnectionApiKey key) => ConnectionApiKey(
        id: key.id,
        clientId: key.clientId,
        apiKey: key.apiKey,
        keyType: key.keyType,
        termId: key.termId,
        storeId: key.storeId,
        isActive: key.isActive,
        createdAt: key.createdAt,
      );

  String _clientTermStoreKey(String clientId, String termId, String storeId) =>
      '$clientId\u0000$termId\u0000$storeId';

  Future<void> _ensureCacheLoaded() async {
    if (_cacheLoaded) {
      return;
    }

    final inFlight = _cacheLoadFuture;
    if (inFlight != null) {
      await inFlight;
      return;
    }

    final loadFuture = _loadCache();
    _cacheLoadFuture = loadFuture;
    try {
      await loadFuture;
      _cacheLoaded = true;
    } finally {
      _cacheLoadFuture = null;
    }
  }

  Future<void> _loadCache() async {
    final rows = await _db.query('ConnectionApiKeys');
    _rebuildCache(rows.map(ConnectionApiKey.fromMap));
  }

  void _rebuildCache(Iterable<ConnectionApiKey> keys) {
    _keysById.clear();
    _keysByApiKey.clear();
    _keysByClientId.clear();
    _keysByClientTermStore.clear();

    for (final rawKey in keys) {
      final key = _copyKey(rawKey);
      final id = key.id;
      if (id != null) {
        _keysById[id] = key;
      }
      _keysByApiKey[key.apiKey] = key;
      _keysByClientId.putIfAbsent(key.clientId, () => <ConnectionApiKey>[]).add(key);
      _keysByClientTermStore[
        _clientTermStoreKey(key.clientId, key.termId, key.storeId)
      ] = key;
    }
  }

  void _storeInCache(ConnectionApiKey key) {
    final cachedKey = _copyKey(key);
    final id = cachedKey.id;
    if (id == null) {
      return;
    }

    final previous = _keysById[id];
    if (previous != null) {
      _keysByApiKey.remove(previous.apiKey);
      _keysByClientId[previous.clientId]?.removeWhere((entry) => entry.id == id);
      if (_keysByClientId[previous.clientId]?.isEmpty == true) {
        _keysByClientId.remove(previous.clientId);
      }
      _keysByClientTermStore.remove(
        _clientTermStoreKey(previous.clientId, previous.termId, previous.storeId),
      );
    }

    _keysById[id] = cachedKey;
    _keysByApiKey[cachedKey.apiKey] = cachedKey;
    _keysByClientId.putIfAbsent(cachedKey.clientId, () => <ConnectionApiKey>[]).add(cachedKey);
    _keysByClientTermStore[
      _clientTermStoreKey(cachedKey.clientId, cachedKey.termId, cachedKey.storeId)
    ] = cachedKey;
  }

  void _removeFromCache(int id) {
    final previous = _keysById.remove(id);
    if (previous == null) {
      return;
    }

    _keysByApiKey.remove(previous.apiKey);
    _keysByClientId[previous.clientId]?.removeWhere((entry) => entry.id == id);
    if (_keysByClientId[previous.clientId]?.isEmpty == true) {
      _keysByClientId.remove(previous.clientId);
    }
    _keysByClientTermStore.remove(
      _clientTermStoreKey(previous.clientId, previous.termId, previous.storeId),
    );
  }

  /// Creates the ConnectionApiKeys table if it doesn't exist.
  Future<void> ensureTables() async {
    try {
      await _db.execute('''
        IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ConnectionApiKeys')
        CREATE TABLE [dbo].[ConnectionApiKeys] (
          [ID]        INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
          [ClientId]  NVARCHAR(100)     NOT NULL,
          [ApiKey]    NVARCHAR(256)     NOT NULL,
          [KeyType]   NVARCHAR(50)      NOT NULL DEFAULT 'servidor_tienda',
          [TERMId]    NVARCHAR(100)     NOT NULL,
          [STOREId]   NVARCHAR(100)     NOT NULL DEFAULT '',
          [IsActive]  BIT               NOT NULL DEFAULT 1,
          [CreatedAt] DATETIME          NOT NULL DEFAULT GETDATE(),
          CONSTRAINT [UQ_ConnectionApiKeys_ApiKey] UNIQUE ([ApiKey]),
          CONSTRAINT [UQ_ConnectionApiKeys_ClientTermStore] UNIQUE ([ClientId], [TERMId], [STOREId])
        )
      ''');
      // Migration: add STOREId column to existing tables
      await _db.execute('''
        IF NOT EXISTS (
          SELECT * FROM INFORMATION_SCHEMA.COLUMNS
          WHERE TABLE_NAME = 'ConnectionApiKeys' AND COLUMN_NAME = 'STOREId'
        )
        ALTER TABLE [dbo].[ConnectionApiKeys]
          ADD [STOREId] NVARCHAR(100) NOT NULL DEFAULT ''
      ''');
      // Migration: drop old ClientId unique constraint if it exists
      await _db.execute('''
        IF EXISTS (
          SELECT * FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS
          WHERE TABLE_NAME = 'ConnectionApiKeys' AND CONSTRAINT_NAME = 'UQ_ConnectionApiKeys_ClientId'
        )
        ALTER TABLE [dbo].[ConnectionApiKeys]
          DROP CONSTRAINT [UQ_ConnectionApiKeys_ClientId]
      ''');
      // Migration: drop the old global TERMId+STOREId uniqueness constraint.
      // TERMIds are only meaningful inside a Central client, so different
      // clients must be able to reuse the same terminal/store identifiers.
      await _db.execute('''
        IF EXISTS (
          SELECT * FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS
          WHERE TABLE_NAME = 'ConnectionApiKeys' AND CONSTRAINT_NAME = 'UQ_ConnectionApiKeys_TermStore'
        )
        ALTER TABLE [dbo].[ConnectionApiKeys]
          DROP CONSTRAINT [UQ_ConnectionApiKeys_TermStore]
      ''');
      // Migration: add client-scoped TERMId+STOREId unique constraint if missing.
      await _db.execute('''
        IF NOT EXISTS (
          SELECT * FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS
          WHERE TABLE_NAME = 'ConnectionApiKeys' AND CONSTRAINT_NAME = 'UQ_ConnectionApiKeys_ClientTermStore'
        )
        ALTER TABLE [dbo].[ConnectionApiKeys]
          ADD CONSTRAINT [UQ_ConnectionApiKeys_ClientTermStore] UNIQUE ([ClientId], [TERMId], [STOREId])
      ''');
    } catch (e) {
      print('[ConnectionApiKeyRepository] Table check: $e');
    }

    await _ensureCacheLoaded();
  }

  /// Returns all connection keys for a client.
  Future<List<ConnectionApiKey>> getByClientId(String clientId) async {
    await _ensureCacheLoaded();
    final keys = _keysByClientId[clientId] ?? const <ConnectionApiKey>[];
    return keys.map(_copyKey).toList(growable: false);
  }

  /// Looks up a connection key by its raw key value for port multiplex routing.
  Future<ConnectionApiKey?> getByKey(String apiKey) async {
    await _ensureCacheLoaded();
    final key = _keysByApiKey[apiKey];
    if (key == null) return null;
    return _copyKey(key);
  }

  /// Looks up a connection key by apiKey + termId for authentication.
  Future<ConnectionApiKey?> getByKeyAndTermId(
    String apiKey,
    String termId, {
    String? clientId,
  }) async {
    await _ensureCacheLoaded();
    final key = _keysByApiKey[apiKey];
    if (key == null || key.termId != termId) {
      return null;
    }
    if (clientId != null && key.clientId != clientId) {
      return null;
    }
    return _copyKey(key);
  }

  /// Checks if a key with the given client, TERMId and STOREId already exists.
  Future<ConnectionApiKey?> getByTermIdAndStoreId(
      String clientId, String termId, String storeId) async {
    await _ensureCacheLoaded();
    final key = _keysByClientTermStore[
      _clientTermStoreKey(clientId, termId, storeId)
    ];
    if (key == null) return null;
    return _copyKey(key);
  }

  /// Creates a new connection API key. Returns the new ID.
  Future<int> create(ConnectionApiKey key) async {
    await _ensureCacheLoaded();
    final map = key.toMap();
    map.remove('ID');
    final id = await _db.insert('ConnectionApiKeys', map);
    _storeInCache(
      ConnectionApiKey(
        id: id,
        clientId: key.clientId,
        apiKey: key.apiKey,
        keyType: key.keyType,
        termId: key.termId,
        storeId: key.storeId,
        isActive: key.isActive,
        createdAt: key.createdAt,
      ),
    );
    return id;
  }

  /// Updates an existing connection API key.
  Future<void> update(ConnectionApiKey key) async {
    await _ensureCacheLoaded();
    final map = key.toMap();
    map.remove('ID');
    await _db
        .update('ConnectionApiKeys', map, where: 'ID = ?', whereArgs: [key.id]);
    _storeInCache(key);
  }

  /// Deletes a connection API key by ID.
  Future<void> delete(int id) async {
    await _ensureCacheLoaded();
    await _db.delete('ConnectionApiKeys', where: 'ID = ?', whereArgs: [id]);
    _removeFromCache(id);
  }

  /// Records last-used timestamp for a connection key.
  Future<void> touchLastUsed(int id) async {
    try {
      await _db.execute(
        "UPDATE ConnectionApiKeys SET LastUsedAt = GETDATE() WHERE ID = ?",
        [id],
      );
    } catch (_) {}
  }
}
