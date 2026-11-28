import 'dart:io';

import 'package:path/path.dart' as p;

import '../data/database_provider.dart';
import '../data/mssql_provider.dart';

/// Manages per-client database creation and lifecycle.
/// Each client gets a dedicated SQL Server database named "{clientId}-{port}".
/// When storeId is provided, databases are named "{clientId}-{port}-{storeId}" for per-store isolation.
class DatabaseManager {
  final String _baseConnectionString;
  final String? _schemaFilePath;
  final Map<String, DatabaseProvider> _clientProviders = {};
  final Set<String> _schemaValidatedKeys = <String>{};

  static final RegExp _createTableRegex = RegExp(
    r'CREATE TABLE\s+\[dbo\]\.\[(?<name>[^\]]+)\]',
    caseSensitive: false,
  );

  static const Set<String> _requiredCoreTables = {
    'TaxTypes',
    'ArticleCategory',
    'Articles',
    'ArticleRestaurant',
    'ProductItem',
    'RestaurantTable',
    'TableOrder',
    'OrderArticle',
    'Sales',
    'Invoices',
    'Configuration',
  };

  DatabaseManager({
    required String baseConnectionString,
    String? schemaFilePath,
  })  : _baseConnectionString = baseConnectionString,
        _schemaFilePath = schemaFilePath;

  /// Builds the SQL Server database name used by Central.
  String buildDatabaseName(String clientId, int port, {String? storeId}) {
    final baseKey = '$clientId-$port';
    final fullKey = (storeId == null || storeId.isEmpty)
        ? baseKey
        : '$baseKey-$storeId';
    return _sanitizeDbName(fullKey);
  }

  /// Creates a new database for a client.
  /// Database name format: "clientId-port" (base/master) or "clientId-port-storeId" (per-store).
  Future<void> createClientDatabase(String clientId, int port, {String? storeId}) async {
    final dbName = buildDatabaseName(clientId, port, storeId: storeId);

    // Connect to master to create the database
    final masterConn = _baseConnectionString.replaceFirst(
        RegExp(r'Initial Catalog=[^;]+'), 'Initial Catalog=master');
    final masterProvider = MsSqlProvider(masterConn);

    try {
      await masterProvider.init();
      await masterProvider.execute(
          "IF DB_ID('$dbName') IS NULL CREATE DATABASE [$dbName];");
      print('[DatabaseManager] Created database: $dbName');
    } finally {
      await masterProvider.dispose();
    }

    // Initialize the database with TPV schema
    await _initializeClientSchema(dbName);
  }

  /// Initializes a client database with the TPV schema tables
  Future<void> _initializeClientSchema(String dbName) async {
    final clientConn = _baseConnectionString.replaceFirst(
        RegExp(r'Initial Catalog=[^;]+'), 'Initial Catalog=$dbName');
    final provider = MsSqlProvider(clientConn);

    try {
      await provider.init();
      await _repairClientSchema(provider, dbName);
    } finally {
      await provider.dispose();
    }
  }

  /// Creates the essential tables needed for sync if the full schema is not available
  Future<void> _createEssentialTables(DatabaseProvider db) async {
    // ChangeLog table for sync tracking
    await db.execute('''
      IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ChangeLog')
      CREATE TABLE [dbo].[ChangeLog] (
        [ID] [int] IDENTITY(1,1) NOT NULL PRIMARY KEY,
        [TableName] [nvarchar](100) NOT NULL,
        [RecordId] [int] NOT NULL,
        [ChangeType] [int] NOT NULL,
        [ChangeData] [nvarchar](max) NULL,
        [SourceTERMId] [nvarchar](50) NULL,
        [TargetTERMId] [nvarchar](50) NULL,
        [SourceSTOREId] [nvarchar](100) NULL,
        [TargetSTOREId] [nvarchar](100) NULL,
        [Status] [int] NOT NULL DEFAULT 0,
        [RetryCount] [int] NOT NULL DEFAULT 0,
        [CreatedAt] [datetime] NOT NULL DEFAULT GETDATE(),
        [SyncedAt] [datetime] NULL,
        [ErrorMessage] [nvarchar](500) NULL
      )
    ''');

    // Configuration table
    await db.execute('''
      IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Configuration')
      CREATE TABLE [dbo].[Configuration] (
        [ID] [int] IDENTITY(1,1) NOT NULL PRIMARY KEY,
        [TERMId] [nvarchar](50) NULL,
        [TPVName] [nvarchar](100) NULL,
        [Location] [nvarchar](200) NULL,
        [IsActive] [bit] NULL DEFAULT 1,
        [OperationType] [int] NULL,
        [ServerIP] [nvarchar](100) NULL,
        [STOREId] [nvarchar](100) NULL,
        [LastUpdate] [datetime] NULL
      )
    ''');
  }

