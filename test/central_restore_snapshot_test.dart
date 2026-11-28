import 'dart:convert';

import 'package:central/data/database_provider.dart';
import 'package:central/services/sync/central_restore_snapshot.dart';
import 'package:central/services/sync/restore_live_event_buffer.dart';
import 'package:central/services/sync/wire_serializer.dart';
import 'package:flutter_test/flutter_test.dart';

class _ReadSnapshotDb
    implements DatabaseProvider, BoundedRawQueryDatabaseProvider {
  final rows = <String, List<Map<String, dynamic>>>{};
  final statements = <String>[];
  bool insideTransaction = false;
  bool failCommit = false;
  int? boundedMaxBytes;
  void Function()? onCommit;

  @override
  bool get isSqlServer => true;

  @override
  Future<T> withTransaction<T>(Future<T> Function() action) async {
    insideTransaction = true;
    try {
      final result = await action();
      if (failCommit) throw StateError('Commit failed');
      insideTransaction = false;
      onCommit?.call();
      return result;
    } finally {
      insideTransaction = false;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> rawQuery(
    String sql, [
    List<dynamic>? arguments,
  ]) async {
    expect(insideTransaction, isTrue);
    expect(sql, contains('WITH (HOLDLOCK)'));
    statements.add(sql);
    final table = RegExp(
      r'FROM \[([A-Za-z0-9_]+)\]',
    ).firstMatch(sql)!.group(1)!;
    return (jsonDecode(jsonEncode(rows[table] ?? [])) as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> rawQueryBounded(
    String sql, {
    List<dynamic>? arguments,
    required int maxResultBytes,
  }) async {
    boundedMaxBytes = maxResultBytes;
    return rawQuery(sql, arguments);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> _delta(int quantity, {String table = 'OrderArticle'}) => {
      'type': 'SystemEvent',
      'eventType': 'data_sync',
      'data': {'tableName': table, 'recordId': 102, 'Quantity': quantity},
    };

void main() {
  test(
    'read-cut negotiation and ACK survive protobuf SystemEvent roundtrip',
    () {
      for (final message in [
        {
          'type': 'restore_request',
          'requestId': '0007',
          'termId': '0002',
          'storeId': '0001',
          'tables': centralRestaurantGraphTables.toList(),
          'rebuildMirror': false,
          'capabilities': {'restoreReadCut': true, 'transferBatchAck': true},
        },
        {
          'type': 'restore_read_cut',
          'requestId': '0007',
          'tables': centralRestaurantGraphTables.toList(),
        },
        {
          'type': 'restore_batch_ack',
          'requestId': '0007',
          'tableName': '__read_cut__',
          'batchNumber': 1,
        },
      ]) {
        final decoded = WireSerializer.decode(WireSerializer.encode(message));
        expect(decoded['eventType'], message['type']);
        expect(decoded['data'], message);
      }
    },
  );

  test(
    'pinned graph plus post-cut replay cannot downgrade later read state',
    () async {
      final db = _ReadSnapshotDb();
      db.rows['RestaurantTable'] = [
        {'ID': 1, 'Status': 1},
      ];
      db.rows['RestaurantSubTable'] = [
        {'ID': 10, 'RestaurantTableId': 1},
      ];
      db.rows['TableOrder'] = [
        {'ID': 20, 'Table': 1, 'KitchenTicketPrinted': 1},
      ];
      db.rows['OrderArticle'] = [
        {'ID': 101, 'Order': 20, 'Quantity': -2, 'KitchenTicketPrinted': 1},
        {
          'ID': 102,
          'Order': 20,
          'Quantity': 2,
          'KitchenTicketPrinted': 0,
          'MenuDetailsJson': '{"PlateStatuses":{"1":"done"}}',
        },
      ];
      final buffer = RestoreLiveEventBuffer()..add(_delta(1));
      db.onCommit = () {
        db.rows['OrderArticle']![1]['Quantity'] = 3;
        buffer.add(_delta(3));
      };
      final snapshot = await captureCentralRestoreSnapshot(
        db: db,
        tables: centralRestaurantGraphTables,
        captureReplayCut: () {
          expect(db.insideTransaction, isTrue);
          return buffer.sequence;
        },
      );
      addTearDown(snapshot.dispose);
      final restored = await snapshot
          .chunksFor('OrderArticle')
          .expand((rows) => rows)
          .toList();
      expect(restored.map((row) => row['Quantity']), [-2, 2]);
      buffer.discardCovered(
        throughSequence: snapshot.replayCut,
        tables: snapshot.tables,
        includesTableSnapshots: true,
      );
      final replayed = <int>[];
      await buffer.drain(
        isCurrent: () => true,
        send: (message) async {
          final quantity = message['data']['Quantity'] as int;
          replayed.add(quantity);
          restored[1]['Quantity'] = quantity;
        },
        onDrained: () {},
      );
      expect(replayed, [3]);
      expect(restored.map((row) => row['Quantity']), [-2, 3]);
      expect(restored[1]['KitchenTicketPrinted'], 0);
      expect(restored[1]['MenuDetailsJson'], '{"PlateStatuses":{"1":"done"}}');
      expect(db.statements, hasLength(4));
    },
  );

  test(
    'clear baseline covers old snapshots but retains unrelated deltas',
    () async {
      final db = _ReadSnapshotDb();
      final buffer = RestoreLiveEventBuffer()
        ..add({
          'eventType': 'table_state_changed',
          'data': {'ordersIntent': 'replace'},
        })
        ..add(_delta(1, table: 'Article'));
      final snapshot = await captureCentralRestoreSnapshot(
        db: db,
        tables: centralRestaurantGraphTables,
        captureReplayCut: () => buffer.sequence,
      );
      addTearDown(snapshot.dispose);
      buffer.discardCovered(
        throughSequence: snapshot.replayCut,
        tables: snapshot.tables,
        includesTableSnapshots: true,
      );
      expect(
        await snapshot
            .chunksFor('OrderArticle')
            .expand((rows) => rows)
            .toList(),
        isEmpty,
      );
      final replayed = <Map<String, dynamic>>[];
      await buffer.drain(
        isCurrent: () => true,
        send: (message) async => replayed.add(message),
        onDrained: () {},
      );
      expect(replayed, hasLength(1));
      expect(replayed.single['data']['tableName'], 'Article');
    },
  );

  test(
    'reference-only baseline does not consume restaurant snapshots',
    () async {
      final db = _ReadSnapshotDb();
      final buffer = RestoreLiveEventBuffer()
        ..add({
          'eventType': 'table_state_changed',
          'data': {'ordersIntent': 'clear'},
        })
        ..add(_delta(1, table: 'Article'));
      final snapshot = await captureCentralRestoreSnapshot(
        db: db,
        tables: ['Article'],
        captureReplayCut: () => buffer.sequence,
      );
      addTearDown(snapshot.dispose);
      buffer.discardCovered(
        throughSequence: snapshot.replayCut,
        tables: snapshot.tables,
        includesTableSnapshots: false,
      );
      final replayed = <Map<String, dynamic>>[];
      await buffer.drain(
        isCurrent: () => true,
        send: (message) async => replayed.add(message),
        onDrained: () {},
      );
      expect(replayed.single['eventType'], 'table_state_changed');
    },
  );

  test('rejects an incomplete restaurant graph before reading', () {
    final db = _ReadSnapshotDb();
    expect(
      () => captureCentralRestoreSnapshot(
        db: db,
        tables: ['OrderArticle'],
        captureReplayCut: () => 0,
      ),
      throwsStateError,
    );
    expect(db.statements, isEmpty);
  });

  test('failed capture preserves all pending events', () async {
    final db = _ReadSnapshotDb()..failCommit = true;
    final buffer = RestoreLiveEventBuffer()..add(_delta(1));
    await expectLater(
      captureCentralRestoreSnapshot(
        db: db,
        tables: centralRestaurantGraphTables,
        captureReplayCut: () => buffer.sequence,
      ),
      throwsStateError,
    );
    expect(buffer.length, 1);
  });

  test('row budget fails before publishing a read boundary', () async {
    final db = _ReadSnapshotDb();
    db.rows['Article'] = [
      {'ID': 1},
    ];
    var cutCaptured = false;
    await expectLater(
      captureCentralRestoreSnapshot(
        db: db,
        tables: ['Article'],
        maxRows: 0,
        captureReplayCut: () {
          cutCaptured = true;
          return 0;
        },
      ),
      throwsStateError,
    );
    expect(cutCaptured, isFalse);
  });

  test('encoded byte budget fails before publishing a read boundary',
      () async {
    final db = _ReadSnapshotDb();
    db.rows['Article'] = [
      {'ID': 1, 'Payload': 'x' * 4096},
    ];
    var cutCaptured = false;
    await expectLater(
      captureCentralRestoreSnapshot(
        db: db,
        tables: ['Article'],
        maxBytes: 1024,
        captureReplayCut: () {
          cutCaptured = true;
          return 0;
        },
      ),
      throwsStateError,
    );
    expect(cutCaptured, isFalse);
    expect(db.boundedMaxBytes, 1024);
  });

  test('large snapshots are streamed in bounded chunks', () async {
    final db = _ReadSnapshotDb();
    final capturedTables = <String>[];
    db.rows['Article'] = [
      for (var id = 1; id <= 5; id++) {'ID': id, 'Payload': 'x' * 4096},
    ];
    final snapshot = await captureCentralRestoreSnapshot(
      db: db,
      tables: ['Article'],
      captureReplayCut: () => 7,
      onTableCaptured: (table, completed, total) {
        capturedTables.add('$table:$completed/$total');
      },
    );
    addTearDown(snapshot.dispose);

    final chunks = await snapshot.chunksFor('Article', chunkSize: 2).toList();
    expect(snapshot.replayCut, 7);
    expect(snapshot.rowCountFor('Article'), 5);
    expect(capturedTables, ['Article:1/1']);
    expect(chunks.map((chunk) => chunk.length), [2, 2, 1]);
    expect(
      chunks.expand((chunk) => chunk).map((row) => row['ID']),
      [1, 2, 3, 4, 5],
    );
    expect(chunks.first.first['Payload'], 'x' * 4096);
  });
}
