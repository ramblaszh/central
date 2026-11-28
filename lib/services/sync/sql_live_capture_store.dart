import 'dart:convert';

import '../../data/database_provider.dart';
import 'central_live_capture_receiver.dart';
import 'live_state_capture_protocol.dart';

List<Map<String, dynamic>> selectLiveCaptureDeliveryBatch(
  List<Map<String, dynamic>> page, {int maxJsonBytes = 64 * 1024}
) {
  final batch = <Map<String, dynamic>>[];
  var bytes = 1024;
  for (final row in page) {
    if (row['TableName'] != page.first['TableName']) break;
    final rowBytes = utf8.encode(jsonEncode(row)).length;
    if (batch.isNotEmpty && bytes + rowBytes > maxJsonBytes) break;
    batch.add(row);
    bytes += rowBytes;
  }
  return batch;
}

/// Staging and delivery rows are paged; historical captures are never assembled
/// into an in-memory store image. All graph work runs in the receiver transaction.
class SqlLiveCaptureStore implements LiveCaptureStore {
  SqlLiveCaptureStore(this.db);
  final DatabaseProvider db;
  Future<void>? _schemaReady;

  @override
  Future<void> ensureSchema() async {
    try {
      await (_schemaReady ??= db.execute('''
IF OBJECT_ID('dbo.CentralLiveCaptureAuthority','U') IS NULL
CREATE TABLE dbo.CentralLiveCaptureAuthority (
 ID int NOT NULL PRIMARY KEY, DeviceId nvarchar(128) COLLATE Latin1_General_100_BIN2 NOT NULL,
 SourceDatabaseId nvarchar(128) COLLATE Latin1_General_100_BIN2 NOT NULL,
 Revision bigint NOT NULL);
IF OBJECT_ID('dbo.CentralLiveCaptureReset','U') IS NULL
CREATE TABLE dbo.CentralLiveCaptureReset (
 ID int NOT NULL PRIMARY KEY, DeviceId nvarchar(128) COLLATE Latin1_General_100_BIN2 NOT NULL,
 SourceDatabaseId nvarchar(128) COLLATE Latin1_General_100_BIN2 NOT NULL,
 Revision bigint NOT NULL);
IF OBJECT_ID('dbo.CentralLiveCaptureStage','U') IS NULL
CREATE TABLE dbo.CentralLiveCaptureStage (
 ID int NOT NULL PRIMARY KEY, DeviceId nvarchar(128) COLLATE Latin1_General_100_BIN2 NOT NULL,
 DescriptorJson nvarchar(max) NOT NULL);
IF OBJECT_ID('dbo.CentralLiveCaptureChunk','U') IS NULL
CREATE TABLE dbo.CentralLiveCaptureChunk (
 ChunkNumber int NOT NULL PRIMARY KEY, Hash char(64) NOT NULL);
IF OBJECT_ID('dbo.CentralLiveCaptureRoot','U') IS NULL
CREATE TABLE dbo.CentralLiveCaptureRoot (RootId int NOT NULL PRIMARY KEY);
IF OBJECT_ID('dbo.CentralLiveCaptureRow','U') IS NULL
CREATE TABLE dbo.CentralLiveCaptureRow (
 TableName nvarchar(64) NOT NULL, RowId int NOT NULL,
 RootId int NULL, OwnerId int NULL, RecordJson nvarchar(max) NOT NULL,
 PRIMARY KEY (TableName, RowId));
IF OBJECT_ID('dbo.CentralLiveCaptureReceipt','U') IS NULL
CREATE TABLE dbo.CentralLiveCaptureReceipt (
 SourceDatabaseId nvarchar(128) COLLATE Latin1_General_100_BIN2 NOT NULL,
 Revision bigint NOT NULL, RequestId nvarchar(128) COLLATE Latin1_General_100_BIN2 NOT NULL UNIQUE,
 DescriptorJson nvarchar(max) NOT NULL,
 PRIMARY KEY (SourceDatabaseId, Revision));
IF OBJECT_ID('dbo.CentralLiveCaptureRetiredDatabase','U') IS NULL
CREATE TABLE dbo.CentralLiveCaptureRetiredDatabase (
 SourceDatabaseId nvarchar(128) COLLATE Latin1_General_100_BIN2 NOT NULL PRIMARY KEY);
IF OBJECT_ID('dbo.CentralLiveCaptureDelivery','U') IS NULL
CREATE TABLE dbo.CentralLiveCaptureDelivery (
 ID bigint IDENTITY(1,1) NOT NULL PRIMARY KEY,
 RequestId nvarchar(128) NOT NULL, TableName nvarchar(64) NOT NULL,
 RecordId int NOT NULL, ChangeType int NOT NULL, ChangeData nvarchar(max) NULL);
'''));
    } catch (_) {
      _schemaReady = null;
      rethrow;
    }
  }