  /// Gets or creates a database provider for a specific client/store
  Future<DatabaseProvider> getClientProvider(String clientId, int port, {String? storeId}) async {
    final key = storeId != null ? '$clientId-$port-$storeId' : '$clientId-$port';
    final dbName = buildDatabaseName(clientId, port, storeId: storeId);
    if (_clientProviders.containsKey(key)) {
      final cachedProvider = _clientProviders[key]!;
      await _ensureSchemaValidated(key, dbName, cachedProvider);
      return cachedProvider;
    }

    final clientConn = _baseConnectionString.replaceFirst(
        RegExp(r'Initial Catalog=[^;]+'), 'Initial Catalog=$dbName');
    final provider = MsSqlProvider(clientConn);
    await provider.init();
    _clientProviders[key] = provider;
    await _ensureSchemaValidated(key, dbName, provider);
    return provider;
  }

  /// Checks if a client database exists
  Future<bool> clientDatabaseExists(String clientId, int port, {String? storeId}) async {
    final dbName = buildDatabaseName(clientId, port, storeId: storeId);
    final masterConn = _baseConnectionString.replaceFirst(
        RegExp(r'Initial Catalog=[^;]+'), 'Initial Catalog=master');
    final masterProvider = MsSqlProvider(masterConn);

    try {
      await masterProvider.init();
      final result = await masterProvider.rawQuery(
          "SELECT DB_ID('$dbName') AS DbId");
      return result.isNotEmpty && result.first['DbId'] != null;
    } finally {
      await masterProvider.dispose();
    }
  }

  /// Checks if a client database is empty (no data synced yet).
  /// Looks for actual data rows in key tables rather than just counting tables,
  /// because the schema may already create many empty tables.
  Future<bool> isClientDatabaseEmpty(String clientId, int port, {String? storeId}) async {
    try {
      final provider = await getClientProvider(clientId, port, storeId: storeId);
      // Check if key data tables have any rows
      final tablesToCheck = ['Articles', 'TaxTypes', 'ArticleCategory'];
      for (final table in tablesToCheck) {
        try {
          final result = await provider.rawQuery(
              "IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = '$table') "
              "SELECT COUNT(*) AS cnt FROM [$table] "
              "ELSE SELECT 0 AS cnt");
          final count = int.tryParse(result.first['cnt']?.toString() ?? '0') ?? 0;
          if (count > 0) {
            print('[DatabaseManager] Table $table has $count rows — DB is NOT empty');
            return false;
          }
        } catch (e) {
          // Table may not exist yet, continue checking others
        }
      }
      print('[DatabaseManager] No data found in key tables — DB IS empty');
      return true;
    } catch (e) {
      print('[DatabaseManager] Error checking if DB empty: $e — treating as empty');
      return true;
    }
  }

  /// Sanitizes a database name for SQL Server
  String _sanitizeDbName(String name) {
    // Replace invalid characters, keep alphanumeric, dash, underscore
    return name.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
  }

  /// Lists all per-store database keys for a given client.
  ///
  /// Unlike the old implementation, this inspects SQL Server so existing store
  /// databases are discovered even if no provider has been opened for them in
  /// the current process.
  Future<List<String>> getStoreKeysForClient(String clientId, int port) async {
    final prefix = '${buildDatabaseName(clientId, port)}-';
    final masterConn = _baseConnectionString.replaceFirst(
        RegExp(r'Initial Catalog=[^;]+'), 'Initial Catalog=master');
    final masterProvider = MsSqlProvider(masterConn);

    try {
      await masterProvider.init();
      final rows = await masterProvider.rawQuery(
        "SELECT [name] FROM sys.databases WHERE [name] LIKE '$prefix%' ORDER BY [name] ASC",
      );
      final storeKeys = <String>{};
      for (final row in rows) {
        final dbName = row['name']?.toString() ?? '';
        if (!dbName.startsWith(prefix) || dbName.length <= prefix.length) {
          continue;
        }
        storeKeys.add(dbName.substring(prefix.length));
      }
      return storeKeys.toList(growable: false);
    } finally {
      await masterProvider.dispose();
    }
  }

