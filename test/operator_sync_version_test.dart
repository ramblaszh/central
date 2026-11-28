import 'dart:convert';
import 'package:central/data/database_provider.dart';
import 'package:central/services/sync/operator_sync_version.dart';
import 'package:central/services/sync/central_restore_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, dynamic> change(
    int type,
    String version, {
    int id = 7,
    String name = 'Current',
  }) => {
    'recordId': id,
    'changeType': type,
    'changeLogId': id,
    'changeData': jsonEncode({
      'ID': id,
      'FirstName': name,
      'SyncVersion': version,
    }),
  };

  test(
    'Central batch writer rejects delayed uploads and acknowledges ignored replays',
    () async {
      final db = _OperatorDb();
      final latest = change(2, '00000000000000000020:S1:T-001');
      final first = await applyCentralOperatorSyncChanges(
        db: db,
        tableName: 'Operator',
        changes: [latest],
      );
      expect(first.applied, 1);
      final replay = await applyCentralOperatorSyncChanges(
        db: db,
        tableName: 'Operator',
        changes: [
          change(2, '00000000000000000010:S2:T-001', name: 'Stale'),
          latest,
        ],
      );
      expect(replay.applied, 0);
      expect(replay.acknowledgedChangeLogIds, [7, 7]);
      expect(replay.appliedChanges, isEmpty);
      expect(db.rows['Operator']!.single['FirstName'], 'Current');
    },
  );

  test(
    'Central batch delete cleans relationships and prevents delayed resurrection',
    () async {
      final db = _OperatorDb();
      await applyCentralOperatorSyncChanges(
        db: db,
        tableName: 'Operator',
        changes: [change(1, '00000000000000000010:S1:T-001')],
      );
      db.rows['OperatorRoleOperatorRoles_OperatorOperators'] = [
        {'ID': 11, 'Operators': 7, 'OperatorRoles': 3},
      ];
      await applyCentralOperatorSyncChanges(
        db: db,
        tableName: 'Operator',
        changes: [change(3, '00000000000000000020:S1:T-001')],
      );
      final stale = await applyCentralOperatorSyncChanges(
        db: db,
        tableName: 'Operator',
        changes: [change(1, '00000000000000000010:S1:T-001')],
      );
      expect(stale.applied, 0);
      expect(db.rows['Operator'], isEmpty);
      expect(db.rows['OperatorRoleOperatorRoles_OperatorOperators'], isEmpty);
    },
  );

  test(
    'Central atomically replaces role graph and blocks delayed role-link insertion',
    () async {
      final db = _OperatorDb();
      final parent = change(2, '00000000000000000030:S1:T-001');
      parent['changeData'] = jsonEncode({
        'ID': 7,
        'SyncVersion': '00000000000000000030:S1:T-001',
        'SyncRoleLinks': [
          {'ID': 12, 'OperatorRoles': 4},
        ],
      });
      db.rows['OperatorRoleOperatorRoles_OperatorOperators'] = [
        {
          'ID': 11,
          'Operators': 7,
          'OperatorRoles': 3,
          'SyncVersion': '00000000000000000010:S1:T-001',
        },
      ];
      await applyCentralOperatorSyncChanges(
        db: db,
        tableName: 'Operator',
        changes: [parent],
      );
      final stale = await applyCentralOperatorSyncChanges(
        db: db,
        tableName: 'OperatorRoleOperatorRoles_OperatorOperators',
        changes: [
          {
            'recordId': 13,
            'changeType': 1,
            'changeLogId': 13,
            'changeData': jsonEncode({
              'Operators': 7,
              'OperatorRoles': 5,
              'SyncVersion': '00000000000000000020:S2:T-001',
            }),
          },
        ],
      );
      expect(stale.applied, 0);
      expect(
        db
            .rows['OperatorRoleOperatorRoles_OperatorOperators']!
            .single['OperatorRoles'],
        4,
      );
    },
  );

  test('invalid operator graph rolls back row and version marker', () async {
    final db = _OperatorDb();
    final invalid = change(2, '00000000000000000030:S1:T-001');
    invalid['changeData'] = jsonEncode({
      'ID': 7,
      'SyncVersion': '00000000000000000030:S1:T-001',
      'SyncRoleLinks': [{}],
    });
    await expectLater(
      applyCentralOperatorSyncChanges(
        db: db,
        tableName: 'Operator',
        changes: [invalid],
      ),
      throwsFormatException,
    );
    expect(db.rows, isEmpty);
  });

  test(
    'pinned operator snapshot includes durable deletions in its row count',
    () async {
      final db = _OperatorDb();
      await OperatorSyncVersions(db).remember('Operator', 7, {
        'SyncVersion': '00000000000000000020:S1:T-001',
      }, deleted: true);
      final snapshot = await captureCentralRestoreSnapshot(
        db: db,
        tables: ['Operator'],
        captureReplayCut: () => 23,
      );
      addTearDown(snapshot.dispose);
      expect(snapshot.rowCountFor('Operator'), 1);
      expect(snapshot.replayCut, 23);
      final chunks = await snapshot.chunksFor('Operator').toList();
      expect(chunks.single.single['SyncDeleted'], isTrue);
    },
  );

  test('operator snapshot preserves the caller-bounded live rows', () async {
    final db = _OperatorDb()
      ..rows['OperatorRole'] = [
        {'ID': 1},
        {'ID': 2},
      ];
    final boundedRows = [
      {'ID': 2, 'Name': 'Selected'},
    ];

    expect(
      await OperatorSyncVersions(db).snapshotRows('OperatorRole', boundedRows),
      boundedRows,
    );
  });

  test(
    'Central rejects stale, duplicate, and legacy writes after versioned writes',
    () async {
      final db = _OperatorDb();
      final versions = OperatorSyncVersions(db);
      await versions.remember('Operator', 7, {
        'SyncVersion': '00000000000000000020:S1:T-001',
      }, deleted: false);
      expect(
        await versions.shouldApply('Operator', 7, {
          'SyncVersion': '00000000000000000010:S2:T-001',
        }),
        isFalse,
      );
      expect(
        await versions.shouldApply('Operator', 7, {
          'SyncVersion': '00000000000000000020:S1:T-001',
        }),
        isFalse,
      );
      expect(await versions.shouldApply('Operator', 7, {}), isFalse);
      expect(
        await versions.shouldApply('Operator', 7, {
          'SyncVersion': '00000000000000000021:S2:T-001',
        }),
        isTrue,
      );
    },
  );

  test(
    'Central snapshots retain tombstones after restart and reject orphan links',
    () async {
      final db = _OperatorDb();
      await OperatorSyncVersions(db).remember('Operator', 7, {
        'SyncVersion': '00000000000000000020:S1:T-001',
      }, deleted: true);
      final restarted = OperatorSyncVersions(db);
      expect(
        await restarted.shouldApply('Operator', 7, {
          'SyncVersion': '00000000000000000010:S2:T-001',
        }),
        isFalse,
      );
      expect(
        await restarted
            .shouldApply('OperatorRoleOperatorRoles_OperatorOperators', 11, {
              'Operators': 7,
              'OperatorRoles': 3,
              'SyncVersion': '00000000000000000021:S2:T-001',
            }),
        isFalse,
      );
      expect(await restarted.snapshotRows('Operator', []), [
        {
          'ID': 7,
          'SyncVersion': '00000000000000000020:S1:T-001',
          'SyncDeleted': true,
        },
      ]);
    },
  );
}

