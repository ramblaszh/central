import 'dart:convert';
import '../../data/database_provider.dart';
import '../../data/db_utils.dart' show parseBool, parseInt;

const operatorSyncTables = {
  'Operator',
  'OperatorRole',
  'OperatorRoleOperatorRoles_OperatorOperators',
};

class OperatorSyncVersions {
  OperatorSyncVersions(this.db);
  final DatabaseProvider db;

  Future<void> ensureSchema() async {
    final versionColumns = operatorSyncTables
        .map(
          (table) =>
              '''
        IF OBJECT_ID(N'$table', N'U') IS NOT NULL AND COL_LENGTH(N'$table', N'SyncVersion') IS NULL
          ALTER TABLE [$table] ADD SyncVersion NVARCHAR(160) NULL;
      ''',
        )
        .join('\n');
    await db.execute('''
      $versionColumns
      IF OBJECT_ID(N'OperatorSyncState', N'U') IS NULL
      CREATE TABLE OperatorSyncState (
        TableName NVARCHAR(100) NOT NULL,
        RecordId INT NOT NULL,
        SyncVersion NVARCHAR(160) NOT NULL,
        Deleted BIT NOT NULL,
        PRIMARY KEY (TableName, RecordId)
      )
    ''');
  }

  static String? versionOf(Map<String, dynamic>? data) {
    final value = data?['SyncVersion']?.toString();
    if (value == null || value.isEmpty) return null;
    if (!RegExp(r'^\d{20}:.+$').hasMatch(value))
      throw FormatException('Invalid operator sync version');
    return value;
  }

  Future<Map<String, dynamic>?> _state(String table, int id) async {
    await ensureSchema();
    final states = await db.query(
      'OperatorSyncState',
      where: 'TableName = ? AND RecordId = ?',
      whereArgs: [table, id],
    );
    final rows = await db.query(table, where: 'ID = ?', whereArgs: [id]);
    final state = states.isEmpty ? null : states.single;
    final liveVersion = rows.isEmpty ? null : versionOf(rows.single);
    if (liveVersion == null ||
        (versionOf(state) != null &&
            versionOf(state)!.compareTo(liveVersion) >= 0))
      return state;
    return {...rows.single, 'Deleted': 0};
  }

  Future<bool> shouldApply(
    String table,
    int id,
    Map<String, dynamic>? data, {
    bool deleted = false,
  }) async {
    if (!operatorSyncTables.contains(table)) return true;
    final incoming = versionOf(data);
    final currentVersion = versionOf(await _state(table, id));
    if (currentVersion != null &&
        (incoming == null || incoming.compareTo(currentVersion) <= 0))
      return false;
    if (!deleted &&
        table == 'OperatorRoleOperatorRoles_OperatorOperators' &&
        data != null) {
      for (final parent in {
        'Operator': 'Operators',
        'OperatorRole': 'OperatorRoles',
      }.entries) {
        final parentId = parseInt(data[parent.value]);
        if (parentId == null) continue;
        final parentState = await _state(parent.key, parentId);
        if (parseBool(parentState?['Deleted'])) return false;
        if (parent.key == 'Operator' && incoming != versionOf(parentState))
          return false;
      }
    }
    return true;
  }

  Future<void> remember(
    String table,
    int id,
    Map<String, dynamic>? data, {
    required bool deleted,
  }) async {
    if (!operatorSyncTables.contains(table)) return;
    final version = versionOf(data);
    if (version == null) return;
    await ensureSchema();
    final row = {
      'TableName': table,
      'RecordId': id,
      'SyncVersion': version,
      'Deleted': deleted ? 1 : 0,
    };
    final updated = await db.update(
      'OperatorSyncState',
      row,
      where: 'TableName = ? AND RecordId = ?',
      whereArgs: [table, id],
    );
    if (updated == 0) await db.insert('OperatorSyncState', row);
  }

  Future<List<Map<String, dynamic>>> snapshotRows(
    String table,
    List<Map<String, dynamic>> rows,
  ) async {
    if (!operatorSyncTables.contains(table)) return rows;
    return db.withTransaction(() async {
      await ensureSchema();
      final links = table == 'Operator'
          ? await db.query('OperatorRoleOperatorRoles_OperatorOperators')
          : const <Map<String, dynamic>>[];
      final states = await db.query(
        'OperatorSyncState',
        where: 'TableName = ? AND Deleted = ?',
        whereArgs: [table, 1],
      );
      return [
        for (final row in rows)
          {
            ...row,
            if (table == 'Operator')
              'SyncRoleLinks': links
                  .where(
                    (link) =>
                        parseInt(link['Operators']) == parseInt(row['ID']),
                  )
                  .toList(),
          },
        for (final state in states)
          {
            'ID': state['RecordId'],
            'SyncVersion': state['SyncVersion'],
            'SyncDeleted': true,
          },
      ];
    });
  }