  /// Ensures the master database (clientId-port, no storeId) exists.
  /// This is the aggregate database for all stores, used for REST API
  /// access by external ERP/BI applications and as the canonical source
  /// for syncing reference data to new stores.
  Future<void> ensureMasterDatabase(String clientId, int port) async {
    final exists = await clientDatabaseExists(clientId, port);
    if (!exists) {
      print('[DatabaseManager] Creating master DB for "$clientId-$port"');
      await createClientDatabase(clientId, port); // no storeId = master
    }

    await getClientProvider(clientId, port);
  }

  /// Gets or creates the master database provider (clientId-port, no storeId).
  Future<DatabaseProvider> getMasterProvider(String clientId, int port) {
    return getClientProvider(clientId, port); // no storeId = master
  }

  /// Returns all currently-cached database provider keys.
  List<String> get cachedProviderKeys => _clientProviders.keys.toList();

  /// Splits SQL script on GO statements
  List<String> _splitSqlBatches(String sql) {
    return sql.split(RegExp(r'^\s*GO\s*$', multiLine: true));
  }

  /// Disposes all client providers
  Future<void> dispose() async {
    for (final provider in _clientProviders.values) {
      await provider.dispose();
    }
    _clientProviders.clear();
    _schemaValidatedKeys.clear();
  }

