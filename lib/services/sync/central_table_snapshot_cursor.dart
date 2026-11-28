import '../../data/database_provider.dart';

class CentralTableSnapshotCursor {
  const CentralTableSnapshotCursor({
    required this.tableId,
    required this.sourceTermId,
    required this.sourceRuntimeId,
    required this.version,
  });

  final int tableId;
  final String sourceTermId;
  final String sourceRuntimeId;
  final int version;

  static CentralTableSnapshotCursor? fromMessage(
    int tableId,
    Map<String, dynamic> message,
  ) {
    final term = (message['fromTermId'] ??
            message['sourceTermId'] ??
            message['sourceTERMId'])
        ?.toString()
        .trim();
    final rawVersion = message['snapshotVersion'];
    final version = _parseSnapshotVersion(rawVersion);
    if (term == null || term.isEmpty || version == null) return null;
    return CentralTableSnapshotCursor(
      tableId: tableId,
      sourceTermId: term,
      sourceRuntimeId: message['sourceRuntimeId']?.toString().trim() ?? '',
      version: version,
    );
  }

  static int? _parseSnapshotVersion(Object? rawVersion) {
    if (rawVersion is int) return rawVersion >= 0 ? rawVersion : null;
    if (rawVersion is double &&
        rawVersion.isFinite &&
        rawVersion >= 0 &&
        rawVersion == rawVersion.truncateToDouble() &&
        rawVersion <= 9007199254740991) {
      return rawVersion.toInt();
    }
    if (rawVersion is String &&
        RegExp(r'^(0|[1-9][0-9]*)$').hasMatch(rawVersion)) {
      return int.tryParse(rawVersion);
    }
    return null;
  }
}

/// One instance per source-store database. Runtime namespaces intentionally
/// match TPV's TableSnapshotProtocol; snapshotClock is not an ordering key.
class CentralTableSnapshotCommitter {
  CentralTableSnapshotCommitter(this.db);

  final DatabaseProvider db;
  Future<void>? _schemaReady;

  Future<void> _ensureSchema() async {
    try {
      await (_schemaReady ??= db.execute('''
        IF OBJECT_ID('dbo.CentralTableSnapshotCursor', 'U') IS NULL
        CREATE TABLE [dbo].[CentralTableSnapshotCursor] (
          [TableId] [int] NOT NULL,
          [SourceTermId] [nvarchar](100) COLLATE Latin1_General_100_BIN2 NOT NULL,
          [SourceRuntimeId] [nvarchar](128) COLLATE Latin1_General_100_BIN2 NOT NULL,
          [SnapshotVersion] [bigint] NOT NULL,
          CONSTRAINT [PK_CentralTableSnapshotCursor]
            PRIMARY KEY ([TableId], [SourceTermId], [SourceRuntimeId])
        )
      '''));
    } catch (_) {
      _schemaReady = null;
      rethrow;
    }
  }

  Future<bool> commit({
    required CentralTableSnapshotCursor? cursor,
    required Future<bool> Function() persistSnapshot,
  }) async {
    if (cursor != null) await _ensureSchema();
    return db.withTransaction(() async {
      List<Map<String, dynamic>> previous = const [];
      if (cursor != null) {
        previous = await db.rawQuery(
          'SELECT [SnapshotVersion] FROM [dbo].[CentralTableSnapshotCursor] '
          'WITH (UPDLOCK, HOLDLOCK) '
          'WHERE [TableId] = ? AND [SourceTermId] = ? '
          'AND [SourceRuntimeId] = ?',
          [cursor.tableId, cursor.sourceTermId, cursor.sourceRuntimeId],
        );
        if (previous.isNotEmpty) {
          final raw = previous.single['SnapshotVersion'];
          final lastVersion =
              raw is num ? raw.toInt() : int.parse(raw.toString());
          if (cursor.version <= lastVersion) return false;
        }
      }

      if (!await persistSnapshot()) return false;
      if (cursor != null) {
        if (previous.isEmpty) {
          await db.insert('CentralTableSnapshotCursor', {
            'TableId': cursor.tableId,
            'SourceTermId': cursor.sourceTermId,
            'SourceRuntimeId': cursor.sourceRuntimeId,
            'SnapshotVersion': cursor.version,
          });
        } else {
          final updated = await db.update(
            'CentralTableSnapshotCursor',
            {'SnapshotVersion': cursor.version},
            where: 'TableId = ? AND SourceTermId = ? AND SourceRuntimeId = ?',
            whereArgs: [
              cursor.tableId,
              cursor.sourceTermId,
              cursor.sourceRuntimeId,
            ],
          );
          if (updated != 1) throw StateError('Snapshot cursor update failed');
        }
      }
      return true;
    });
  }
}
