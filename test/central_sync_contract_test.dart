import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:central/data/database_provider.dart';
import 'package:central/models/connection_api_key.dart';
import 'package:central/models/sync_tiers.dart';
import 'package:central/services/central_server_manager.dart';
import 'package:central/services/client_sync_server.dart';
import 'package:central/services/sync/wire_serializer.dart';
import 'package:central/services/sync/table_consistency_checksum.dart';
import 'package:central/services/sync/live_state_capture_protocol.dart';

class _ReplicaChecksumDb implements DatabaseProvider {
  _ReplicaChecksumDb(this.rows, {this.failRead = false});

  final List<Map<String, dynamic>> rows;
  final bool failRead;
  final _transactionZoneKey = Object();
  Future<void> _transactionTail = Future<void>.value();
  bool inTransaction = false;

  @override
  bool get isSqlServer => false;

  @override
  Future<T> withTransaction<T>(Future<T> Function() action) {
    if (Zone.current[_transactionZoneKey] == true) return action();
    final result = _transactionTail.then((_) => runZoned(() async {
      final before = rows.map(Map<String, dynamic>.from).toList();
      inTransaction = true;
      try {
        return await action();
      } catch (_) {
        rows
          ..clear()
          ..addAll(before);
        rethrow;
      } finally {
        inTransaction = false;
      }
    }, zoneValues: {_transactionZoneKey: true}));
    _transactionTail = result.then<void>((_) {}, onError: (Object error, StackTrace stackTrace) {});
    return result;
  }