  Future<void> _ensureSchemaValidated(
    String key,
    String dbName,
    DatabaseProvider provider,
  ) async {
    if (_schemaValidatedKeys.contains(key)) {
      return;
    }

    final missingTables = await _missingExpectedTables(provider);
    final missingColumns = await _missingExpectedColumns(provider);
    if (missingTables.isEmpty && missingColumns.isEmpty) {
      _schemaValidatedKeys.add(key);
      return;
    }

    print(
      '[DatabaseManager] Database $dbName has schema drift '
      '(missing tables: ${missingTables.take(12).join(', ')}; '
      'missing columns: ${_formatMissingColumns(missingColumns)}) '
      '— repairing schema',
    );

    await _repairClientSchema(provider, dbName);

    final remainingMissingTables = await _missingExpectedTables(provider);
    final remainingMissingColumns = await _missingExpectedColumns(provider);
    if (remainingMissingTables.isEmpty && remainingMissingColumns.isEmpty) {
      _schemaValidatedKeys.add(key);
      print('[DatabaseManager] Schema verified for database: $dbName');
      return;
    }

    print(
      '[DatabaseManager] Warning: database $dbName is still missing '
      '${remainingMissingTables.length} expected tables and '
      '${remainingMissingColumns.values.fold<int>(
        0,
        (total, columns) => total + columns.length,
      )} expected columns after schema repair '
      '(${remainingMissingTables.take(20).join(', ')}; '
      '${_formatMissingColumns(remainingMissingColumns)})',
    );
    throw StateError(
      'Schema repair incomplete for $dbName: '
      '${remainingMissingTables.length} tables and '
      '${remainingMissingColumns.values.fold<int>(
        0,
        (total, columns) => total + columns.length,
      )} columns remain missing',
    );
  }

  Future<void> _repairClientSchema(DatabaseProvider provider, String dbName) async {
    final schemaSources = await _loadSchemaSources();
    if (schemaSources.isEmpty) {
      await _createEssentialTables(provider);
      print(
        '[DatabaseManager] No full schema source available for $dbName; '
        'created essential tables only',
      );
      return;
    }

    for (final schemaSource in schemaSources) {
      await _applySchemaSource(provider, schemaSource);
      await _repairMissingColumns(provider, schemaSource);
      final missingTables = await _missingExpectedTables(provider);
      final missingColumns = await _missingExpectedColumns(
        provider,
        source: schemaSource,
      );
      if (missingTables.isEmpty && missingColumns.isEmpty) {
        print(
          '[DatabaseManager] Schema initialized for database: $dbName '
          'using ${schemaSource.description}',
        );
        return;
      }

      print(
        '[DatabaseManager] Schema source ${schemaSource.description} '
        'left ${missingTables.length} expected tables and '
        '${missingColumns.values.fold<int>(
          0,
          (total, columns) => total + columns.length,
        )} expected columns missing for $dbName '
        '(${missingTables.take(20).join(', ')}; '
        '${_formatMissingColumns(missingColumns)})',
      );
    }

    await _createEssentialTables(provider);
  }

  Future<List<_SchemaSource>> _loadSchemaSources() async {
    final sources = <_SchemaSource>[];
    final seenPaths = <String>{};

    Future<void> addFileSource(String description, String? candidatePath) async {
      if (candidatePath == null || candidatePath.trim().isEmpty) {
        return;
      }

      final file = File(candidatePath);
      if (!await file.exists()) {
        return;
      }

      final normalizedPath = p.normalize(file.absolute.path);
      if (!seenPaths.add(normalizedPath)) {
        return;
      }

      final sql = await file.readAsString();
      sources.add(
        _SchemaSource(
          description: '$description ($normalizedPath)',
          sql: sql,
          expectedTables: _extractCreatedTables(sql),
          expectedColumns: _extractCreatedColumns(sql),
          expectedConstraintColumns: _extractCreatedConstraintColumns(sql),
        ),
      );
    }

    final executableDir = File(Platform.resolvedExecutable).parent.path;

    await addFileSource(
      'bundled schema asset',
      p.join(executableDir, 'data', 'flutter_assets', 'assets', 'sql', 'tpv3_client.sql'),
    );
    await addFileSource('workspace schema asset', 'assets/sql/tpv3_client.sql');
    await addFileSource('configured schema file', _schemaFilePath);
    await addFileSource('legacy schema file', 'tpv3.sql');

    return sources;
  }

  Future<void> _applySchemaSource(
    DatabaseProvider provider,
    _SchemaSource schemaSource,
  ) async {
    var sql = schemaSource.sql;
    sql = sql.replaceAll(
      RegExp(r'USE\s+\[.*?\]\s*', caseSensitive: false),
      '',
    );

    var warningCount = 0;
    final batches = _splitSqlBatches(sql);
    for (final batch in batches) {
      if (batch.trim().isEmpty) {
        continue;
      }

      try {
        await provider.execute(batch);
      } catch (e) {
        warningCount++;
        print(
          '[DatabaseManager] Schema batch warning from '
          '${schemaSource.description}: $e',
        );
      }
    }

    print(
      '[DatabaseManager] Applied schema source ${schemaSource.description} '
      'with $warningCount warnings',
    );
  }

  Future<List<String>> _missingExpectedTables(DatabaseProvider provider) async {
    final existingTables = await _listExistingTables(provider);
    final expectedTables = await _expectedClientTables();
    return expectedTables
        .where((tableName) => !existingTables.contains(tableName))
        .toList(growable: false);
  }

  Future<Map<String, List<String>>> _missingExpectedColumns(
    DatabaseProvider provider, {
    _SchemaSource? source,
  }) async {
    final schemaSource = source ?? await _primarySchemaSource();
    if (schemaSource == null || schemaSource.expectedColumns.isEmpty) {
      return const <String, List<String>>{};
    }

    final existing = await _listExistingColumns(provider);
    final missing = <String, List<String>>{};
    for (final entry in schemaSource.expectedColumns.entries) {
      final existingColumns = existing[entry.key.toLowerCase()];
      if (existingColumns == null) {
        continue;
      }

      final missingColumns = entry.value.keys
          .where(
            (columnName) =>
                !existingColumns.contains(columnName.toLowerCase()),
          )
          .toList(growable: false);
      if (missingColumns.isNotEmpty) {
        missing[entry.key] = missingColumns;
      }
    }
    return missing;
  }

  Future<void> _repairMissingColumns(
    DatabaseProvider provider,
    _SchemaSource source,
  ) async {
    final missingColumns = await _missingExpectedColumns(
      provider,
      source: source,
    );
    for (final entry in missingColumns.entries) {
      for (final columnName in entry.value) {
        if (source.expectedConstraintColumns[entry.key]?.contains(columnName) ??
            false) {
          print(
            '[DatabaseManager] Cannot safely repair constrained column '
            '${entry.key}.$columnName',
          );
          continue;
        }
        final definition = source.expectedColumns[entry.key]![columnName]!;
        try {
          await provider.execute(
            buildSchemaColumnRepairSql(
              tableName: entry.key,
              columnName: columnName,
              typeDefinition: definition,
            ),
          );
          print(
            '[DatabaseManager] Repaired missing column '
            '${entry.key}.$columnName',
          );
        } catch (e) {
          print(
            '[DatabaseManager] Failed repairing column '
            '${entry.key}.$columnName: $e',
          );
        }
      }
    }
  }

  Future<_SchemaSource?> _primarySchemaSource() async {
    final sources = await _loadSchemaSources();
    for (final source in sources) {
      if (source.expectedTables.isNotEmpty) {
        return source;
      }
    }
    return null;
  }

  Future<Set<String>> _expectedClientTables() async {
    final source = await _primarySchemaSource();
    if (source != null) return source.expectedTables;
    return _requiredCoreTables;
  }

  Future<Set<String>> _listExistingTables(DatabaseProvider provider) async {
    final rows = await provider.rawQuery(
      "SELECT TABLE_NAME FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_TYPE = 'BASE TABLE'",
    );
    return rows
        .map((row) => row['TABLE_NAME']?.toString() ?? '')
        .where((tableName) => tableName.isNotEmpty)
        .toSet();
  }

  Future<Map<String, Set<String>>> _listExistingColumns(
    DatabaseProvider provider,
  ) async {
    final rows = await provider.rawQuery(
      'SELECT TABLE_NAME, COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS',
    );
    final columns = <String, Set<String>>{};
    for (final row in rows) {
      final tableName = row['TABLE_NAME']?.toString();
      final columnName = row['COLUMN_NAME']?.toString();
      if (tableName == null || tableName.isEmpty ||
          columnName == null || columnName.isEmpty) {
        continue;
      }
      columns
          .putIfAbsent(tableName.toLowerCase(), () => <String>{})
          .add(columnName.toLowerCase());
    }
    return columns;
  }

  String _formatMissingColumns(Map<String, List<String>> missingColumns) {
    return missingColumns.entries
        .take(12)
        .map((entry) => '${entry.key}.${entry.value.take(8).join(',')}')
        .join('; ');
  }

  Set<String> _extractCreatedTables(String sql) {
    return _createTableRegex
        .allMatches(sql)
        .map((match) => match.namedGroup('name') ?? '')
        .where((tableName) => tableName.isNotEmpty)
        .toSet();
  }

  Map<String, Map<String, String>> _extractCreatedColumns(String sql) {
    return extractSchemaColumnDefinitions(sql);
  }
}