  @override
  Future<T> transaction<T>(Future<T> Function() action) => db.withTransaction(action);

  @override
  Future<CaptureAuthority?> authority() async {
    final rows = await db.rawQuery(
      'SELECT * FROM dbo.CentralLiveCaptureAuthority WITH (UPDLOCK,HOLDLOCK) WHERE ID = 1');
    if (rows.isEmpty) return null;
    return CaptureAuthority(rows.single['DeviceId'].toString(),
        rows.single['SourceDatabaseId'].toString(), _int(rows.single['Revision'])!);
  }

  LiveCaptureDescriptor? _descriptor(List<Map<String, dynamic>> rows) =>
      rows.isEmpty ? null : LiveCaptureDescriptor.fromBegin(
          Map<String, dynamic>.from(jsonDecode(rows.single['DescriptorJson'].toString()) as Map));

  @override
  Future<LiveCaptureDescriptor?> receipt(String databaseId, int revision) async =>
      _descriptor(await db.query('CentralLiveCaptureReceipt',
          where: 'SourceDatabaseId = ? AND Revision = ?', whereArgs: [databaseId, revision]));

  @override
  Future<LiveCaptureDescriptor?> receiptForRequest(String requestId) async =>
      _descriptor(await db.query('CentralLiveCaptureReceipt',
          where: 'RequestId = ?', whereArgs: [requestId]));

  @override
  Future<bool> databaseRetired(String databaseId) async =>
      (await db.query('CentralLiveCaptureRetiredDatabase',
          where: 'SourceDatabaseId = ?', whereArgs: [databaseId])).isNotEmpty;

  @override
  Future<bool> databaseSeen(String databaseId) async =>
      await databaseRetired(databaseId) ||
      (await db.rawQuery(
      'SELECT TOP (1) Revision FROM dbo.CentralLiveCaptureReceipt WHERE SourceDatabaseId = ?',
      [databaseId])).isNotEmpty;

  @override
  Future<bool> resetAuthorized(String deviceId, CaptureAuthority authority) async =>
      (await db.query('CentralLiveCaptureReset',
          where: 'ID = 1 AND DeviceId = ? AND SourceDatabaseId = ? AND Revision = ?',
          whereArgs: [deviceId, authority.databaseId, authority.revision])).isNotEmpty;

  @override
  Future<void> authorizeReset(String deviceId) async {
    var current = await authority();
    if (current == null) {
      final pending = await stage();
      if (pending != null) {
        current = CaptureAuthority(deviceId, pending.identity.databaseId, 0);
      }
    }
    if (current == null) return;
    await db.delete('CentralLiveCaptureReset');
    await db.insert('CentralLiveCaptureReset', {
      'ID': 1, 'DeviceId': deviceId,
      'SourceDatabaseId': current.databaseId, 'Revision': current.revision,
    });
  }

  @override
  Future<LiveCaptureDescriptor?> stage() async => _descriptor(await db.rawQuery(
      'SELECT * FROM dbo.CentralLiveCaptureStage WITH (UPDLOCK,HOLDLOCK) WHERE ID = 1'));

