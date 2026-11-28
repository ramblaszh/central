import 'dart:convert';

import 'package:central/data/database_provider.dart';
import 'package:central/services/sync/central_live_capture_receiver.dart';
import 'package:central/services/sync/live_state_capture_protocol.dart';
import 'package:central/services/sync/sql_live_capture_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'central_live_capture_receiver_test.dart'
    show CaptureFixture, captureFailure;

/// Executes the adapter's bounded graph operations against a deterministic SQL
/// model. This is not a substitute for running against Microsoft SQL Server.
class CaptureSqlModel implements DatabaseProvider {
  Map<String, List<Map<String, dynamic>>> tables = {};
  final statements = <String>[];
  final schemaColumns = <String, List<String>>{};
  int nextDeliveryId = 1;
  int largestPage = 0;
  String? failInsertTable;
  List<Map<String, dynamic>> rows(String table) =>
      tables.putIfAbsent(table, () => []);
  List<Map<String, dynamic>> get staged => rows('CentralLiveCaptureRow');
  Set<int> get roots =>
      rows('CentralLiveCaptureRoot').map((r) => r['RootId'] as int).toSet();
  List<Map<String, dynamic>> copy(Iterable<Map<String, dynamic>> rows) =>
      rows.map((row) => Map<String, dynamic>.from(row)).toList();

  dynamic orderRoot(Map<String, dynamic> row, {required bool useSubTables}) {
    if (useSubTables && row['SubTableId'] != null) {
      return rows('RestaurantSubTable').where((subtable) => subtable['ID'] == row['SubTableId'])
          .firstOrNull?['ParentTableId'];
    }
    return row['Table'];
  }

  dynamic rootOf(String table, Map<String, dynamic> row, {bool useSubTables = false}) => switch (table) {
    'RestaurantTable' => row['ID'],
    'RestaurantSubTable' => row['ParentTableId'],
    'TableOrder' => orderRoot(row, useSubTables: useSubTables),
    'OrderArticle' => rows('TableOrder').where((order) => order['ID'] == row['Order'])
        .map((order) => orderRoot(order, useSubTables: useSubTables)).firstOrNull,
    _ => throw StateError(table),
  };
  bool covered(String sql, String table, Map<String, dynamic> row) =>
      sql.contains('1 = 1') || roots.contains(rootOf(table, row, useSubTables: sql.contains('SubTableId')));
  String bracketTable(String sql) =>
      RegExp(r'FROM \[([^\]]+)\]').firstMatch(sql)!.group(1)!;

  @override
  bool get isSqlServer => true;
  @override
  Future<void> init() async {}
  @override
  Future<void> dispose() async {}