Map<String, Map<String, String>> extractSchemaColumnDefinitions(String sql) {
  final createTableHeaderRegex = RegExp(
    r'CREATE TABLE\s+\[dbo\]\.\[(?<name>[^\]]+)\]\s*\(',
    caseSensitive: false,
  );
  final columnDefinitionRegex = RegExp(
    r'^\s*\[(?<name>[^\]]+)\]\s+(?<definition>(?:\[[^\]]+\]|(?!(?:ASC|DESC)\b)[A-Za-z][A-Za-z0-9_]*)(?:\s*\([^)]*\))?.*)$',
    caseSensitive: false,
  );
  final columns = <String, Map<String, String>>{};
  for (final tableMatch in createTableHeaderRegex.allMatches(sql)) {
    final tableName = tableMatch.namedGroup('name');
    if (tableName == null || tableName.isEmpty) {
      continue;
    }

    final afterHeader = sql.substring(tableMatch.end);
    final batch = afterHeader
        .split(RegExp(r'^\s*GO\s*$', multiLine: true))
        .first;
    final tableColumns = <String, String>{};
    for (final line in batch.split('\n')) {
      final columnMatch = columnDefinitionRegex.firstMatch(line.trimRight());
      if (columnMatch == null) {
        continue;
      }
      final columnName = columnMatch.namedGroup('name');
      final definition = columnMatch
          .namedGroup('definition')
          ?.trim()
          .replaceFirst(RegExp(r',\s*$'), '');
      if (columnName == null || definition == null) {
        continue;
      }
      tableColumns[columnName] = definition;
    }
    if (tableColumns.isNotEmpty) {
      columns[tableName] = tableColumns;
    }
  }
  return columns;
}