class _OperatorDb extends DatabaseProvider {
  final rows = <String, List<Map<String, dynamic>>>{};
  bool inTransaction = false;
  @override
  Future<T> withTransaction<T>(Future<T> Function() action) async {
    if (inTransaction) return action();
    final before = {
      for (final entry in rows.entries)
        entry.key: entry.value.map(Map<String, dynamic>.from).toList(),
    };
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
  }

  bool _matches(
    Map<String, dynamic> row,
    String? where,
    List<dynamic>? arguments,
  ) {
    if (where == null) return true;
    final clauses = where.split(' AND ');
    for (var index = 0; index < clauses.length; index++) {
      if (row[clauses[index].split(' ').first] != arguments![index])
        return false;
    }
    return true;
  }

  @override
  bool get isSqlServer => true;
  @override
  Future<void> init() async {}
  @override
  Future<void> dispose() async {}
  @override
  Future<List<Map<String, dynamic>>> query(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
  }) async => (rows[table] ?? [])
      .where((row) => _matches(row, where, whereArgs))
      .map(Map<String, dynamic>.from)
      .toList();
  @override
  Future<int> insert(String table, Map<String, dynamic> values) async {
    rows.putIfAbsent(table, () => []).add(Map<String, dynamic>.from(values));
    return 1;
  }

  @override
  Future<int> update(
    String table,
    Map<String, dynamic> values, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    final records = (rows[table] ?? [])
        .where((row) => _matches(row, where, whereArgs))
        .toList();
    for (final row in records) {
      row.addAll(values);
    }
    return records.length;
  }

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    final records = rows[table] ?? [];
    final before = records.length;
    records.removeWhere((row) => _matches(row, where, whereArgs));
    return before - records.length;
  }

  @override
  Future<List<Map<String, dynamic>>> rawQuery(
    String sql, [
    List<dynamic>? arguments,
  ]) async => [];
  @override
  Future<void> execute(String sql, [List<dynamic>? arguments]) async {}
}