  @override
  Future<T> withTransaction<T>(Future<T> Function() action) async {
    final oldTables = jsonDecode(jsonEncode(tables)) as Map;
    final oldId = nextDeliveryId;
    try {
      return await action();
    } catch (_) {
      tables = {
        for (final entry in oldTables.entries)
          entry.key as String: (entry.value as List)
              .map((row) => Map<String, dynamic>.from(row as Map))
              .toList(),
      };
      nextDeliveryId = oldId;
      rethrow;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> query(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    if (where == null) return copy(rows(table));
    final clauses = where.split(' AND ');
    return copy(
      rows(table).where((row) {
        var arg = 0;
        for (final clause in clauses) {
          final parts = clause.split(' = ');
          final expected = parts.last == '?'
              ? whereArgs![arg++]
              : int.parse(parts.last);
          if (row[parts.first] != expected) return false;
        }
        return true;
      }),
    );
  }

  @override
  Future<int> insert(String table, Map<String, dynamic> values) async {
    if (failInsertTable == table)
      throw StateError('simulated row write failure');
    rows(table).add({
      if (table == 'CentralLiveCaptureDelivery') 'ID': nextDeliveryId++,
      for (final entry in values.entries)
        entry.key: liveCaptureTables.contains(table) && entry.value is bool
            ? (entry.value == true ? 1 : 0)
            : entry.value,
    });
    return 1;
  }

  @override
  Future<int> update(
    String table,
    Map<String, dynamic> values, {
    String? where,
    List<dynamic>? whereArgs,
  }) => throw UnimplementedError();
  @override
  Future<int> delete(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    if (where != null && where != 'ID <= ?')
      throw StateError('Unexpected DELETE $where');
    final before = rows(table).length;
    rows(
      table,
    ).removeWhere((row) => where == null || row['ID'] <= whereArgs!.single);
    return before - rows(table).length;
  }

  @override
  Future<List<Map<String, dynamic>>> rawQuery(
    String sql, [
    List<dynamic>? arguments,
  ]) async {
    statements.add(sql);
    final args = arguments ?? [];
    if (sql.contains('FROM dbo.CentralLiveCaptureAuthority'))
      return copy(rows('CentralLiveCaptureAuthority'));
    if (sql.contains('FROM dbo.CentralLiveCaptureStage'))
      return copy(rows('CentralLiveCaptureStage'));
    if (sql.contains('FROM dbo.CentralLiveCaptureReceipt')) {
      return copy(
        rows(
          'CentralLiveCaptureReceipt',
        ).where((row) => row['SourceDatabaseId'] == args.single).take(1),
      );
    }
    if (sql.contains('FROM dbo.CentralLiveCaptureDelivery'))
      return copy(rows('CentralLiveCaptureDelivery').take(100));
    if (sql.contains('COUNT_BIG')) {
      return [
        {'N': staged.where((row) => row['TableName'] == args.single).length},
      ];
    }
    if (sql.contains('FULL OUTER JOIN')) {
      final actual = staged
          .where((r) => r['TableName'] == 'RestaurantTable')
          .map((r) => r['RowId'] as int)
          .toSet();
      return roots
          .difference(actual)
          .union(actual.difference(roots))
          .map((id) => {'RootId': id})
          .toList();
    }
    if (sql.contains('WHERE RootId IS NULL')) {
      return copy(
        staged.where((row) => !roots.contains(row['RootId'])).take(1),
      );
    }
    if (sql.contains('JOIN dbo.CentralLiveCaptureRow s')) {
      final table = bracketTable(sql);
      final incoming = staged
          .where((r) => r['TableName'] == table)
          .map((r) => r['RowId'])
          .toSet();
      return copy(
        rows(table)
            .where(
              (r) =>
                  incoming.contains(r['ID']) &&
                  !roots.contains(rootOf(table, r, useSubTables: sql.contains('SubTableId'))),
            )
            .take(1),
      );
    }
    if (sql.contains('INFORMATION_SCHEMA.COLUMNS')) {
      final table = args.single;
      final configuredColumns = schemaColumns[table];
      if (configuredColumns != null) {
        return configuredColumns.map((name) => {'COLUMN_NAME': name}).toList();
      }
      final names = <String>{'ID'};
      for (final row in staged.where((row) => row['TableName'] == table)) {
        names.addAll(
          (jsonDecode(row['RecordJson'] as String) as Map).keys.cast<String>(),
        );
      }
      return names.map((name) => {'COLUMN_NAME': name}).toList();
    }
    if (sql.contains('SELECT TOP (100) RowId, RecordJson')) {
      final page =
          staged
              .where(
                (row) => row['TableName'] == args[0] && row['RowId'] > args[1],
              )
              .toList()
            ..sort((a, b) => (a['RowId'] as int).compareTo(b['RowId'] as int));
      final result = copy(page.take(100));
      if (result.length > largestPage) largestPage = result.length;
      return result;
    }
    if (sql.contains('WHERE ID IN')) {
      return copy(
        rows(bracketTable(sql)).where((row) => args.contains(row['ID'])),
      );
    }
    throw StateError('Unexpected SQL query: $sql');
  }

  @override
  Future<void> execute(String sql, [List<dynamic>? arguments]) async {
    statements.add(sql);
    final args = arguments ?? [];
    if (sql.contains("IF OBJECT_ID('dbo.CentralLiveCaptureAuthority'")) return;
    if (sql.startsWith('SET IDENTITY_INSERT')) return;
    if (sql.contains('UPDATE o SET RootId')) {
      for (final order in staged.where((row) => row['TableName'] == 'TableOrder')) {
        final record = jsonDecode(order['RecordJson'] as String) as Map;
        if (record['SubTableId'] == null) continue;
        order['RootId'] = staged.where((row) =>
            row['TableName'] == 'RestaurantSubTable' && row['RowId'] == record['SubTableId'])
            .firstOrNull?['RootId'];
      }
      return;
    }
    if (sql.contains('UPDATE a SET RootId')) {
      for (final article in staged.where(
        (row) => row['TableName'] == 'OrderArticle',
      )) {
        article['RootId'] = staged
            .where(
              (row) =>
                  row['TableName'] == 'TableOrder' &&
                  row['RowId'] == article['OwnerId'],
            )
            .firstOrNull?['RootId'];
      }
      return;
    }
    if (sql.contains('INSERT INTO dbo.CentralLiveCaptureDelivery')) {
      final table = args[1] as String;
      final incoming = staged
          .where((r) => r['TableName'] == table)
          .map((r) => r['RowId'])
          .toSet();
      for (final row in rows(
        table,
      ).where((r) => covered(sql, table, r) && !incoming.contains(r['ID']))) {
        await insert('CentralLiveCaptureDelivery', {
          'RequestId': args.first,
          'TableName': table,
          'RecordId': row['ID'],
          'ChangeType': 3,
          'ChangeData': null,
        });
      }
      return;
    }
    if (sql.startsWith('DELETE t FROM')) {
      final table = bracketTable(sql);
      rows(table).removeWhere((row) => covered(sql, table, row));
      return;
    }
    final insertMatch = RegExp(
      r'INSERT INTO \[([^\]]+)\] \(([^)]+)\) VALUES',
    ).firstMatch(sql);
    if (insertMatch != null) {
      final table = insertMatch.group(1)!;
      if (failInsertTable == table)
        throw StateError('simulated row write failure');
      final names = insertMatch
          .group(2)!
          .split(',')
          .map((name) => name.substring(1, name.length - 1))
          .toList();
      rows(table).add({
        for (var index = 0; index < names.length; index++)
          names[index]: args[index] is bool
              ? (args[index] == true ? 1 : 0)
              : args[index],
      });
      return;
    }
    throw StateError('Unexpected SQL execute: $sql');
  }
}

Map<String, List<Map<String, dynamic>>> graphFixture() => {
  'RestaurantTable': [
    {'ID': 1, 'State': 2},
    {'ID': 2, 'State': 1},
  ],
  'RestaurantSubTable': [
    {'ID': 11, 'ParentTableId': 1},
    {'ID': 22, 'ParentTableId': 2},
  ],
  'TableOrder': [
    {'ID': 101, 'Table': 1, 'Status': 'paid'},
    {'ID': 202, 'Table': 2, 'Status': 'cancelled'},
  ],
  'OrderArticle': [
    {
      'ID': 1001,
      'Order': 101,
      'Quantity': -2,
      'KitchenTicketPrinted': true,
      'KitchenTicketPrintedQty': -1,
      'MenuDetailsJson': '{"PlateStatuses":{"1":"prepared"}}',
    },
    {'ID': 2002, 'Order': 202, 'Quantity': 1},
  ],
};

void main() {
  late CaptureSqlModel db;
  late SqlLiveCaptureStore store;
  late CentralLiveCaptureReceiver receiver;
  setUp(() {
    db = CaptureSqlModel();
    store = SqlLiveCaptureStore(db);
    receiver = CentralLiveCaptureReceiver(store);
  });

  test(
    'SQL adapter preserves complete raw history and emits normalized after rows, no snapshots',
    () async {
      await CaptureFixture(rows: graphFixture()).send(receiver);
      expect(db.rows('TableOrder').map((row) => row['Status']), [
        'paid',
        'cancelled',
      ]);
      final negative = db.rows('OrderArticle').first;
      expect(negative['Quantity'], -2);
      expect(negative['KitchenTicketPrinted'], 1);
      final delivered = db
          .rows('CentralLiveCaptureDelivery')
          .firstWhere((row) => row['TableName'] == 'OrderArticle');
      expect(jsonDecode(delivered['ChangeData'] as String), negative);
      expect(
        db.statements
            .where((sql) => sql.startsWith('DELETE t FROM'))
            .map((sql) => db.bracketTable(sql)),
        liveCaptureTables.reversed,
      );
      expect(db.rows('CentralLiveCaptureRow'), isEmpty);
      expect(db.rows('CentralLiveCaptureReceipt'), hasLength(1));
    },
  );

  test(
    'roots replacement deletes omissions only inside group and retains distinct article IDs',
    () async {
      await CaptureFixture(rows: graphFixture()).send(receiver);
      await store.acknowledgeDelivery(db.nextDeliveryId);
      final next = graphFixture()
        ..['RestaurantTable'] = [
          {'ID': 1, 'State': 3},
        ]
        ..['RestaurantSubTable'] = []
        ..['TableOrder'] = [
          {'ID': 101, 'Table': 1, 'Status': 'paid'},
        ]
        ..['OrderArticle'] = [
          {'ID': 1001, 'Order': 101, 'Quantity': -2},
          {'ID': 1002, 'Order': 101, 'Quantity': 2},
          {'ID': 1003, 'Order': 101, 'Quantity': 1},
        ];
      await CaptureFixture(
        revision: '2',
        previous: '1',
        scope: 'roots',
        roots: [1],
        rows: next,
      ).send(receiver);
      expect(db.rows('RestaurantTable').map((row) => row['ID']).toSet(), {
        1,
        2,
      });
      expect(db.rows('RestaurantSubTable'), [
        {'ID': 22, 'ParentTableId': 2},
      ]);
      expect(db.rows('OrderArticle').map((row) => row['ID']).toSet(), {
        1001,
        1002,
        1003,
        2002,
      });
      final deletes = db
          .rows('CentralLiveCaptureDelivery')
          .where((row) => row['ChangeType'] == 3);
      expect(deletes.map((row) => '${row['TableName']}:${row['RecordId']}'), [
        'RestaurantSubTable:11',
      ]);
    },
  );

  test(
    'empty roots capture clears a root while store manifest omission clears all absent roots',
    () async {
      await CaptureFixture(rows: graphFixture()).send(receiver);
      await CaptureFixture(
        revision: '2',
        previous: '1',
        scope: 'roots',
        roots: [1],
      ).send(receiver);
      expect(db.rows('RestaurantTable').single['ID'], 2);
      expect(db.rows('OrderArticle').single['ID'], 2002);
      await CaptureFixture(revision: '3', previous: '2').send(receiver);
      expect(liveCaptureTables.every((table) => db.rows(table).isEmpty), true);
    },
  );

  test('subtable root capture uses its parent rather than the raw Table field', () async {
    final initial = graphFixture();
    initial['TableOrder']!.first.addAll({'Table': null, 'SubTableId': 11});
    await CaptureFixture(rows: initial).send(receiver);
    await store.acknowledgeDelivery(db.nextDeliveryId);
    final response = await CaptureFixture(
      revision: '2',
      previous: '1',
      scope: 'roots',
      roots: [1],
      rows: {
        'RestaurantTable': [initial['RestaurantTable']!.first],
        'RestaurantSubTable': [initial['RestaurantSubTable']!.first],
        'TableOrder': [{...initial['TableOrder']!.first, 'Status': 'open'}],
        'OrderArticle': [initial['OrderArticle']!.first],
      },
    ).send(receiver);
    expect(response['status'], 'committed');
    expect(db.rows('TableOrder').where((row) => row['ID'] == 101), [
      {'ID': 101, 'Table': null, 'SubTableId': 11, 'Status': 'open'},
    ]);
    expect(db.rows('TableOrder').where((row) => row['ID'] == 202).single['Status'], 'cancelled');
    await CaptureFixture(
      revision: '3', previous: '2', scope: 'roots', roots: [1],
    ).send(receiver);
    expect(db.rows('TableOrder').map((row) => row['ID']), [202]);
    expect(db.rows('OrderArticle').map((row) => row['ID']), [2002]);
    expect(
      db.rows('CentralLiveCaptureDelivery')
          .where((row) => row['ChangeType'] == 3)
          .map((row) => '${row['TableName']}:${row['RecordId']}'),
      ['OrderArticle:1001', 'TableOrder:101', 'RestaurantSubTable:11', 'RestaurantTable:1'],
    );
  });

  test(
    'cross-root row move rejects incomplete ownership group, accepts both roots',
    () async {
      await CaptureFixture(rows: graphFixture()).send(receiver);
      final moved = graphFixture();
      moved['TableOrder']![1]['Table'] = 1;
      final incomplete = CaptureFixture(
        revision: '2',
        previous: '1',
        scope: 'roots',
        roots: [1],
        rows: {
          'RestaurantTable': [moved['RestaurantTable']!.first],
          'TableOrder': moved['TableOrder']!,
          'OrderArticle': moved['OrderArticle']!,
        },
      );
      await expectLater(
        incomplete.send(receiver),
        captureFailure('ownership_conflict'),
      );
      expect(db.rows('TableOrder').last['Table'], 2);
      // Explicit new epoch reset abandons the rejected immutable stage.
      await receiver.authorizeReset('server');
      await CaptureFixture(
        database: 'database-2',
        rows: graphFixture(),
      ).send(receiver);
      await CaptureFixture(
        database: 'database-2',
        revision: '2',
        previous: '1',
        scope: 'roots',
        roots: [1, 2],
        rows: moved,
      ).send(receiver);
      expect(db.rows('TableOrder').last['Table'], 1);
      expect(db.rows('OrderArticle').map((row) => row['ID']).toSet(), {
        1001,
        2002,
      });
    },
  );

  test('root manifest mismatch is rejected before destructive SQL', () async {
    await expectLater(
      CaptureFixture(rows: graphFixture(), roots: [1]).send(receiver),
      captureFailure('root_manifest_mismatch'),
    );
    expect(
      db.statements.where((sql) => sql.startsWith('DELETE t FROM')),
      isEmpty,
    );
    expect(db.rows('CentralLiveCaptureAuthority'), isEmpty);
  });

  test(
    'abandoned uncommitted database identity cannot return under a later reset grant',
    () async {
      await receiver.receive('server', CaptureFixture().begin);
      await receiver.authorizeReset('server');
      await CaptureFixture(database: 'database-2').send(receiver);
      await receiver.authorizeReset('server');
      await expectLater(
        CaptureFixture().send(receiver),
        captureFailure('authority_conflict'),
      );
      expect(
        db.rows('CentralLiveCaptureRetiredDatabase').single['SourceDatabaseId'],
        'database-1',
      );
    },
  );

  for (final reason in ['missing_id_column', 'unknown_column', 'duplicate_column']) {
    test('schema rejection diagnoses $reason without leaking row values or committing deletes', () async {
      await CaptureFixture(rows: graphFixture()).send(receiver);
      await store.acknowledgeDelivery(db.nextDeliveryId);
      final before = jsonEncode({
        for (final table in liveCaptureTables) table: db.rows(table),
      });
      db.schemaColumns['RestaurantTable'] = reason == 'missing_id_column' ? ['State'] : ['ID', 'State'];
      final next = CaptureFixture(
        revision: '2',
        previous: '1',
        rows: {
          'RestaurantTable': [
            {
              'ID': 3,
              'State': 2,
              if (reason == 'unknown_column') 'UnexpectedColumn': 'DO_NOT_LOG_ROW_VALUE',
              if (reason == 'duplicate_column') 'id': 3,
            },
          ],
        },
      );
      await expectLater(
        next.send(receiver),
        throwsA(isA<LiveCaptureError>()
            .having((error) => error.code, 'code', 'schema_mismatch')
            .having((error) => error.message, 'diagnostics', allOf(
              contains('"reason":"$reason"'),
              contains('"tableName":"RestaurantTable"'),
              contains('"captureRevision":2'),
              contains('"databaseColumns":'),
              contains('"metadataKeys":["COLUMN_NAME"]'),
              isNot(contains('DO_NOT_LOG_ROW_VALUE')),
            ))),
      );
      expect(jsonEncode({
        for (final table in liveCaptureTables) table: db.rows(table),
      }), before);
      expect(db.rows('CentralLiveCaptureReceipt'), hasLength(1));
      expect(db.rows('CentralLiveCaptureStage'), hasLength(1));
      expect(db.rows('CentralLiveCaptureDelivery'), isEmpty);
    });
  }

  test(
    'row insert failure rolls back deletes and durable delivery, retains retryable stage',
    () async {
      await CaptureFixture(rows: graphFixture()).send(receiver);
      await store.acknowledgeDelivery(db.nextDeliveryId);
      final before = jsonEncode({
        for (final table in liveCaptureTables) table: db.rows(table),
      });
      final next = CaptureFixture(
        revision: '2',
        previous: '1',
        rows: {
          'RestaurantTable': [
            {'ID': 3},
          ],
          'TableOrder': [
            {'ID': 303, 'Table': 3},
          ],
        },
      );
      db.failInsertTable = 'TableOrder';
      await expectLater(next.send(receiver), throwsStateError);
      expect(
        jsonEncode({
          for (final table in liveCaptureTables) table: db.rows(table),
        }),
        before,
      );
      expect(db.rows('CentralLiveCaptureDelivery'), isEmpty);
      expect(db.rows('CentralLiveCaptureReceipt'), hasLength(1));
      expect(db.rows('CentralLiveCaptureStage'), hasLength(1));
      expect(db.statements, contains('SET IDENTITY_INSERT [TableOrder] OFF'));
      db.failInsertTable = null;
      await receiver.receive('server', next.commit);
      expect(db.rows('TableOrder').single['ID'], 303);
    },
  );

  test(
    'more than 100 rows are applied through bounded pages without a whole-store row cap',
    () async {
      await CaptureFixture(
        rows: {
          'OrderArticle': [
            for (var id = 1; id <= 251; id++)
              {'ID': id, 'Order': 0, 'Quantity': -1},
          ],
        },
      ).send(receiver);
      expect(db.rows('OrderArticle'), hasLength(251));
      expect(db.largestPage, 100);
      expect(await store.deliveryPage(), hasLength(100));
      expect(db.rows('CentralLiveCaptureDelivery'), hasLength(251));
    },
  );

  test(
    'downstream batches stay ordered and byte-bounded, retaining a large individual row',
    () {
      final page = [
        for (var id = 1; id <= 3; id++)
          {'ID': id, 'TableName': 'OrderArticle', 'ChangeData': 'x' * 40000},
      ];
      expect(selectLiveCaptureDeliveryBatch(page).map((row) => row['ID']), [1]);
      expect(
        selectLiveCaptureDeliveryBatch(page, maxJsonBytes: 100).single['ID'],
        1,
      );
      expect(selectLiveCaptureDeliveryBatch([]), isEmpty);
    },
  );
}