  @override
  Future<List<Map<String, dynamic>>> query(String table, {String? where, List<dynamic>? whereArgs}) async {
    if (failRead) throw StateError('Replica read failed');
    return rows;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SqlReplicaComparisonDb extends _ReplicaChecksumDb {
  _SqlReplicaComparisonDb(this.databaseName, {this.matches = true, this.serverName = 'local', this.type = 'nvarchar'})
      : super([], failRead: true);

  final String databaseName;
  final bool matches;
  final String serverName;
  final String type;
  final queries = <String>[];

  @override
  bool get isSqlServer => true;

  @override
  Future<List<Map<String, dynamic>>> rawQuery(String sql, [List<dynamic>? arguments]) async {
    queries.add(sql);
    if (sql.contains('SERVERPROPERTY')) {
      return [{'DatabaseName': databaseName, 'ServerName': serverName}];
    }
    if (sql.contains('INFORMATION_SCHEMA.COLUMNS')) {
      return [
        {'COLUMN_NAME': 'ID', 'DATA_TYPE': 'int'},
        {'COLUMN_NAME': 'Name', 'DATA_TYPE': type, 'CHARACTER_MAXIMUM_LENGTH': '100'},
      ];
    }
    return [{'TablesMatch': matches ? '1' : '0'}];
  }
}

class _ReplicaInsertDb implements DatabaseProvider {
  _ReplicaInsertDb({
    this.hasIdentity = true,
    this.failEnable = false,
    this.failInsert = false,
  });

  final bool hasIdentity;
  final bool failEnable;
  final bool failInsert;
  final statements = <String>[];
  final insertArguments = <List<dynamic>>[];
  bool inTransaction = false;

  @override
  bool get isSqlServer => true;

  @override
  Future<T> withTransaction<T>(Future<T> Function() action) async {
    expect(inTransaction, isFalse);
    inTransaction = true;
    statements.add('BEGIN');
    try {
      final result = await action();
      statements.add('COMMIT');
      return result;
    } catch (_) {
      statements.add('ROLLBACK');
      rethrow;
    } finally {
      inTransaction = false;
    }
  }

  @override
  Future<void> execute(String sql, [List<dynamic>? arguments]) async {
    expect(inTransaction, isTrue, reason: 'Identity toggles require a reserved SQL session');
    statements.add(sql);
    if (failEnable && sql.endsWith(' ON')) {
      throw StateError('Another table already has IDENTITY_INSERT ON');
    }
  }

  @override
  Future<List<Map<String, dynamic>>> rawQuery(String sql, [List<dynamic>? arguments]) async {
    expect(inTransaction, isTrue, reason: 'Replica writes require the reserved SQL session');
    statements.add(sql);
    if (sql.contains('sys.identity_columns')) {
      return hasIdentity ? [{'name': 'ID'}] : [];
    }
    if (failInsert) throw StateError('Insert failed');
    insertArguments.add(List<dynamic>.from(arguments ?? []));
    return [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ReplicaSchemaDb extends _ReplicaInsertDb {
  _ReplicaSchemaDb(this.columns, {this.failRepair = false});

  final List<Map<String, dynamic>> columns;
  final bool failRepair;

  @override
  Future<List<Map<String, dynamic>>> rawQuery(String sql, [List<dynamic>? arguments]) async {
    if (sql.contains('INFORMATION_SCHEMA.COLUMNS')) return columns;
    return super.rawQuery(sql, arguments);
  }

  @override
  Future<void> execute(String sql, [List<dynamic>? arguments]) async {
    if (failRepair) throw StateError('Column repair failed');
    await super.execute(sql, arguments);
    final addedColumn = RegExp(r'ADD \[([^\]]+)\]').firstMatch(sql)?.group(1);
    if (addedColumn != null) columns.add({'COLUMN_NAME': addedColumn});
  }
}

class _MemoryCentralDb implements DatabaseProvider {
  _MemoryCentralDb({
    required this.tableOrders,
    required this.orderArticles,
    required this.restaurantSubTables,
    List<Map<String, dynamic>>? categoryTranslations,
    Map<String, List<Map<String, dynamic>>>? referenceRows,
  }) : categoryTranslations = categoryTranslations ?? [],
       referenceRows = referenceRows ?? {};

  final List<Map<String, dynamic>> tableOrders;
  final List<Map<String, dynamic>> orderArticles;
  final List<Map<String, dynamic>> restaurantSubTables;
  final List<Map<String, dynamic>> categoryTranslations;
  final Map<String, List<Map<String, dynamic>>> referenceRows;

  bool matchesReferenceKey(String table, Map<String, dynamic> row, String? where, List<dynamic>? arguments) {
    final column = switch (table) {
      'ArticleGroupModifierLanguage' => 'ArticleGroupModifierId',
      'ArticleModifierItemLanguage' => 'ArticleModifierItemId',
      'StorePrinterDescriptor' => 'SharedPrinterId',
      _ => throw StateError(table),
    };
    final hasLanguage = table.endsWith('Language');
    return where == '[$column] = ?${hasLanguage ? ' AND LOWER([Language]) = ?' : ''}' &&
        row[column] == arguments?.first &&
        (!hasLanguage || row['Language'].toString().toLowerCase() == arguments?[1]);
  }

  @override
  bool get isSqlServer => true;

  @override
  Future<void> init() async {}

  @override
  Future<List<Map<String, dynamic>>> query(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    final arg = whereArgs?.isEmpty == false ? whereArgs!.first : null;
    Iterable<Map<String, dynamic>> rows;
    if (table == 'TableOrder') {
      rows = tableOrders.where((row) {
        if (where == '[Table] = ?') return row['Table'] == arg;
        if (where == 'TableId = ?') return row['TableId'] == arg;
        if (where == 'SubTableId = ?') return row['SubTableId'] == arg;
        return false;
      });
    } else if (table == 'RestaurantSubTable') {
      rows = restaurantSubTables.where((row) {
        if (where == 'ParentTableId = ?') return row['ParentTableId'] == arg;
        return false;
      });
    } else {
      rows = const Iterable<Map<String, dynamic>>.empty();
    }
    return rows.map(Map<String, dynamic>.from).toList(growable: false);
  }

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    final arg = whereArgs?.isEmpty == false ? whereArgs!.first : null;
    if (referenceRows.containsKey(table)) {
      final rows = referenceRows[table]!;
      final before = rows.length;
      rows.removeWhere((row) => matchesReferenceKey(table, row, where, whereArgs));
      return before - rows.length;
    }
    if (table == 'ArticleCategoryLanguage' &&
        where == '[ArticleCategoryId] = ? AND LOWER([Language]) = ?') {
      final before = categoryTranslations.length;
      categoryTranslations.removeWhere((row) =>
          row['ArticleCategoryId'] == whereArgs?[0] &&
          row['Language'].toString().toLowerCase() == whereArgs?[1]);
      return before - categoryTranslations.length;
    }
    if (table == 'OrderArticle' && where == '[Order] = ?') {
      final before = orderArticles.length;
      orderArticles.removeWhere((row) => row['Order'] == arg);
      return before - orderArticles.length;
    }
    if (table == 'TableOrder' && where == 'ID = ?') {
      final before = tableOrders.length;
      tableOrders.removeWhere((row) => row['ID'] == arg);
      return before - tableOrders.length;
    }
    if (table == 'RestaurantSubTable' && where == 'ID = ?') {
      final before = restaurantSubTables.length;
      restaurantSubTables.removeWhere((row) => row['ID'] == arg);
      return before - restaurantSubTables.length;
    }
    return 0;
  }

  @override
  Future<void> dispose() async {}

  @override
  Future<void> execute(String sql, [List<dynamic>? arguments]) async {}

  @override
  Future<int> insert(String table, Map<String, dynamic> values) async {
    final target = switch (table) {
      'TableOrder' => tableOrders,
      'OrderArticle' => orderArticles,
      'RestaurantSubTable' => restaurantSubTables,
      _ => null,
    };
    if (target == null) return 0;
    final row = Map<String, dynamic>.from(values);
    row['ID'] ??= target.length + 1;
    target.add(row);
    return row['ID'] as int;
  }

  @override
  Future<List<Map<String, dynamic>>> rawQuery(
    String sql, [
    List<dynamic>? arguments,
  ]) async {
    final insertMatch = RegExp(
      r'INSERT INTO \[([^\]]+)\] \(([^)]+)\) VALUES',
      caseSensitive: false,
    ).firstMatch(sql);
    if (insertMatch == null) return const <Map<String, dynamic>>[];

    final table = insertMatch.group(1)!;
    final columns = insertMatch
        .group(2)!
        .split(',')
        .map((column) => column.trim().replaceAll('[', '').replaceAll(']', ''))
        .toList(growable: false);
    final row = <String, dynamic>{
      for (var index = 0; index < columns.length; index++)
        columns[index]: arguments![index],
    };
    await insert(table, row);
    return const <Map<String, dynamic>>[];
  }

  @override
  Future<int> update(
    String table,
    Map<String, dynamic> values, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    final rows = switch (table) {
      'TableOrder' => tableOrders,
      'OrderArticle' => orderArticles,
      'RestaurantSubTable' => restaurantSubTables,
      'ArticleCategoryLanguage' => categoryTranslations,
      _ => referenceRows[table] ?? <Map<String, dynamic>>[],
    };
    var updated = 0;
    for (final row in rows) {
      if (referenceRows.containsKey(table) && matchesReferenceKey(table, row, where, whereArgs)) {
        row.addAll(values);
        updated++;
      }
      if (table == 'ArticleCategoryLanguage' &&
          where == '[ArticleCategoryId] = ? AND LOWER([Language]) = ?' &&
          row['ArticleCategoryId'] == whereArgs?[0] &&
          row['Language'].toString().toLowerCase() == whereArgs?[1]) {
        row.addAll(values);
        updated++;
      }
      if (where == 'ID = ?' && row['ID'] == whereArgs?.first) {
        row.addAll(values);
        updated++;
      }
    }
    return updated;
  }

  @override
  Future<T> withTransaction<T>(Future<T> Function() action) => action();
}

void main() {
  test('authoritative refresh is restricted to the restaurant graph', () {
    expect(liveCaptureTables, [
      'RestaurantTable', 'RestaurantSubTable', 'TableOrder', 'OrderArticle',
    ]);
    for (final table in [
      'GlobalState', 'PaymentState', 'PaymentRequest', 'PaymentResult',
    ]) {
      expect(isCentralStoreStateData(table), isTrue);
      expect(liveCaptureTables.contains(table), isFalse);
      expect(kControlReplicaTables, contains(table));
    }
  });

  test('mixed-success batches broadcast only after staging and mirroring', () {
    final ack = buildDataSyncAckDecision(
      tableName: 'Sales',
      totalChanges: 2,
      acknowledgedChangeLogIds: [91],
      applied: 1,
      failed: 1,
      downstreamIntentRecorded: true,
    );
    expect(ack.success, isFalse);
    expect(ack.acknowledgedChangeLogIds, [91]);
    for (final table in ['Sales', 'Providers', 'PaymentResult']) {
      expect(
        shouldBroadcastDataSync(
          tableName: table,
          applied: ack.applied,
          downstreamIntentRecorded: true,
          terminalReplicasSynchronized: true,
        ),
        isTrue,
      );
    }
    for (final (applied, staged, mirrored) in [
      (0, true, true), (1, false, true), (1, true, false),
    ]) {
      expect(
        shouldBroadcastDataSync(
          tableName: 'Sales',
          applied: applied,
          downstreamIntentRecorded: staged,
          terminalReplicasSynchronized: mirrored,
        ),
        isFalse,
      );
    }
  });

  test('healthy incremental mirrors do not scan or reconcile whole tables', () async {
    await mirrorCentralReplicaChanges(
      changeCount: 1,
      applyChanges: () async => (1, 0),
      reconcile: () async => fail('Healthy mirror must not reconcile'),
    );
  });

  test('incomplete or failed incremental mirrors reconcile before success', () async {
    for (final result in [(0, 1), (0, 0), (1, 1)]) {
      var reconciled = false;
      await mirrorCentralReplicaChanges(
        changeCount: 1,
        applyChanges: () async => result,
        reconcile: () async { reconciled = true; },
      );
      expect(reconciled, isTrue);
    }
    var reconciled = false;
    await mirrorCentralReplicaChanges(
      changeCount: 1,
      applyChanges: () async => throw StateError('Incremental write failed'),
      reconcile: () async { reconciled = true; },
    );
    expect(reconciled, isTrue);
    await expectLater(
      mirrorCentralReplicaChanges(
        changeCount: 1,
        applyChanges: () async => (0, 1),
        reconcile: () async => throw StateError('Reconciliation failed'),
      ),
      throwsStateError,
    );
  });

  test('parent refreshes also reload and verify matching provider assignments', () {
    expect(controlReplicaRefreshTables(['Providers']), ['Providers', 'ArticleProviders']);
    expect(controlReplicaRefreshTables(['Articles']), ['Articles', 'ArticleProviders']);
    expect(
      controlReplicaRefreshTables(['ArticleProviders', 'Articles', 'Providers']),
      ['Articles', 'Providers', 'ArticleProviders'],
    );
    expect(controlReplicaRefreshTables(['ArticleProviders']), ['ArticleProviders']);
    expect(controlReplicaRefreshTables(['Sales']), ['Sales']);
    expect(controlReplicaRefreshTables([]), isEmpty);
  });

  test('bulk replica copy SQL intersects columns and escapes identifiers', () {
    expect(
      buildCentralReplicaBulkCopySql(
        sourceDatabaseName: 'source]db',
        tableName: 'Odd]Table',
        sourceColumns: ['ID', 'SourceName', 'Ignored'],
        targetColumns: ['id', 'sourcename'],
      ),
      'INSERT INTO [dbo].[Odd]]Table] ([id], [sourcename]) '
      'SELECT [ID], [SourceName] FROM [source]]db].[dbo].[Odd]]Table]',
    );
  });

  test('bulk replica copy SQL declines empty column intersections', () {
    expect(
      buildCentralReplicaBulkCopySql(
        sourceDatabaseName: 'source',
        tableName: 'Articles',
        sourceColumns: ['SourceOnly'],
        targetColumns: ['TargetOnly'],
      ),
      isNull,
    );
  });

  test('set-based replica copies skip redundant read-back verification', () async {
    await verifyCentralReplicaTables(
      sourceDb: _ReplicaChecksumDb([], failRead: true),
      targetDb: _ReplicaChecksumDb([], failRead: true),
      tableNames: ['Articles'],
      setBasedCopiedTables: {'Articles'},
    );
  });

  test('replica fallback tables still require verification', () async {
    await expectLater(
      verifyCentralReplicaTables(
        sourceDb: _ReplicaChecksumDb([{'ID': 1}]),
        targetDb: _ReplicaChecksumDb([]),
        tableNames: ['Articles'],
      ),
      throwsStateError,
    );
  });

  test('replica refresh reserves source and target through nested row transactions', () async {
    final source = _ReplicaChecksumDb([{'ID': 1}]);
    final target = _ReplicaChecksumDb([]);
    await withCentralReplicaRefresh<void>(
      sourceDb: source,
      targetDb: target,
      refresh: () async {
        expect(source.inTransaction, isTrue);
        expect(target.inTransaction, isTrue);
        await target.withTransaction(() async {
          expect(source.inTransaction, isTrue);
          expect(target.inTransaction, isTrue);
        });
      },
    );
    expect(source.inTransaction, isFalse);
    expect(target.inTransaction, isFalse);
  });

  test('replica refresh serializes competing refreshes of the same target', () async {
    final source = _ReplicaChecksumDb([{'ID': 1}]);
    final otherSource = _ReplicaChecksumDb([{'ID': 2}]);
    final target = _ReplicaChecksumDb([]);
    final firstStarted = Completer<void>();
    final finishFirst = Completer<void>();
    final events = <String>[];
    final first = withCentralReplicaRefresh<void>(
      sourceDb: source,
      targetDb: target,
      refresh: () async {
        events.add('first begin');
        firstStarted.complete();
        await finishFirst.future;
        events.add('first end');
      },
    );
    await firstStarted.future;
    final second = withCentralReplicaRefresh<void>(
      sourceDb: otherSource,
      targetDb: target,
      refresh: () async {
        events.add('second begin');
      },
    );
    await Future<void>.delayed(Duration.zero);
    expect(events, ['first begin']);
    finishFirst.complete();
    await Future.wait([first, second]);
    expect(events, ['first begin', 'first end', 'second begin']);
  });

  test('replica refresh waits for an active replica writer to finish identity cleanup', () async {
    final source = _ReplicaChecksumDb([{'ID': 1}]);
    final target = _ReplicaChecksumDb([]);
    final writeStarted = Completer<void>();
    final finishWrite = Completer<void>();
    var identityEnabled = false;
    var refreshStarted = false;
    final write = target.withTransaction(() async {
      identityEnabled = true;
      writeStarted.complete();
      await finishWrite.future;
      identityEnabled = false;
    });
    await writeStarted.future;
    final refresh = withCentralReplicaRefresh<void>(
      sourceDb: source,
      targetDb: target,
      refresh: () async {
        refreshStarted = true;
        expect(identityEnabled, isFalse);
      },
    );
    await Future<void>.delayed(Duration.zero);
    expect(refreshStarted, isFalse);
    finishWrite.complete();
    await Future.wait([write, refresh]);
    expect(refreshStarted, isTrue);
  });

  test('replica refresh rolls back target deletion on verification failure and releases reservations', () async {
    final source = _ReplicaChecksumDb([{'ID': 1, 'Name': 'Source'}]);
    final target = _ReplicaChecksumDb([{'ID': 99, 'Name': 'Previous replica'}]);
    await expectLater(
      withCentralReplicaRefresh<void>(
        sourceDb: source,
        targetDb: target,
        refresh: () async {
          target.rows
            ..clear()
            ..addAll(source.rows.map(Map<String, dynamic>.from));
          throw StateError('Verification failed');
        },
      ),
      throwsStateError,
    );
    expect(target.rows, [{'ID': 99, 'Name': 'Previous replica'}]);
    expect(source.rows, [{'ID': 1, 'Name': 'Source'}]);
    await withCentralReplicaRefresh<void>(
      sourceDb: source,
      targetDb: target,
      refresh: () async {
        target.rows
          ..clear()
          ..addAll(source.rows.map(Map<String, dynamic>.from));
      },
    );
    expect(target.rows, source.rows);
  });

  test('unchanged SQL replicas compare inside SQL without transferring table rows', () async {
    final source = _SqlReplicaComparisonDb('source]db');
    final target = _SqlReplicaComparisonDb('target-db');
    expect(await centralReplicaTablesMatch(
      sourceDb: source, targetDb: target, tableName: 'DiningArea',
    ), isTrue);
    final comparison = source.queries.last;
    expect(comparison, contains('[source]]db].[dbo].[DiningArea]'));
    expect(comparison, contains('[target-db].[dbo].[DiningArea]'));
    expect(comparison, contains('CONVERT(varbinary(max), CONVERT(nvarchar(max), [Name]))'));
    expect(comparison, contains('COUNT_BIG(*)'));
    expect('EXCEPT'.allMatches(comparison), hasLength(2));
  });

  test('SQL replica differences still require refresh', () async {
    expect(await centralReplicaTablesMatch(
      sourceDb: _SqlReplicaComparisonDb('source', matches: false),
      targetDb: _SqlReplicaComparisonDb('target'),
      tableName: 'DiningArea',
    ), isFalse);
  });

  test('incompatible SQL replica schemas retain canonical verification', () async {
    await expectLater(centralReplicaTablesMatch(
      sourceDb: _SqlReplicaComparisonDb('source'),
      targetDb: _SqlReplicaComparisonDb('target', type: 'varchar'),
      tableName: 'DiningArea',
    ), throwsStateError);
  });

  test('cross-server replicas retain canonical verification', () async {
    await expectLater(centralReplicaTablesMatch(
      sourceDb: _SqlReplicaComparisonDb('source'),
      targetDb: _SqlReplicaComparisonDb('target', serverName: 'remote'),
      tableName: 'DiningArea',
    ), throwsStateError);
  });

  test('offset-bearing SQL columns retain canonical verification', () async {
    await expectLater(centralReplicaTablesMatch(
      sourceDb: _SqlReplicaComparisonDb('source', type: 'datetimeoffset'),
      targetDb: _SqlReplicaComparisonDb('target', type: 'datetimeoffset'),
      tableName: 'DiningArea',
    ), throwsStateError);
  });

  test('replica checksums compare source columns regardless of physical layout and SQL scalar types', () async {
    final (source, target) = await computeCentralReplicaTableChecksums(
      sourceDb: _ReplicaChecksumDb([
        {'ID': '1', 'KitchenPrinterGroup': '1', 'GridRow': '0', 'SuppressKitchenPrint': '0'},
        {'ID': '2', 'KitchenPrinterGroup': '2', 'GridRow': '1', 'SuppressKitchenPrint': '1'},
      ]),
      targetDb: _ReplicaChecksumDb([
        {'ReplicaOnly': 'default', 'suppresskitchenprint': true, 'gridrow': 1, 'kitchenprintergroup': 2, 'id': 2},
        {'ReplicaOnly': 'default', 'suppresskitchenprint': false, 'gridrow': 0, 'kitchenprintergroup': 1, 'id': 1},
      ]),
      tableName: 'ArticleCategoryRestaurant',
    );
    expect(source, target);
    expect(source.$1, 2);
  });

  test('replica checksums still reject changed source values', () async {
    final (source, target) = await computeCentralReplicaTableChecksums(
      sourceDb: _ReplicaChecksumDb([{'ID': '1', 'KitchenPrinterGroup': '1'}]),
      targetDb: _ReplicaChecksumDb([{'ID': 1, 'KitchenPrinterGroup': 2}]),
      tableName: 'ArticleCategoryRestaurant',
    );
    expect(source.$1, target.$1);
    expect(source.$2, isNot(target.$2));
  });

  test('replica checksums reject missing source values and missing rows', () async {
    for (final targetRows in <List<Map<String, dynamic>>>[
      [{'ID': 1}],
      [],
    ]) {
      final (source, target) = await computeCentralReplicaTableChecksums(
        sourceDb: _ReplicaChecksumDb([{'ID': 1, 'KitchenPrinterGroup': 1}]),
        targetDb: _ReplicaChecksumDb(targetRows),
        tableName: 'ArticleCategoryRestaurant',
      );
      expect(source, isNot(target));
    }
  });

  test('replica checksums propagate read failures instead of treating them as empty tables', () async {
    await expectLater(
      computeCentralReplicaTableChecksums(
        sourceDb: _ReplicaChecksumDb([], failRead: true),
        targetDb: _ReplicaChecksumDb([]),
        tableName: 'ArticleCategoryRestaurant',
      ),
      throwsStateError,
    );
  });

  test('replica insert reserves one transaction for identity setup and every row', () async {
    final db = _ReplicaInsertDb();
    final inserted = await insertCentralReplicaRows(
      db: db,
      tableName: 'PriceListItem',
      rows: [
        {'ID': '101', 'Price': '1.0000', 'SourceOnly': 1},
        {'ID': '205', 'Price': '2.0000', 'SourceOnly': 2},
      ],
      validColumns: ['ID', 'Price'],
    );
    expect(inserted, 2);
    expect(db.insertArguments, [['101', '1.0000'], ['205', '2.0000']]);
    expect(db.statements.first, 'BEGIN');
    expect(db.statements[2], 'SET IDENTITY_INSERT [PriceListItem] ON');
    expect(db.statements[db.statements.length - 2], 'SET IDENTITY_INSERT [PriceListItem] OFF');
    expect(db.statements.last, 'COMMIT');
  });

  test('PriceList replica repairs migrated columns before copy and is idempotent', () async {
    final source = _ReplicaSchemaDb([
      {'COLUMN_NAME': 'ID', 'DATA_TYPE': 'int'},
      {'COLUMN_NAME': 'DiningArea', 'DATA_TYPE': 'int'},
      {'COLUMN_NAME': 'SyncId', 'DATA_TYPE': 'uniqueidentifier'},
      {'COLUMN_NAME': 'NormalizedName', 'DATA_TYPE': 'nvarchar', 'CHARACTER_MAXIMUM_LENGTH': '100'},
    ]);
    final target = _ReplicaSchemaDb([{'COLUMN_NAME': 'id'}]);
    final columns = await target.withTransaction(() => ensureCentralReplicaTableColumns(
      sourceDb: source,
      targetDb: target,
      tableName: 'PriceList',
    ));
    expect(columns, ['id', 'DiningArea', 'SyncId', 'NormalizedName']);
    expect(target.statements.where((sql) => sql.contains('ALTER TABLE')), hasLength(3));
    expect(target.statements.join('\n'), contains('ADD [DiningArea] [int] NULL;'));
    expect(target.statements.join('\n'), contains('ADD [SyncId] [uniqueidentifier] NULL;'));
    expect(target.statements.join('\n'), contains('ADD [NormalizedName] [nvarchar](100) NULL;'));
    await insertCentralReplicaRows(
      db: target,
      tableName: 'PriceList',
      rows: [{'ID': 1, 'DiningArea': null, 'SyncId': 'retained-guid', 'NormalizedName': 'standard'}],
      validColumns: columns,
    );
    expect(target.insertArguments, [[1, null, 'retained-guid', 'standard']]);
    await target.withTransaction(() => ensureCentralReplicaTableColumns(
      sourceDb: source,
      targetDb: target,
      tableName: 'PriceList',
    ));
    expect(target.statements.where((sql) => sql.contains('ALTER TABLE')), hasLength(3));
    final sourceRows = _ReplicaChecksumDb([{'ID': 1, 'DiningArea': null, 'SyncId': 'retained-guid', 'NormalizedName': 'standard'}]);
    final targetRows = _ReplicaChecksumDb([{'id': 1, 'DiningArea': null, 'SyncId': 'retained-guid', 'NormalizedName': 'standard'}]);
    final checksums = await computeCentralReplicaTableChecksums(
      sourceDb: sourceRows,
      targetDb: targetRows,
      tableName: 'PriceList',
    );
    expect(checksums.$1, checksums.$2);
  });

  test('PriceList replica schema repair failure aborts rather than dropping columns', () async {
    final source = _ReplicaSchemaDb([{'COLUMN_NAME': 'SyncId', 'DATA_TYPE': 'uniqueidentifier'}]);
    final target = _ReplicaSchemaDb([{'COLUMN_NAME': 'ID'}], failRepair: true);
    await expectLater(
      target.withTransaction(() => ensureCentralReplicaTableColumns(
        sourceDb: source,
        targetDb: target,
        tableName: 'PriceList',
      )),
      throwsStateError,
    );
    expect(target.statements.last, 'ROLLBACK');
    expect(target.insertArguments, isEmpty);
  });

  test('PriceList replica insert preserves fields with different column casing', () async {
    final db = _ReplicaInsertDb();
    final inserted = await insertCentralReplicaRows(
      db: db,
      tableName: 'PriceList',
      rows: [
        {'id': 1, 'name': 'Standard', 'isactive': true, 'createdat': null},
      ],
      validColumns: ['ID', 'Name', 'IsActive', 'CreatedAt'],
    );
    expect(inserted, 1);
    expect(db.insertArguments, [[1, 'Standard', true, null]]);
    expect(db.statements, contains(
      'INSERT INTO [PriceList] ([ID], [Name], [IsActive], [CreatedAt]) '
      'VALUES (?, ?, ?, ?)',
    ));
  });

  test('replica insert does not toggle identity on non-identity tables', () async {
    final db = _ReplicaInsertDb(hasIdentity: false);
    expect(await insertCentralReplicaRows(
      db: db,
      tableName: 'ArticleCategoryLanguage',
      rows: [{'ArticleCategoryId': 7, 'Language': 'es'}],
    ), 1);
    expect(db.statements.where((sql) => sql.startsWith('SET IDENTITY_INSERT')), isEmpty);
    expect(db.statements.last, 'COMMIT');
  });

  test('replica insert reports identity setup failure without attempting a row', () async {
    final db = _ReplicaInsertDb(failEnable: true);
    await expectLater(
      insertCentralReplicaRows(
        db: db, tableName: 'PriceListItem', rows: [{'ID': 1}],
      ),
      throwsA(isA<StateError>().having(
        (error) => error.message, 'message', contains('Failed enabling IDENTITY_INSERT for PriceListItem'),
      )),
    );
    expect(db.insertArguments, isEmpty);
    expect(db.statements.where((sql) => sql.startsWith('INSERT')), isEmpty);
    expect(db.statements.last, 'ROLLBACK');
  });

  test('replica insert cleans up identity before rolling back a failed row', () async {
    final db = _ReplicaInsertDb(failInsert: true);
    await expectLater(
      insertCentralReplicaRows(
        db: db, tableName: 'PriceListItem', rows: [{'ID': 1}],
      ),
      throwsA(isA<StateError>().having(
        (error) => error.message, 'message', contains('Failed inserting replica row for PriceListItem'),
      )),
    );
    expect(db.statements[db.statements.length - 2], 'SET IDENTITY_INSERT [PriceListItem] OFF');
    expect(db.statements.last, 'ROLLBACK');
    expect(db.inTransaction, isFalse);
  });

  test('Control authentication initializes an empty replica from its selected store', () async {
    final storeTables = <String, List<Map<String, dynamic>>>{
      'DiningArea': [
        for (var index = 1; index <= 5; index++) {'ID': index, 'Name': 'Area $index'},
      ],
      'TableLayout': [{'ID': 1, 'Name': 'Main'}],
      'Menu': [{'ID': 1, 'Name': 'Lunch'}],
      'MenuItem': [{'ID': 82}, {'ID': 83}],
      'RestaurantTable': [{'ID': 1}],
    };
    final replicaTables = <String, List<Map<String, dynamic>>>{};
    final handler = createControlReplicaAuthenticationHandler(
      synchronizeReplica: ({required controlTermId, required sourceStoreId, required tables}) async {
        expect(controlTermId, 'T-888');
        expect(sourceStoreId, 'S1');
        expect(tables, orderedEquals(kControlReplicaTables));
        await Future<void>.value();
        for (final table in tables) {
          replicaTables[table] = (storeTables[table] ?? [])
              .map(Map<String, dynamic>.from).toList();
        }
      },
    );

    await handler('T-888', storeId: 'S1', keyType: 'aplicacion_control');

    expect(replicaTables.keys, unorderedEquals(kControlReplicaTables));
    for (final entry in storeTables.entries) {
      expect(replicaTables[entry.key], entry.value);
    }
    expect(replicaTables['DiningArea'], hasLength(5));
  });

  test('replica bootstrap skips store terminals and missing store selection', () async {
    final handler = createControlReplicaAuthenticationHandler(
      synchronizeReplica: ({required controlTermId, required sourceStoreId, required tables}) async {
        fail('Unexpected replica initialization for $controlTermId/$sourceStoreId');
      },
    );
    await handler('T-001', storeId: 'S1', keyType: 'servidor_tienda');
    await handler('T-888', keyType: 'aplicacion_control');
    await handler('T-888', storeId: '', keyType: 'aplicacion_control');
  });

  test('Control authentication propagates replica bootstrap failure', () async {
    final failure = StateError('Replica verification failed');
    final handler = createControlReplicaAuthenticationHandler(
      synchronizeReplica: ({required controlTermId, required sourceStoreId, required tables}) async {
        throw failure;
      },
    );
    await expectLater(
      handler('T-888', storeId: 'S1', keyType: 'aplicacion_control'),
      throwsA(same(failure)),
    );
  });

  for (final entry in {
    'ArticleGroupModifierLanguage': 'ArticleGroupModifierId',
    'ArticleModifierItemLanguage': 'ArticleModifierItemId',
    'StorePrinterDescriptor': 'SharedPrinterId',
  }.entries) {
    test('new non-ID reference tables update/delete by their full key: ${entry.key}', () async {
      final hasLanguage = entry.key.endsWith('Language');
      final key = hasLanguage ? 7 : '11111111-1111-1111-1111-111111111111';
      final otherKey = hasLanguage ? 8 : '22222222-2222-2222-2222-222222222222';
      final rows = <Map<String, dynamic>>[
        {entry.value: key, if (hasLanguage) 'Language': 'es', 'Description': 'Old'},
        if (hasLanguage) {entry.value: key, 'Language': 'en', 'Description': 'English'},
        {entry.value: otherKey, if (hasLanguage) 'Language': 'es', 'Description': 'Other'},
      ];
      final db = _MemoryCentralDb(
        tableOrders: [], orderArticles: [], restaurantSubTables: [],
        referenceRows: {entry.key: rows},
      );
      final values = {entry.value: key, if (hasLanguage) 'Language': 'ES', 'Description': 'New'};
      expect(await updateCentralSyncRow(db: db, tableName: entry.key, recordId: 999, values: values), 1);
      expect(rows.first['Description'], 'New');
      expect(rows.last['Description'], 'Other');
      expect(await deleteCentralSyncRow(db: db, tableName: entry.key, recordId: 999, values: values), 1);
      expect(rows.map((row) => row['Description']), hasLanguage ? ['English', 'Other'] : ['Other']);
      await expectLater(
        updateCentralSyncRow(db: db, tableName: entry.key, recordId: 999, values: {'Description': 'Missing key'}),
        throwsStateError,
      );
    });
  }

  test('category translation updates use the complete composite key', () async {
    final db = _MemoryCentralDb(
      tableOrders: [],
      orderArticles: [],
      restaurantSubTables: [],
      categoryTranslations: [
        {'ArticleCategoryId': 7, 'Language': 'es', 'Description': 'Old'},
        {'ArticleCategoryId': 7, 'Language': 'en', 'Description': 'English'},
        {'ArticleCategoryId': 8, 'Language': 'es', 'Description': 'Other'},
      ],
    );
    expect(
      await updateCentralSyncRow(
        db: db,
        tableName: 'ArticleCategoryLanguage',
        recordId: 7,
        values: {'ArticleCategoryId': 7, 'Language': 'ES', 'Description': 'New'},
      ),
      1,
    );
    expect(db.categoryTranslations.map((row) => row['Description']), ['New', 'English', 'Other']);
  });

  test('category translation updates reject incomplete composite keys', () async {
    final db = _MemoryCentralDb(tableOrders: [], orderArticles: [], restaurantSubTables: []);
    await expectLater(
      updateCentralSyncRow(
        db: db,
        tableName: 'ArticleCategoryLanguage',
        recordId: 7,
        values: {'ArticleCategoryId': 7, 'Description': 'Missing language'},
      ),
      throwsStateError,
    );
  });

  test('category translation deletes preserve other languages and categories', () async {
    final db = _MemoryCentralDb(
      tableOrders: [],
      orderArticles: [],
      restaurantSubTables: [],
      categoryTranslations: [
        {'ArticleCategoryId': 7, 'Language': 'es', 'Description': 'Spanish'},
        {'ArticleCategoryId': 7, 'Language': 'en', 'Description': 'English'},
        {'ArticleCategoryId': 8, 'Language': 'es', 'Description': 'Other'},
      ],
    );
    expect(
      await deleteCentralSyncRow(
        db: db,
        tableName: 'ArticleCategoryLanguage',
        recordId: 7,
        values: {'ArticleCategoryId': 7, 'Language': 'ES'},
      ),
      1,
    );
    expect(db.categoryTranslations.map((row) => row['Description']), ['English', 'Other']);
  });

  test(
    'snapshot attribution is authenticated and preserves ordering fields',
    () {
      final normalized = bindAuthenticatedTableSnapshot(
        data: {
          '_deviceId': 'claimed-terminal',
          'sourceSTOREId': 'store-a',
          'fromTermId': 'original-terminal',
          'snapshotVersion': 5,
          'snapshotClock': 100,
          'sourceRuntimeId': 'runtime-a',
          'changeNo': 90,
          'ordersIntent': 'clear',
        },
        deviceId: 'store-server',
        boundStoreId: 'store-a',
        keyType: 'servidor_tienda',
      );
      expect(normalized['_deviceId'], 'store-server');
      expect(normalized['_boundStoreId'], 'store-a');
      expect(normalized['fromTermId'], 'original-terminal');
      expect(normalized['snapshotVersion'], 5);
      expect(normalized['snapshotClock'], 100);
      expect(normalized['sourceRuntimeId'], 'runtime-a');
      expect(normalized['changeNo'], 90);
      expect(normalized['ordersIntent'], 'clear');
      for (final keyType in ['aplicacion_control', 'servidor_tienda']) {
        expect(
          () => bindAuthenticatedTableSnapshot(
            data: {'sourceSTOREId': 'other-store'},
            deviceId: 'store-server',
            boundStoreId: 'store-a',
            keyType: keyType,
          ),
          throwsStateError,
        );
      }
    },
  );

  test(
    'missing live-state updates fail instead of acknowledging a missing row',
    () async {
      final db = _MemoryCentralDb(
        tableOrders: [],
        orderArticles: [
          {'ID': 100, 'Order': 10, 'Quantity': -2},
        ],
        restaurantSubTables: [],
      );
      await expectLater(
        updateCentralSyncRow(
          db: db,
          tableName: 'OrderArticle',
          recordId: 101,
          values: {'Quantity': 3, 'KitchenTicketPrinted': 0},
        ),
        throwsStateError,
      );
      expect(db.orderArticles.single['Quantity'], -2);
      expect(
        await updateCentralSyncRow(
          db: db,
          tableName: 'OrderArticle',
          recordId: 100,
          values: {'KitchenTicketPrinted': 1},
        ),
        1,
      );
      expect(db.orderArticles.single['Quantity'], -2);
      expect(db.orderArticles.single['KitchenTicketPrinted'], 1);
    },
  );

  test(
    'snapshot wire roundtrip preserves nested rows and ordering metadata',
    () {
      final message = <String, dynamic>{
        'type': 'table_state_changed',
        'tableId': 1,
        'sourceSTOREId': '0001',
        'fromTermId': '001',
        'ordersIntent': 'unchanged',
        'snapshotVersion': 9,
        'snapshotClock': 123456789,
        'sourceRuntimeId': 'runtime-a',
        'changeNo': 82,
        'tableState': {
          'Orders': [
            {
              'ID': 10,
              'KitchenTicketPrinted': true,
              'OrderArticles': [
                {
                  'ID': 100,
                  'Quantity': -2,
                  'MenuDetailsJson': '{"PlateStatuses":{"7":3}}',
                  'KitchenTicketPrinted': true,
                  'KitchenTicketPrintedQuantity': 2,
                },
              ],
            },
          ],
          'Subtables': [],
        },
      };
      final decoded = WireSerializer.decode(WireSerializer.encode(message));
      expect(decoded['eventType'], 'table_state_changed');
      expect(decoded['data'], message);
    },
  );

  test(
    'annulled and re-added snapshot rows retain separate IDs and statuses',
    () async {
      final db = _MemoryCentralDb(
        tableOrders: [],
        orderArticles: [],
        restaurantSubTables: [],
      );
      for (final quantity in [1, 3]) {
        await persistCentralAuthoritativeTableSnapshotChildren(
          db: db,
          tableId: 1,
          ordersIntent: 'replace',
          tableState: {
            'Orders': [
              {
                'ID': 10,
                'KitchenTicketPrinted': true,
                'OrderArticles': [
                  {
                    'ID': 100,
                    'ItemNo': 42,
                    'Quantity': -2,
                    'IsMenu': true,
                    'MenuDetailsJson': '{"PlateStatuses":{"7":3}}',
                    'MenuItem': 7,
                    'TaxRate': 0.21,
                    'TaxTypeId': 'VAT-21',
                    'OrderGroupStatus': 3,
                    'KitchenTicketPrinted': true,
                    'KitchenTicketPrintedQuantity': 2,
                  },
                  {
                    'ID': 101,
                    'ItemNo': 42,
                    'Quantity': quantity,
                    'KitchenTicketPrinted': false,
                    'KitchenTicketPrintedQuantity': 0,
                  },
                ],
              },
            ],
            'Subtables': [],
          },
        );
        expect(db.tableOrders.single['KitchenTicketPrinted'], 1);
        expect(db.orderArticles.map((row) => row['ID']), [100, 101]);
        expect(db.orderArticles.first['Quantity'], -2);
        expect(
          db.orderArticles.first['MenuDetailsJson'],
          '{"PlateStatuses":{"7":3}}',
        );
        expect(db.orderArticles.first['MenuItem'], 7);
        expect(db.orderArticles.first['TaxRate'], 0.21);
        expect(db.orderArticles.first['TaxTypeId'], 'VAT-21');
        expect(db.orderArticles.first['OrderGroupStatus'], 3);
        expect(db.orderArticles.first['KitchenTicketPrintedQuantity'], 2);
        expect(db.orderArticles.last['Quantity'], quantity);
        expect(db.orderArticles.last['KitchenTicketPrinted'], 0);
        expect(db.orderArticles.last['KitchenTicketPrintedQuantity'], 0);
      }
    },
  );

  test(
    'snapshot rejects duplicate row IDs before deleting retained rows',
    () async {
      final db = _MemoryCentralDb(
        tableOrders: [
          {'ID': 10, 'Table': 1},
        ],
        orderArticles: [
          {'ID': 100, 'Order': 10, 'Quantity': -1},
        ],
        restaurantSubTables: [],
      );
      await expectLater(
        persistCentralAuthoritativeTableSnapshotChildren(
          db: db,
          tableId: 1,
          ordersIntent: 'replace',
          tableState: {
            'Orders': [
              {
                'ID': 10,
                'OrderArticles': [
                  {'ID': 100, 'Quantity': -1},
                  {'ID': 100, 'Quantity': 1},
                ],
              },
            ],
          },
        ),
        throwsArgumentError,
      );
      expect(db.orderArticles.single['Quantity'], -1);
    },
  );

  test('canonical checksum normalizes SQL Server scalar representations', () {
    final sqliteChecksum = TableConsistencyChecksumCalculator.computeFromRows([
      {
        'ID': 1,
        'Rate': 0.21,
        'IsActive': true,
        'UpdatedAt': '2026-05-25 10:11:12',
      },
    ]);

    final sqlServerChecksum =
        TableConsistencyChecksumCalculator.computeFromRows([
          {
            'ID': '1',
            'Rate': '.2100',
            'IsActive': 'true',
            'UpdatedAt': '2026-05-25T10:11:12.000000',
          },
        ]);

    expect(sqlServerChecksum.rowCount, sqliteChecksum.rowCount);
    expect(sqlServerChecksum.checksum, sqliteChecksum.checksum);
  });

  test('canonical checksum normalizes row column casing', () {
    final sqliteChecksum = TableConsistencyChecksumCalculator.computeFromRows([
      {'id': 1, 'type': 'Anulación ticket', 'description': null},
    ]);

    final sqlServerChecksum =
        TableConsistencyChecksumCalculator.computeFromRows([
          {'ID': '1', 'Type': 'Anulación ticket'},
        ]);

    expect(sqlServerChecksum.rowCount, sqliteChecksum.rowCount);
    expect(sqlServerChecksum.checksum, sqliteChecksum.checksum);
  });

  test('canonical checksum treats null map columns as absent', () {
    final sqliteChecksum = TableConsistencyChecksumCalculator.computeFromRows([
      {
        'ID': 1,
        'Type': 'Anulación ticket',
        'Description': null,
        'IsActive': null,
      },
    ]);

    final sqlServerChecksum =
        TableConsistencyChecksumCalculator.computeFromRows([
          {'ID': '1', 'Type': 'Anulación ticket'},
        ]);

    expect(sqlServerChecksum.rowCount, sqliteChecksum.rowCount);
    expect(sqlServerChecksum.checksum, sqliteChecksum.checksum);
  });

  test('canonical checksum treats missing default columns as null/default', () {
    final missingColumnChecksum =
        TableConsistencyChecksumCalculator.computeFromRows(
          [
            {'ID': 1, 'Description': 'Bebidas y comidas'},
          ],
          includedColumns: {'ID', 'Description', 'IsEditable'},
          nullEquivalentDefaults: {'IsEditable': 1},
        );

    final nullColumnChecksum =
        TableConsistencyChecksumCalculator.computeFromRows(
          [
            {'ID': 1, 'Description': 'Bebidas y comidas', 'IsEditable': null},
          ],
          includedColumns: {'ID', 'Description', 'IsEditable'},
          nullEquivalentDefaults: {'IsEditable': 1},
        );

    final defaultColumnChecksum =
        TableConsistencyChecksumCalculator.computeFromRows(
          [
            {'ID': 1, 'Description': 'Bebidas y comidas', 'IsEditable': 1},
          ],
          includedColumns: {'ID', 'Description', 'IsEditable'},
          nullEquivalentDefaults: {'IsEditable': 1},
        );

    expect(missingColumnChecksum.checksum, nullColumnChecksum.checksum);
    expect(missingColumnChecksum.checksum, defaultColumnChecksum.checksum);
  });

  test(
    'canonical checksum normalizes DateTime objects and timestamp strings',
    () {
      final sqlServerChecksum =
          TableConsistencyChecksumCalculator.computeFromRows([
            {'ID': 1, 'CreatedAt': DateTime(2026, 6, 19, 14, 56, 3, 123, 456)},
          ]);

      final sqliteChecksum = TableConsistencyChecksumCalculator.computeFromRows(
        [
          {'ID': '1', 'CreatedAt': '2026-06-19T14:56:03.123456'},
        ],
      );

      expect(sqlServerChecksum.rowCount, sqliteChecksum.rowCount);
      expect(sqlServerChecksum.checksum, sqliteChecksum.checksum);
    },
  );

  test('canonical checksum repairs common SQL Server mojibake text', () {
    final unicodeChecksum = TableConsistencyChecksumCalculator.computeFromRows([
      {'ID': 1, 'Type': 'Anulación artículo'},
    ]);

    final mojibakeChecksum = TableConsistencyChecksumCalculator.computeFromRows(
      [
        {'ID': '1', 'Type': 'AnulaciÃ³n artÃ­culo'},
      ],
    );

    expect(mojibakeChecksum.rowCount, unicodeChecksum.rowCount);
    expect(mojibakeChecksum.checksum, unicodeChecksum.checksum);
  });

  test('canonical checksum honors projection, ignores, and null defaults', () {
    final localChecksum = TableConsistencyChecksumCalculator.computeFromRows(
      [
        {
          'ID': 1,
          'Description': 'Mesa',
          'ModifiedSince': '2026-05-25T12:34:32.817',
          'Inactive': 0,
          'LocalOnly': 'client',
        },
      ],
      includedColumns: {'ID', 'Description', 'ModifiedSince', 'Inactive'},
      ignoredColumns: {'ModifiedSince'},
      nullEquivalentDefaults: {'Inactive': 0},
    );

    final centralChecksum = TableConsistencyChecksumCalculator.computeFromRows(
      [
        {
          'ID': '1',
          'Description': 'Mesa',
          'ModifiedSince': '2026-05-25T12:30:00.000',
          'Inactive': null,
          'ServerOnly': 'central',
        },
      ],
      includedColumns: {'ID', 'Description', 'ModifiedSince', 'Inactive'},
      ignoredColumns: {'ModifiedSince'},
      nullEquivalentDefaults: {'Inactive': 0},
    );

    expect(centralChecksum.rowCount, localChecksum.rowCount);
    expect(centralChecksum.checksum, localChecksum.checksum);
  });

  test('RestaurantSubTable is included in Central store state mirrors', () {
    expect(kTier3OperativeTables, contains('RestaurantSubTable'));
    expect(kCentralStoreStateTables, contains('RestaurantSubTable'));
    expect(kFullDatabaseSyncOrder, contains('RestaurantSubTable'));
    expect(kControlReplicaTables, contains('RestaurantSubTable'));
  });

  test(
    'available RestaurantTable clears stale direct and subtable orders',
    () async {
      final db = _MemoryCentralDb(
        tableOrders: [
          {'ID': 10, 'Table': 1, 'SubTableId': null},
          {'ID': 11, 'TableId': 1, 'SubTableId': null},
          {'ID': 12, 'Table': 1, 'SubTableId': 100},
          {'ID': 20, 'Table': 2, 'SubTableId': null},
          {'ID': 21, 'Table': 2, 'SubTableId': 200},
        ],
        orderArticles: [
          {'ID': 1000, 'Order': 10},
          {'ID': 1001, 'Order': 10},
          {'ID': 1100, 'Order': 11},
          {'ID': 1200, 'Order': 12},
          {'ID': 2000, 'Order': 20},
          {'ID': 2100, 'Order': 21},
        ],
        restaurantSubTables: [
          {'ID': 100, 'ParentTableId': 1},
          {'ID': 200, 'ParentTableId': 2},
        ],
      );

      final result =
          await clearCentralSnapshotOwnedOrdersForAvailableRestaurantTable(
            db: db,
            tableName: 'RestaurantTable',
            tableId: 1,
            row: const {'Status': 0},
          );

      expect(result.deletedOrders, 3);
      expect(result.deletedArticles, 4);
      expect(db.tableOrders.map((row) => row['ID']), [20, 21]);
      expect(db.orderArticles.map((row) => row['Order']), [20, 21]);
    },
  );

  test(
    'authoritative table snapshot replaces orders and order articles',
    () async {
      final db = _MemoryCentralDb(
        tableOrders: [
          {'ID': 10, 'Table': 1, 'SubTableId': null},
        ],
        orderArticles: [
          {'ID': 1000, 'Order': 10, 'ArticleName': 'Stale article'},
        ],
        restaurantSubTables: const [],
      );

      await persistCentralAuthoritativeTableSnapshotChildren(
        db: db,
        tableId: 1,
        ordersIntent: 'replace',
        tableState: const {
          'Orders': [
            {
              'ID': 20,
              'OrderNumber': 'M-20',
              'Status': 'confirmed',
              'Priority': 'normal',
              'OrderDate': '2026-05-25T10:00:00',
              'TotalAmount': 12.5,
              'TaxAmount': 2.5,
              'DiscountAmount': 0.0,
              'OrderArticles': [
                {
                  'ID': 2000,
                  'ArticleName': 'Coffee',
                  'DisplayName': 'Coffee',
                  'Quantity': 1,
                  'UnitPrice': 12.5,
                  'TaxAmount': 2.5,
                  'ItemNo': 42,
                  'IsMenu': false,
                },
              ],
            },
          ],
          'Subtables': [],
        },
      );

      expect(db.tableOrders, hasLength(1));
      expect(db.tableOrders.single['ID'], 20);
      expect(db.tableOrders.single['Table'], 1);
      expect(db.orderArticles, hasLength(1));
      expect(db.orderArticles.single['ID'], 2000);
      expect(db.orderArticles.single['Order'], 20);
      expect(db.orderArticles.single['ArticleName'], 'Coffee');
    },
  );

  test(
    'authoritative table snapshot replaces subtable orders and articles',
    () async {
      final db = _MemoryCentralDb(
        tableOrders: [
          {'ID': 10, 'Table': 1, 'SubTableId': 100},
        ],
        orderArticles: [
          {'ID': 1000, 'Order': 10},
        ],
        restaurantSubTables: [
          {'ID': 100, 'ParentTableId': 1, 'SubtableNumber': 1},
        ],
      );

      await persistCentralAuthoritativeTableSnapshotChildren(
        db: db,
        tableId: 1,
        ordersIntent: 'replace',
        tableState: const {
          'Orders': [],
          'Subtables': [
            {
              'ID': 200,
              'TableNumber': 1001,
              'TableName': 'Table 1 - 1',
              'Status': 'Occupied',
              'SubtableNumber': 1,
              'CurrentOrderId': 30,
              'PaymentStatus': 'partial',
              'OccupiedSince': '2026-05-25T10:00:00',
              'Orders': [
                {
                  'ID': 30,
                  'OrderNumber': 'S-30',
                  'Status': 'InProgress',
                  'Priority': 'High',
                  'OrderArticles': [
                    {
                      'ID': 3000,
                      'ArticleName': 'Tea',
                      'Quantity': 2,
                      'UnitPrice': 2.0,
                      'ItemNo': 43,
                    },
                  ],
                },
              ],
            },
          ],
        },
      );

      expect(db.restaurantSubTables.single['ID'], 200);
      expect(db.restaurantSubTables.single['CurrentOrderId'], 30);
      expect(db.restaurantSubTables.single['PaymentStatus'], 1);
      expect(db.restaurantSubTables.single['OccupiedSince'],
          '2026-05-25T10:00:00');
      expect(db.tableOrders.single['ID'], 30);
      expect(db.tableOrders.single['SubTableId'], 200);
      expect(db.tableOrders.single['Status'], 2);
      expect(db.orderArticles.single['ID'], 3000);
      expect(db.orderArticles.single['Order'], 30);
    },
  );

  test(
    'snapshot child intents preserve unchanged rows and clear orders',
    () async {
      final db = _MemoryCentralDb(
        tableOrders: [
          {'ID': 10, 'Table': 1, 'SubTableId': 100},
        ],
        orderArticles: [
          {'ID': 1000, 'Order': 10},
        ],
        restaurantSubTables: [
          {'ID': 100, 'ParentTableId': 1},
        ],
      );

      await persistCentralAuthoritativeTableSnapshotChildren(
        db: db,
        tableId: 1,
        ordersIntent: 'unchanged',
        tableState: const {'Orders': [], 'Subtables': []},
      );
      expect(db.tableOrders.single['ID'], 10);
      expect(db.orderArticles.single['ID'], 1000);

      await persistCentralAuthoritativeTableSnapshotChildren(
        db: db,
        tableId: 1,
        ordersIntent: 'clear',
        tableState: const {'Orders': [], 'Subtables': []},
      );
      expect(db.tableOrders, isEmpty);
      expect(db.orderArticles, isEmpty);
      expect(db.restaurantSubTables.single['ID'], 100);
    },
  );

  test('restore status events preserve request correlation on the wire', () {
    for (final message in [
      {
        'type': 'restore_progress',
        'requestId': 'restore-1',
        'stage': 'source_ready',
        'message': 'Restore source ready',
      },
      {
        'type': 'restore_error',
        'requestId': 'restore-1',
        'error': 'Restore source unavailable',
      },
    ]) {
      final decoded = WireSerializer.decode(WireSerializer.encode(message));

      expect(decoded['type'], 'SystemEvent');
      expect(decoded['eventType'], message['type']);
      final data = decoded['data'] as Map<String, dynamic>;
      expect(data['requestId'], 'restore-1');
    }
  });

  test('occupied RestaurantTable does not clear Central orders', () async {
    final db = _MemoryCentralDb(
      tableOrders: [
        {'ID': 10, 'Table': 1},
      ],
      orderArticles: [
        {'ID': 1000, 'Order': 10},
      ],
      restaurantSubTables: const [],
    );

    final result =
        await clearCentralSnapshotOwnedOrdersForAvailableRestaurantTable(
          db: db,
          tableName: 'RestaurantTable',
          tableId: 1,
          row: const {'Status': 1},
        );

    expect(result.deletedAny, isFalse);
    expect(db.tableOrders.map((row) => row['ID']), [10]);
    expect(db.orderArticles.map((row) => row['Order']), [10]);
  });

  test('data_sync protobuf path preserves reference fanout metadata', () {
    final decoded = WireSerializer.decode(
      WireSerializer.encode({
        'type': 'data_sync',
        'requestId': 'req-1',
        'tableName': 'Article',
        'sourceTERMId': 'TERM-1',
        'sourceSTOREId': 'store-a',
        'referenceFanoutScope': 'selected_stores',
        'targetSTOREIds': ['store-b', 'store-c'],
        'changes': [
          {
            'changeLogId': 10,
            'recordId': 20,
            'changeType': 2,
            'changeData': '{"ID":20,"Description":"Coffee"}',
          },
        ],
      }),
    );

    expect(decoded['type'], 'SystemEvent');
    expect(decoded['eventType'], 'data_sync');
    final data = decoded['data'] as Map<String, dynamic>;
    expect(data['referenceFanoutScope'], 'selected_stores');
    expect(data['targetSTOREIds'], ['store-b', 'store-c']);
    expect(data['sourceSTOREId'], 'store-a');
    expect(data['changes'], isA<List<dynamic>>());
  });

  test(
    'Articles use reference data_sync while legacy notification still decodes',
    () {
      expect(isReferenceData('Articles'), isTrue);
      expect(shouldSyncToCentral('Articles'), isTrue);

      final decoded = WireSerializer.decode(
        WireSerializer.encode({
          'type': 'article_changed',
          'articleId': 42,
          'changeType': 'updated',
          'articleData': {'Description': 'Coffee'},
        }),
      );
      expect(decoded['type'], 'article_changed');
    },
  );

  test('data_sync store scope is fixed by the authenticated selection', () {
    final accepted = resolveDataSyncStoreScope(
      deviceId: 'CTRL-1',
      boundStoreId: 'store-a',
      claimedStoreId: 'store-a',
    );
    expect(accepted.isAccepted, isTrue);
    expect(accepted.storeId, 'store-a');

    final spoofed = resolveDataSyncStoreScope(
      deviceId: 'CTRL-1',
      boundStoreId: 'store-a',
      claimedStoreId: 'store-b',
    );
    expect(spoofed.isAccepted, isFalse);
    expect(spoofed.error, contains('store-a'));

    final unbound = resolveDataSyncStoreScope(
      deviceId: 'TPV-1',
      boundStoreId: null,
      claimedStoreId: 'store-a',
    );
    expect(unbound.isAccepted, isFalse);
  });

  test('reference fanout excludes its source and honors selected stores', () {
    expect(
      selectReferenceFanoutStoreKeys(
        availableStoreKeys: const ['store-c', 'store-a', 'store-b', 'store-a'],
        sourceStoreKey: 'store-a',
      ),
      ['store-b', 'store-c'],
    );
    expect(
      selectReferenceFanoutStoreKeys(
        availableStoreKeys: const ['store-a', 'store-b', 'store-c'],
        sourceStoreKey: 'store-a',
        targetStoreKeys: {'store-a', 'store-c'},
      ),
      ['store-c'],
    );
    expect(
      referenceDataTargetStoreIds({
        'referenceFanoutScope': 'selected_stores',
        'targetSTOREIds': ['store-c', 'store-b', 'store-c'],
      }),
      {'store-b', 'store-c'},
    );
    expect(
      referenceDataTargetStoreIds({'referenceFanoutScope': 'all_stores'}),
      isNull,
    );
  });

  test('data_sync request fingerprints detect conflicting request reuse', () {
    final first = dataSyncRequestFingerprint(
      sourceStoreId: 'store-a',
      tableName: 'Articles',
      targetStoreIds: {'store-c', 'store-b'},
      changes: const [
        {
          'recordId': 42,
          'changeType': 2,
          'changeData': '{"Description":"Coffee","ID":42}',
        },
      ],
    );
    final equivalent = dataSyncRequestFingerprint(
      sourceStoreId: 'store-a',
      tableName: 'Articles',
      targetStoreIds: {'store-b', 'store-c'},
      changes: const [
        {
          'changeData': '{"Description":"Coffee","ID":42}',
          'changeType': 2,
          'recordId': 42,
        },
      ],
    );
    final conflicting = dataSyncRequestFingerprint(
      sourceStoreId: 'store-a',
      tableName: 'Articles',
      targetStoreIds: {'store-b', 'store-c'},
      changes: const [
        {'recordId': 42, 'changeType': 3},
      ],
    );

    expect(equivalent, first);
    expect(conflicting, isNot(first));

    final firstDelivery = dataSyncDeliveryRequestId(
      sourceStoreId: 'store-a',
      targetStoreId: 'store-b',
      tableName: 'Articles',
      changes: const [
        {
          'recordId': 42,
          'changeType': 2,
          'changeData': '{"Description":"Coffee","ID":42}',
        },
      ],
      originRequestId: 'source-request-1',
    );
    expect(
      dataSyncDeliveryRequestId(
        sourceStoreId: 'store-a',
        targetStoreId: 'store-b',
        tableName: 'Articles',
        changes: const [
          {
            'recordId': 42,
            'changeType': 2,
            'changeData': '{"Description":"Coffee","ID":42}',
          },
        ],
        originRequestId: 'source-request-1',
      ),
      firstDelivery,
    );
    expect(
      dataSyncDeliveryRequestId(
        sourceStoreId: 'store-a',
        targetStoreId: 'store-c',
        tableName: 'Articles',
        changes: const [
          {
            'recordId': 42,
            'changeType': 2,
            'changeData': '{"Description":"Coffee","ID":42}',
          },
        ],
        originRequestId: 'source-request-1',
      ),
      isNot(firstDelivery),
    );
  });

  test(
    'data_sync ACK only acknowledges applied changes and delete failures fail',
    () {
      final success = buildDataSyncAckDecision(
        tableName: 'Articles',
        totalChanges: 1,
        acknowledgedChangeLogIds: const [91],
        applied: 1,
        failed: 0,
        downstreamIntentRecorded: true,
      );
      expect(success.success, isTrue);
      expect(success.acknowledgedChangeLogIds, [91]);

      final failedDelete = buildDataSyncAckDecision(
        tableName: 'Articles',
        totalChanges: 1,
        acknowledgedChangeLogIds: const [],
        applied: 0,
        failed: 1,
        downstreamIntentRecorded: true,
      );
      expect(failedDelete.success, isFalse);
      expect(failedDelete.acknowledgedChangeLogIds, isEmpty);

      final unstaged = buildDataSyncAckDecision(
        tableName: 'Articles',
        totalChanges: 2,
        acknowledgedChangeLogIds: const [91, 92],
        applied: 2,
        failed: 0,
        downstreamIntentRecorded: false,
      );
      expect(unstaged.success, isFalse);
      expect(unstaged.applied, 0);
      expect(unstaged.failed, 2);
      expect(unstaged.acknowledgedChangeLogIds, isEmpty);

      final unsynchronizedReplica = buildDataSyncAckDecision(
        tableName: 'TableOrder',
        totalChanges: 1,
        acknowledgedChangeLogIds: const [93],
        applied: 1,
        failed: 0,
        downstreamIntentRecorded: true,
        terminalReplicasSynchronized: false,
      );
      expect(unsynchronizedReplica.success, isFalse);
      expect(unsynchronizedReplica.applied, 0);
      expect(unsynchronizedReplica.failed, 1);
      expect(unsynchronizedReplica.acknowledgedChangeLogIds, isEmpty);
    },
  );

  test(
    'transport dedupe is device scoped and permits durable data_sync replay',
    () {
      expect(
        incomingMessageDeduplicationKey(
          deviceId: 'TPV-1',
          messageType: 'Heartbeat',
          messageId: 'same-id',
        ),
        isNot(
          incomingMessageDeduplicationKey(
            deviceId: 'TPV-2',
            messageType: 'Heartbeat',
            messageId: 'same-id',
          ),
        ),
      );
      expect(
        shouldApplyTransportMessageDeduplication(
          messageType: 'data_sync',
          requestId: 'request-1',
        ),
        isFalse,
      );
      expect(
        shouldApplyTransportMessageDeduplication(
          messageType: 'data_sync',
          requestId: null,
        ),
        isTrue,
      );
    },
  );

  test('control replica term collection keeps only active control keys', () {
    final termIds = collectControlReplicaTermIdsForStore(
      storeId: 'S1',
      connectionKeys: [
        ConnectionApiKey(
          clientId: 'client-a',
          apiKey: 'key-1',
          termId: 'T-CTRL-001',
          storeId: 'S1',
          keyType: 'aplicacion_control',
          isActive: true,
        ),
        ConnectionApiKey(
          clientId: 'client-a',
          apiKey: 'key-2',
          termId: 'T-888',
          storeId: 'S1',
          keyType: 'aplicacion_control',
          isActive: true,
        ),
        ConnectionApiKey(
          clientId: 'client-a',
          apiKey: 'key-3',
          termId: 'T-SERVER-001',
          storeId: 'S1',
          keyType: 'servidor_tienda',
          isActive: true,
        ),
        ConnectionApiKey(
          clientId: 'client-a',
          apiKey: 'key-4',
          termId: 'T-CTRL-002',
          storeId: 'S2',
          keyType: 'aplicacion_control',
          isActive: true,
        ),
        ConnectionApiKey(
          clientId: 'client-a',
          apiKey: 'key-5',
          termId: 'T-CTRL-003',
          storeId: 'S1',
          keyType: 'aplicacion_control',
          isActive: false,
        ),
      ],
    );

    expect(termIds, {'T-CTRL-001', 'T-888'});
  });

  test('system event broadcast filter can exclude the source device', () {
    expect(
      shouldDeliverSystemEventToDevice(
        deviceId: 'T-TPV-001',
        deviceStoreId: 'S1',
        targetStoreId: 'S1',
        deviceKeyType: 'servidor_tienda',
        requiredKeyType: 'servidor_tienda',
        excludeDeviceId: 'T-888',
      ),
      isTrue,
    );
    expect(
      shouldDeliverSystemEventToDevice(
        deviceId: 'T-888',
        deviceStoreId: 'S1',
        targetStoreId: 'S1',
        deviceKeyType: 'servidor_tienda',
        requiredKeyType: 'servidor_tienda',
        excludeDeviceId: 'T-888',
      ),
      isFalse,
    );
    expect(
      shouldDeliverSystemEventToDevice(
        deviceId: 'T-CTRL-001',
        deviceStoreId: 'S1',
        targetStoreId: 'S1',
        deviceKeyType: 'aplicacion_control',
        requiredKeyType: 'servidor_tienda',
      ),
      isFalse,
    );
  });
}
