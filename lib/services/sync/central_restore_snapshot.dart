import 'dart:convert';
import 'dart:io';

import '../../data/database_provider.dart';
import 'operator_sync_version.dart';

const centralRestaurantGraphTables = {
  'RestaurantTable',
  'RestaurantSubTable',
  'TableOrder',
  'OrderArticle',
};

const _defaultMaxSnapshotBytes = 64 * 1024 * 1024;

class CentralRestoreSnapshot {
  CentralRestoreSnapshot._(this._directory, this._rowCounts, this.replayCut);

  final Directory _directory;
  final Map<String, int> _rowCounts;
  final int replayCut;

  Set<String> get tables => _rowCounts.keys.toSet();

  int rowCountFor(String table) => _rowCounts[table]!;

  Stream<List<Map<String, dynamic>>> chunksFor(
    String table, {
    int chunkSize = 250,
  }) async* {
    if (chunkSize <= 0) {
      throw ArgumentError.value(chunkSize, 'chunkSize', 'Must be positive');
    }
    if (!_rowCounts.containsKey(table)) {
      throw ArgumentError.value(table, 'table', 'Not in restore snapshot');
    }

    final file = File(
      '${_directory.path}${Platform.pathSeparator}$table.jsonl',
    );
    var chunk = <Map<String, dynamic>>[];
    await for (final line in file
        .openRead()
        .transform(utf8.decoder)
        .transform(const LineSplitter())) {
      final row = jsonDecode(line);
      if (row is! Map) {
        throw FormatException('Invalid restore row for table $table');
      }
      chunk.add(Map<String, dynamic>.from(row));
      if (chunk.length == chunkSize) {
        yield List<Map<String, dynamic>>.unmodifiable(chunk);
        chunk = <Map<String, dynamic>>[];
      }
    }
    if (chunk.isNotEmpty) {
      yield List<Map<String, dynamic>>.unmodifiable(chunk);
    }
  }

  Future<void> dispose() async {
    if (await _directory.exists()) {
      await _directory.delete(recursive: true);
    }
  }
}

/// Called within the source-store ingest queue. SQL HOLDLOCK retains read/range
/// locks through commit, so later table reads cannot include newer graph state.
Future<CentralRestoreSnapshot> captureCentralRestoreSnapshot({
  required DatabaseProvider db,
  required Iterable<String> tables,
  required int Function() captureReplayCut,
  Map<String, dynamic> Function(String table, Map<String, dynamic> row)?
      sanitizeRow,
  void Function(String table, int completedTables, int totalTables)?
      onTableCaptured,
  int maxRows = 100000,
  int maxBytes = _defaultMaxSnapshotBytes,
}) async {
  if (maxBytes <= 0) {
    throw ArgumentError.value(maxBytes, 'maxBytes', 'Must be positive');
  }
  final selected = tables.toSet();
  if (selected.any(centralRestaurantGraphTables.contains) &&
      !selected.containsAll(centralRestaurantGraphTables)) {
    throw StateError('A live-state restore must include the complete '
        'RestaurantTable/RestaurantSubTable/TableOrder/OrderArticle graph');
  }
  for (final table in selected) {
    if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(table)) {
      throw ArgumentError.value(table, 'tables', 'Invalid restore table name');
    }
  }
  final directory = await Directory.systemTemp.createTemp(
    'central_restore_snapshot_',
  );
  try {
    return await db.withTransaction(() async {
      final rowCounts = <String, int>{};
      var rowCount = 0;
      var byteCount = 0;
      for (final table in selected) {
        final sql = 'SELECT TOP (${maxRows - rowCount + 1}) * '
            'FROM [$table] WITH (HOLDLOCK)';
        final queriedRows = db.isSqlServer
            ? await _querySqlServerTable(
                db,
                sql,
                maxBytes - byteCount,
              )
            : await db.query(table);
        final rows = await OperatorSyncVersions(
          db,
        ).snapshotRows(table, queriedRows);
        rowCount += rows.length;
        if (rowCount > maxRows) {
          throw StateError(
              'Pinned restore exceeds $maxRows rows; narrow scope');
        }

        final sink = File(
          '${directory.path}${Platform.pathSeparator}$table.jsonl',
        ).openWrite();
        try {
          for (final sourceRow in rows) {
            final row = sanitizeRow?.call(table, sourceRow) ?? sourceRow;
            final lineSink = _SnapshotJsonLineSink(
              sink,
              remainingBytes: maxBytes - byteCount,
            );
            final encoder = JsonEncoder(
              (value) {
                if (value is DateTime) return value.toIso8601String();
                throw UnsupportedError(
                  'Unsupported restore value ${value.runtimeType}',
                );
              },
            ).startChunkedConversion(
              utf8.encoder.startChunkedConversion(lineSink),
            );
            encoder
              ..add(row)
              ..close();
            lineSink.finishLine();
            byteCount += lineSink.bytesWritten;
          }
          await sink.flush();
        } finally {
          await sink.close();
        }
        rowCounts[table] = rows.length;
        onTableCaptured?.call(table, rowCounts.length, selected.length);
      }
      // Capture before releasing SQL locks. Later events must never be pruned
      // merely because they arrive between COMMIT and the caller's continuation.
      return CentralRestoreSnapshot._(directory, rowCounts, captureReplayCut());
    });
  } catch (_) {
    try {
      await directory.delete(recursive: true);
    } catch (_) {}
    rethrow;
  }
}

Future<List<Map<String, dynamic>>> _querySqlServerTable(
  DatabaseProvider db,
  String sql,
  int maxResultBytes,
) {
  if (db is BoundedRawQueryDatabaseProvider) {
    return (db as BoundedRawQueryDatabaseProvider)
        .rawQueryBounded(sql, maxResultBytes: maxResultBytes);
  }
  return db.rawQuery(sql);
}

class _SnapshotJsonLineSink implements Sink<List<int>> {
  _SnapshotJsonLineSink(
    this._sink, {
    required this.remainingBytes,
  });

  final IOSink _sink;
  final int remainingBytes;
  int bytesWritten = 0;

  @override
  void add(List<int> chunk) {
    if (chunk.length > remainingBytes - bytesWritten) {
      throw StateError('Pinned restore exceeds $remainingBytes bytes');
    }
    _sink.add(chunk);
    bytesWritten += chunk.length;
  }

  void finishLine() {
    add(const [10]);
  }

  @override
  void close() {}
}