Map<String, Set<String>> _extractCreatedConstraintColumns(String sql) {
  final tableHeaderRegex = RegExp(
    r'CREATE TABLE\s+\[dbo\]\.\[(?<name>[^\]]+)\]\s*\(',
    caseSensitive: false,
  );
  final keyColumns = <String, Set<String>>{};
  for (final tableMatch in tableHeaderRegex.allMatches(sql)) {
    final tableName = tableMatch.namedGroup('name');
    if (tableName == null || tableName.isEmpty) continue;
    final batch = sql
        .substring(tableMatch.end)
        .split(RegExp(r'^\s*GO\s*$', multiLine: true))
        .first;
    final tableKeys = <String>{};
    for (final column in RegExp(
      r'^\s*\[(?<name>[^\]]+)\]\s+[^\r\n]*\bPRIMARY\s+KEY\b',
      caseSensitive: false,
      multiLine: true,
    ).allMatches(batch)) {
      tableKeys.add(column.namedGroup('name')!);
    }
    for (final constraint in RegExp(
      r'(?:FOREIGN\s+KEY|CHECK)\s*\((?<columns>[^)]*)\)',
      caseSensitive: false,
    ).allMatches(batch)) {
      tableKeys.addAll(
        RegExp(r'\[([^\]]+)\]\s*(?:ASC|DESC)?', caseSensitive: false)
            .allMatches(constraint.namedGroup('columns')!)
            .map((match) => match.group(1)!),
      );
    }
    for (final constraint in RegExp(
      r'(?:PRIMARY\s+KEY|UNIQUE)\b[\s\S]*?\((?<columns>[^)]*)\)',
      caseSensitive: false,
    ).allMatches(batch)) {
      tableKeys.addAll(
        RegExp(r'\[([^\]]+)\]\s*(?:ASC|DESC)?', caseSensitive: false)
            .allMatches(constraint.namedGroup('columns')!)
            .map((match) => match.group(1)!),
      );
    }
    if (tableKeys.isNotEmpty) keyColumns[tableName] = tableKeys;
  }
  return keyColumns;
}

String buildSchemaColumnRepairSql({
  required String tableName,
  required String columnName,
  required String typeDefinition,
}) {
  final quotedTable = tableName.replaceAll(']', ']]');
  final quotedColumn = columnName.replaceAll(']', ']]');
  final tableLiteral = tableName.replaceAll("'", "''");
  final columnLiteral = columnName.replaceAll("'", "''");
  final isRequired = RegExp(
    r'\bNOT\s+NULL\b',
    caseSensitive: false,
  ).hasMatch(typeDefinition);
  final hasDefault = RegExp(
    r'\bDEFAULT\b',
    caseSensitive: false,
  ).hasMatch(typeDefinition);
  final isIdentity = RegExp(
    r'\bIDENTITY\b',
    caseSensitive: false,
  ).hasMatch(typeDefinition);
  final isSupportedDefinition = RegExp(
    r"^(?:\[[^\]]+\]|[A-Za-z][A-Za-z0-9_]*)(?:\(\s*(?:max|\d+(?:\s*,\s*\d+)?)\s*\))?(?:\s+IDENTITY\(\s*-?\d+\s*,\s*-?\d+\s*\)(?:\s+NOT FOR REPLICATION)?)?(?:\s+(?:NULL|NOT NULL))?(?:\s+PRIMARY KEY)?(?:\s+(?:CONSTRAINT\s+\[[^\]]+\]\s+)?DEFAULT\s+(?:N?'(?:''|[^'])*'|\(*\s*-?\d+(?:\.\d+)?\s*\)*|NULL|GETDATE\(\)))?$",
    caseSensitive: false,
  ).hasMatch(typeDefinition);
  if (!isSupportedDefinition) {
    throw ArgumentError.value(
      typeDefinition,
      'typeDefinition',
      'Unsupported column definition for safe repair',
    );
  }
  if (isRequired && !hasDefault && !isIdentity) {
    throw ArgumentError.value(
      typeDefinition,
      'typeDefinition',
      'Cannot safely add a required column without a default',
    );
  }
  return '''
IF OBJECT_ID(N'dbo.$tableLiteral', 'U') IS NOT NULL
   AND COL_LENGTH(N'dbo.$tableLiteral', N'$columnLiteral') IS NULL
BEGIN
  ALTER TABLE [dbo].[$quotedTable] ADD [$quotedColumn] $typeDefinition;
END
''';
}

class _SchemaSource {
  const _SchemaSource({
    required this.description,
    required this.sql,
    required this.expectedTables,
    required this.expectedColumns,
    required this.expectedConstraintColumns,
  });

  final String description;
  final String sql;
  final Set<String> expectedTables;
  final Map<String, Map<String, String>> expectedColumns;
  final Map<String, Set<String>> expectedConstraintColumns;
}