  @override
  Future<bool> stageOwnedBy(String deviceId) async =>
      (await db.query('CentralLiveCaptureStage', where: 'ID = 1 AND DeviceId = ?',
          whereArgs: [deviceId])).isNotEmpty;

  @override
  Future<void> createStage(String deviceId, LiveCaptureDescriptor descriptor) async {
    await db.insert('CentralLiveCaptureStage', {
      'ID': 1, 'DeviceId': deviceId,
      'DescriptorJson': liveCaptureCanonicalJson(descriptor.begin),
    });
    for (final root in descriptor.roots) {
      await db.insert('CentralLiveCaptureRoot', {'RootId': root});
    }
  }

  @override
  Future<String?> chunkHash(int number) async {
    final rows = await db.query('CentralLiveCaptureChunk',
        where: 'ChunkNumber = ?', whereArgs: [number]);
    return rows.isEmpty ? null : rows.single['Hash'].toString().trim();
  }

  @override
  Future<void> saveChunk(int number, String table, String hash, List<Map<String, dynamic>> rows) async {
    for (final row in rows) {
      final root = switch (table) {
        'RestaurantTable' => row['ID'],
        'RestaurantSubTable' => _field(row, 'ParentTableId'),
        'TableOrder' => _field(row, 'Table'),
        _ => null,
      };
      final owner = table == 'OrderArticle' ? _field(row, 'Order') : null;
      // The stage PK catches duplicate row IDs across different chunks.
      if ((await db.query('CentralLiveCaptureRow',
          where: 'TableName = ? AND RowId = ?', whereArgs: [table, row['ID']])).isNotEmpty) {
        captureError('duplicate_row', 'Row ID appears in more than one chunk', rebootstrap: true);
      }
      await db.insert('CentralLiveCaptureRow', {
        'TableName': table, 'RowId': row['ID'],
        'RootId': _int(root), 'OwnerId': _int(owner),
        'RecordJson': jsonEncode(row),
      });
    }
    await db.insert('CentralLiveCaptureChunk', {'ChunkNumber': number, 'Hash': hash});
  }

  String _orderRootExpression(String alias) =>
      'CASE WHEN $alias.[SubTableId] IS NOT NULL THEN '
      '(SELECT s.[ParentTableId] FROM [RestaurantSubTable] s WHERE s.[ID] = $alias.[SubTableId]) '
      'ELSE $alias.[Table] END';

  String _rootExpression(String table, String alias) => switch (table) {
    'RestaurantTable' => '$alias.[ID]',
    'RestaurantSubTable' => '$alias.[ParentTableId]',
    'TableOrder' => _orderRootExpression(alias),
    'OrderArticle' => '(SELECT ${_orderRootExpression('o')} FROM [TableOrder] o WHERE o.[ID] = $alias.[Order])',
    _ => throw ArgumentError.value(table),
  };

  String _covered(String table, String alias, LiveCaptureDescriptor descriptor) =>
      descriptor.scope == 'store' ? '1 = 1' :
          '${_rootExpression(table, alias)} IN (SELECT RootId FROM dbo.CentralLiveCaptureRoot)';