  Future<void> reconcileRoleLinks(
    int operatorId,
    Map<String, dynamic> data,
  ) async {
    final rawLinks = data['SyncRoleLinks'];
    if (!data.containsKey('SyncRoleLinks')) return;
    if (rawLinks is! List) throw FormatException('Invalid operator role graph');
    const table = 'OperatorRoleOperatorRoles_OperatorOperators';
    final version = versionOf(data);
    final requested = <int, Map<String, dynamic>>{};
    for (final raw in rawLinks) {
      final link = Map<String, dynamic>.from(raw as Map);
      final id = parseInt(link['ID']);
      final roleId = parseInt(link['OperatorRoles']);
      if (id == null || roleId == null || requested.containsKey(id))
        throw FormatException('Invalid operator role graph');
      requested[id] = {
        'ID': id,
        'Operators': operatorId,
        'OperatorRoles': roleId,
        if (version != null) 'SyncVersion': version,
      };
    }
    final current = await db.query(
      table,
      where: 'Operators = ?',
      whereArgs: [operatorId],
    );
    for (final link in current) {
      final id = parseInt(link['ID'])!;
      if (requested.containsKey(id)) continue;
      final tombstone = {...link, if (version != null) 'SyncVersion': version};
      if (!await shouldApply(table, id, tombstone, deleted: true)) continue;
      await db.delete(table, where: 'ID = ?', whereArgs: [id]);
      await remember(table, id, tombstone, deleted: true);
    }
    final linkHasIdentity =
        db.isSqlServer &&
        (await db.rawQuery(
          'SELECT 1 FROM sys.identity_columns WHERE object_id = OBJECT_ID(?)',
          [table],
        )).isNotEmpty;
    for (final entry in requested.entries) {
      if (!await shouldApply(table, entry.key, entry.value)) continue;
      final values = Map<String, dynamic>.from(entry.value)..remove('ID');
      final existing = await db.query(
        table,
        where: 'ID = ?',
        whereArgs: [entry.key],
      );
      if (existing.isNotEmpty) {
        await db.update(table, values, where: 'ID = ?', whereArgs: [entry.key]);
      } else {
        if (linkHasIdentity)
          await db.execute('SET IDENTITY_INSERT [$table] ON');
        try {
          await db.insert(table, entry.value);
        } finally {
          if (linkHasIdentity)
            await db.execute('SET IDENTITY_INSERT [$table] OFF');
        }
      }
      await remember(table, entry.key, entry.value, deleted: false);
    }
  }
}

class OperatorSyncBatchResult {
  int applied = 0;
  final acknowledgedChangeLogIds = <int>[];
  final appliedChanges = <Map<String, dynamic>>[];
}

Future<OperatorSyncBatchResult> applyCentralOperatorSyncChanges({
  required DatabaseProvider db,
  required String tableName,
  required List<dynamic> changes,
}) {
  if (!operatorSyncTables.contains(tableName))
    throw ArgumentError.value(tableName, 'tableName');
  return db.withTransaction(() async {
    final versions = OperatorSyncVersions(db);
    await versions.ensureSchema();
    final columnRows = await db.rawQuery(
      'SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = ?',
      [tableName],
    );
    final hasIdentity =
        db.isSqlServer &&
        (await db.rawQuery(
          'SELECT 1 FROM sys.identity_columns WHERE object_id = OBJECT_ID(?)',
          [tableName],
        )).isNotEmpty;
    final columns = {
      for (final column in columnRows)
        column['COLUMN_NAME'].toString().toLowerCase(): column['COLUMN_NAME']
            .toString(),
    };
    final result = OperatorSyncBatchResult();
    for (final rawChange in changes) {
      if (rawChange is! Map) throw FormatException('Invalid operator change');
      final change = Map<String, dynamic>.from(rawChange);
      final changeLogId = parseInt(change['changeLogId']);
      final id = parseInt(change['recordId']);
      final type = parseInt(change['changeType']);
      if (id == null || type == null || type < 1 || type > 3)
        throw FormatException('Invalid operator change identity');
      final encoded = change['changeData']?.toString();
      final data = encoded == null || encoded.isEmpty
          ? <String, dynamic>{}
          : Map<String, dynamic>.from(jsonDecode(encoded) as Map);
      if (!await versions.shouldApply(
        tableName,
        id,
        data,
        deleted: type == 3,
      )) {
        if (changeLogId != null)
          result.acknowledgedChangeLogIds.add(changeLogId);
        continue;
      }
      if (type == 3) {
        if (tableName == 'Operator' || tableName == 'OperatorRole') {
          await db.delete(
            'OperatorRoleOperatorRoles_OperatorOperators',
            where:
                '${tableName == 'Operator' ? 'Operators' : 'OperatorRoles'} = ?',
            whereArgs: [id],
          );
          if (tableName == 'Operator')
            await db.delete(
              'OperatorAssignedOperators_ConfigurationAssignedTPVs',
              where: 'AssignedOperators = ?',
              whereArgs: [id],
            );
        }
        await db.delete(tableName, where: 'ID = ?', whereArgs: [id]);
      } else {
        if (data.isEmpty) throw FormatException('Missing operator change data');
        final row = {
          for (final entry in data.entries)
            if (columns.isEmpty || columns.containsKey(entry.key.toLowerCase()))
              columns[entry.key.toLowerCase()] ?? entry.key: entry.value,
        };
        row.remove('ID');
        row.remove('id');
        final existing = await db.query(
          tableName,
          where: 'ID = ?',
          whereArgs: [id],
        );
        if (existing.isNotEmpty) {
          await db.update(tableName, row, where: 'ID = ?', whereArgs: [id]);
        } else {
          if (hasIdentity)
            await db.execute('SET IDENTITY_INSERT [$tableName] ON');
          try {
            await db.insert(tableName, {...row, 'ID': id});
          } finally {
            if (hasIdentity)
              await db.execute('SET IDENTITY_INSERT [$tableName] OFF');
          }
        }
      }
      await versions.remember(tableName, id, data, deleted: type == 3);
      if (type != 3 && tableName == 'Operator')
        await versions.reconcileRoleLinks(id, data);
      result.applied++;
      result.appliedChanges.add(change);
      if (changeLogId != null) result.acknowledgedChangeLogIds.add(changeLogId);
    }
    return result;
  });
}