  @override
  Future<void> applyGraph(LiveCaptureDescriptor descriptor) async {
    for (final table in liveCaptureTables) {
      final count = await db.rawQuery(
          'SELECT COUNT_BIG(*) AS N FROM dbo.CentralLiveCaptureRow WHERE TableName = ?', [table]);
      if (_int(count.single['N']) != descriptor.counts[table]) {
        captureError('staging_count_mismatch', 'Staged row count differs from manifest');
      }
    }
    if (descriptor.scope == 'store') {
      final mismatch = await db.rawQuery('''
SELECT TOP (1) r.RootId FROM dbo.CentralLiveCaptureRoot r
FULL OUTER JOIN (SELECT RowId FROM dbo.CentralLiveCaptureRow WHERE TableName = 'RestaurantTable') s
 ON s.RowId = r.RootId WHERE r.RootId IS NULL OR s.RowId IS NULL
''');
      if (mismatch.isNotEmpty) captureError('root_manifest_mismatch', 'Store root manifest is incomplete');
    } else {
      await db.execute(r'''
    UPDATE o SET RootId = s.RootId FROM dbo.CentralLiveCaptureRow o
    LEFT JOIN dbo.CentralLiveCaptureRow s ON s.TableName = 'RestaurantSubTable'
     AND s.RowId = TRY_CONVERT(int, JSON_VALUE(o.RecordJson, '$.SubTableId'))
    WHERE o.TableName = 'TableOrder' AND JSON_VALUE(o.RecordJson, '$.SubTableId') IS NOT NULL
    ''');
      await db.execute('''
UPDATE a SET RootId = o.RootId FROM dbo.CentralLiveCaptureRow a
LEFT JOIN dbo.CentralLiveCaptureRow o ON o.TableName = 'TableOrder' AND o.RowId = a.OwnerId
WHERE a.TableName = 'OrderArticle'
''');
      if ((await db.rawQuery('''
SELECT TOP (1) RowId FROM dbo.CentralLiveCaptureRow
WHERE RootId IS NULL OR RootId NOT IN (SELECT RootId FROM dbo.CentralLiveCaptureRoot)
''')).isNotEmpty) {
        captureError('scope_incomplete', 'Rows outside declared roots require a store capture', rebootstrap: true);
      }
      for (final table in liveCaptureTables) {
        final root = _rootExpression(table, 't');
        if ((await db.rawQuery('''
SELECT TOP (1) t.ID FROM [$table] t
JOIN dbo.CentralLiveCaptureRow s ON s.TableName = ? AND s.RowId = t.ID
WHERE $root IS NULL OR $root NOT IN (SELECT RootId FROM dbo.CentralLiveCaptureRoot)
''', [table])).isNotEmpty) {
          captureError('ownership_conflict', 'Move requires both old and new roots', rebootstrap: true);
        }
      }
    }

    // Derive actual disappearances from the committed-before graph, child-first.
    for (final table in liveCaptureTables.reversed) {
      final covered = _covered(table, 't', descriptor);
      await db.execute('''
INSERT INTO dbo.CentralLiveCaptureDelivery (RequestId,TableName,RecordId,ChangeType,ChangeData)
SELECT ?, ?, t.ID, 3, NULL FROM [$table] t
WHERE ($covered) AND NOT EXISTS
 (SELECT 1 FROM dbo.CentralLiveCaptureRow s WHERE s.TableName = ? AND s.RowId = t.ID)
''', [descriptor.identity.requestId, table, table]);
      await db.execute('DELETE t FROM [$table] t WHERE $covered');
    }

    for (final table in liveCaptureTables) {
      final columnRows = await db.rawQuery(
          'SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = ?', [table]);
      final columns = {
        for (final row in columnRows)
          row['COLUMN_NAME'].toString().toLowerCase(): row['COLUMN_NAME'].toString(),
      };
      final schemaDiagnostics = <String, dynamic>{
        'requestId': descriptor.identity.requestId,
        'sourceDatabaseId': descriptor.identity.databaseId,
        'captureRevision': descriptor.identity.revision,
        'tableName': table,
        'databaseColumns': columns.values.toList(),
        'metadataKeys': columnRows.isEmpty ? <String>[] : columnRows.first.keys.toList(),
      };
      if (!columns.containsKey('id')) {
        captureError('schema_mismatch', '$table has no ID column; diagnostics=${jsonEncode({
          ...schemaDiagnostics,
          'reason': 'missing_id_column',
        })}');
      }
      var afterId = 0;
      await db.execute('SET IDENTITY_INSERT [$table] ON');
      try {
        while (true) {
          final page = await db.rawQuery('''
SELECT TOP (100) RowId, RecordJson FROM dbo.CentralLiveCaptureRow
WHERE TableName = ? AND RowId > ? ORDER BY RowId
''', [table, afterId]);
          if (page.isEmpty) break;
          final ids = <int>[];
          for (final staged in page) {
            final row = Map<String, dynamic>.from(jsonDecode(staged['RecordJson'].toString()) as Map);
            final normalized = <String, dynamic>{};
            for (final entry in row.entries) {
              final name = columns[entry.key.toLowerCase()];
              if (name == null || normalized.containsKey(name)) {
                captureError('schema_mismatch', 'Unknown/duplicate $table column ${entry.key}; diagnostics=${jsonEncode({
                  ...schemaDiagnostics,
                  'reason': name == null ? 'unknown_column' : 'duplicate_column',
                  'rowId': staged['RowId'],
                  'sourceColumn': entry.key,
                  'mappedColumn': name,
                  'sourceColumns': row.keys.toList(),
                })}');
              }
              normalized[name] = entry.value;
            }
            await db.insert(table, normalized);
            afterId = _int(staged['RowId'])!;
            ids.add(afterId);
          }
          // Read database-normalized AFTER rows for downstream, never source deltas.
          final records = await db.rawQuery(
              'SELECT * FROM [$table] WHERE ID IN (${List.filled(ids.length, '?').join(',')}) ORDER BY ID', ids);
          if (records.length != ids.length) throw StateError('Inserted capture rows missing');
          for (final record in records) {
            await db.insert('CentralLiveCaptureDelivery', {
              'RequestId': descriptor.identity.requestId, 'TableName': table,
              'RecordId': record['ID'], 'ChangeType': 1,
              'ChangeData': jsonEncode(record, toEncodable: (value) =>
                  value is DateTime ? value.toIso8601String() : throw StateError('Unsupported SQL value')),
            });
          }
        }
      } finally {
        await db.execute('SET IDENTITY_INSERT [$table] OFF');
      }
    }
  }

  @override
  Future<void> commitReceipt(String deviceId, LiveCaptureDescriptor descriptor) async {
    await db.insert('CentralLiveCaptureReceipt', {
      'SourceDatabaseId': descriptor.identity.databaseId,
      'Revision': descriptor.identity.revision, 'RequestId': descriptor.identity.requestId,
      'DescriptorJson': liveCaptureCanonicalJson(descriptor.begin),
    });
    await db.delete('CentralLiveCaptureAuthority');
    await db.insert('CentralLiveCaptureAuthority', {
      'ID': 1, 'DeviceId': deviceId,
      'SourceDatabaseId': descriptor.identity.databaseId, 'Revision': descriptor.identity.revision,
    });
    await db.delete('CentralLiveCaptureReset');
  }

  @override
  Future<void> clearStage({bool abandon = false}) async {
    if (abandon) {
      final pending = await stage();
      if (pending != null && !await databaseSeen(pending.identity.databaseId)) {
        await db.insert('CentralLiveCaptureRetiredDatabase', {
          'SourceDatabaseId': pending.identity.databaseId,
        });
      }
    }
    for (final table in ['CentralLiveCaptureRow', 'CentralLiveCaptureRoot',
      'CentralLiveCaptureChunk', 'CentralLiveCaptureStage']) {
      await db.delete(table);
    }
  }

  Future<List<Map<String, dynamic>>> deliveryPage() => db.rawQuery(
      'SELECT TOP (100) * FROM dbo.CentralLiveCaptureDelivery ORDER BY ID');

  Future<void> acknowledgeDelivery(int throughId) =>
      db.delete('CentralLiveCaptureDelivery', where: 'ID <= ?', whereArgs: [throughId]).then((_) {});

  static Object? _field(Map<String, dynamic> row, String name) {
    for (final entry in row.entries) {
      if (entry.key.toLowerCase() == name.toLowerCase()) return entry.value;
    }
    return null;
  }
  static int? _int(Object? value) =>
      value is int ? value : int.tryParse(value?.toString() ?? '');
}
