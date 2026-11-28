import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../data/database_provider.dart';
import '../models/central_client.dart';
import '../models/connection_api_key.dart';
import '../models/rest_api_key.dart';
import '../models/remote_tpv_user.dart';
import '../models/sync_tiers.dart';
import '../repositories/client_repository.dart';
import '../repositories/connection_api_key_repository.dart';
import '../repositories/rest_api_key_repository.dart';
import 'database_manager.dart';
import 'client_sync_server.dart';
import 'remote_support_relay.dart';
import 'remote_tpv_auth_service.dart';
import 'sales_per_day_backfill_service.dart';
import 'sync/table_consistency_checksum.dart';
import 'sync/operator_sync_version.dart';
import 'sync/central_table_snapshot_cursor.dart';
import 'sync/central_restore_snapshot.dart';
import 'sync/central_live_capture_receiver.dart';
import 'sync/sql_live_capture_store.dart';
import 'sync/live_state_capture_protocol.dart';
import '../utils/logging_util.dart';

@visibleForTesting
TableConsistencyChecksum centralChecksumForConsistencyRows(
  List<Map<String, dynamic>> rows,
  Map<String, dynamic>? requestEntry,
) {
  return TableConsistencyChecksumCalculator.computeFromRows(
    rows,
    includedColumns: _consistencyChecksumStringSet(requestEntry?['columns']),
    ignoredColumns:
        _consistencyChecksumStringSet(requestEntry?['ignoredColumns']) ??
            const <String>{},
    nullEquivalentDefaults: _consistencyChecksumDefaults(
      requestEntry?['nullEquivalentDefaults'],
    ),
  );
}

@visibleForTesting
Set<String> collectControlReplicaTermIdsForStore({
  required String storeId,
  required Iterable<ConnectionApiKey> connectionKeys,
}) {
  return connectionKeys
      .where(
        (key) =>
            key.isActive &&
            key.keyType == 'aplicacion_control' &&
            key.storeId == storeId,
      )
      .map((key) => key.termId)
      .where((termId) => termId.isNotEmpty)
      .toSet();
}

@visibleForTesting
class DataSyncStoreScope {
  const DataSyncStoreScope._({this.storeId, this.error});

  final String? storeId;
  final String? error;

  bool get isAccepted => storeId != null && error == null;
}

DataSyncStoreScope resolveDataSyncStoreScope({
  required String deviceId,
  required String? boundStoreId,
  required String? claimedStoreId,
}) {
  final bound = boundStoreId?.trim() ?? '';
  final claimed = claimedStoreId?.trim() ?? '';
  if (bound.isEmpty) {
    return DataSyncStoreScope._(
      error: 'Device "$deviceId" has no authenticated store binding',
    );
  }
  if (claimed.isNotEmpty && claimed != bound) {
    return DataSyncStoreScope._(
      error: 'Device "$deviceId" is bound to store "$bound", not "$claimed"',
    );
  }
  return DataSyncStoreScope._(storeId: bound);
}

@visibleForTesting
class DataSyncAckDecision {
  const DataSyncAckDecision({
    required this.acknowledgedChangeLogIds,
    required this.applied,
    required this.failed,
    required this.error,
  });

  final List<int> acknowledgedChangeLogIds;
  final int applied;
  final int failed;
  final String? error;

  bool get success => error == null;
}

@visibleForTesting
bool shouldBroadcastDataSync({
  required String tableName,
  required int applied,
  required bool downstreamIntentRecorded,
  required bool terminalReplicasSynchronized,
}) =>
    (isReferenceData(tableName) ||
        isTransactionalData(tableName) ||
        isCentralStoreStateData(tableName)) &&
    applied > 0 &&
    downstreamIntentRecorded &&
    terminalReplicasSynchronized;

@visibleForTesting
List<String> controlReplicaRefreshTables(Iterable<String> staleTables) {
  final tables = staleTables.toSet();
  if (tables.contains('Articles') || tables.contains('Providers')) {
    tables.remove('ArticleProviders');
    tables.add('ArticleProviders');
  }
  return tables.toList(growable: false);
}

@visibleForTesting
Future<void> mirrorCentralReplicaChanges({
  required int changeCount,
  required Future<(int, int)> Function() applyChanges,
  required Future<void> Function() reconcile,
}) async {
  try {
    final (applied, failed) = await applyChanges();
    if (failed == 0 && applied == changeCount) {
      return;
    }
  } catch (e) {
    print(
      '[CentralServerManager] Incremental control replica mirror failed; '
      'reconciling from source: $e',
    );
  }
  await reconcile();
}

@visibleForTesting
DataSyncAckDecision buildDataSyncAckDecision({
  required String tableName,
  required int totalChanges,
  required List<int> acknowledgedChangeLogIds,
  required int applied,
  required int failed,
  required bool downstreamIntentRecorded,
  bool terminalReplicasSynchronized = true,
}) {
  if (!downstreamIntentRecorded) {
    return DataSyncAckDecision(
      acknowledgedChangeLogIds: const <int>[],
      applied: 0,
      failed: totalChanges,
      error: 'Failed to stage downstream sync for $tableName',
    );
  }
  if (!terminalReplicasSynchronized) {
    return DataSyncAckDecision(
      acknowledgedChangeLogIds: const <int>[],
      applied: 0,
      failed: totalChanges,
      error: 'Failed to synchronize terminal replicas for $tableName',
    );
  }
  return DataSyncAckDecision(
    acknowledgedChangeLogIds: List<int>.unmodifiable(acknowledgedChangeLogIds),
    applied: applied,
    failed: failed,
    error: failed == 0
        ? null
        : 'Failed to apply $failed of $totalChanges incoming $tableName changes',
  );
}

dynamic _canonicalizeDataSyncFingerprintValue(dynamic value) {
  if (value is Map) {
    final sorted = SplayTreeMap<String, dynamic>();
    for (final entry in value.entries) {
      sorted[entry.key.toString()] =
          _canonicalizeDataSyncFingerprintValue(entry.value);
    }
    return sorted;
  }
  if (value is List) {
    return value.map(_canonicalizeDataSyncFingerprintValue).toList();
  }
  return value;
}

@visibleForTesting
String dataSyncRequestFingerprint({
  required String sourceStoreId,
  required String tableName,
  required List<dynamic> changes,
  Set<String>? targetStoreIds,
}) {
  final sortedTargets = targetStoreIds == null
      ? null
      : (targetStoreIds.toList(growable: false)..sort());
  final payload = {
    'sourceStoreId': sourceStoreId,
    'tableName': tableName,
    'targetStoreIds': sortedTargets ?? '*',
    'changes': changes,
  };
  final canonical = jsonEncode(_canonicalizeDataSyncFingerprintValue(payload));
  return sha256.convert(utf8.encode(canonical)).toString();
}

@visibleForTesting
String dataSyncDeliveryRequestId({
  required String sourceStoreId,
  required String targetStoreId,
  required String tableName,
  required List<dynamic> changes,
  String? originRequestId,
}) {
  final digest = dataSyncRequestFingerprint(
    sourceStoreId: sourceStoreId,
    tableName: tableName,
    changes: [
      if (originRequestId != null && originRequestId.isNotEmpty)
        {'originRequestId': originRequestId},
      ...changes,
    ],
    targetStoreIds: {targetStoreId},
  );
  return 'central-${digest.substring(0, 32)}';
}

@visibleForTesting
Set<String>? referenceDataTargetStoreIds(Map<String, dynamic> data) {
  final scope = data['referenceFanoutScope']?.toString();
  if (scope == null || scope.isEmpty || scope == 'all_stores') {
    return null;
  }

  final rawTargets = data['targetSTOREIds'] ?? data['targetStoreIds'];
  if (rawTargets is! List) {
    return <String>{};
  }

  return rawTargets
      .map((value) => value?.toString().trim() ?? '')
      .where((storeId) => storeId.isNotEmpty)
      .toSet();
}

@visibleForTesting
List<String> selectReferenceFanoutStoreKeys({
  required Iterable<String> availableStoreKeys,
  required String sourceStoreKey,
  Set<String>? targetStoreKeys,
}) {
  final selected = availableStoreKeys
      .where(
        (storeKey) =>
            storeKey != sourceStoreKey &&
            (targetStoreKeys == null || targetStoreKeys.contains(storeKey)),
      )
      .toSet()
      .toList(growable: false);
  selected.sort();
  return selected;
}

Map<String, dynamic>? _consistencyChecksumEntry(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return value.map(
      (key, entryValue) => MapEntry(key.toString(), entryValue),
    );
  }
  return null;
}

String _truncateConsistencyPayloadLog(String value, {int maxLength = 400}) {
  if (value.length <= maxLength) {
    return value;
  }
  return '${value.substring(0, maxLength)}...';
}

String _formatConsistencyPayloadTableList(Iterable<String> tables,
    {int limit = 8}) {
  final values =
      tables.where((table) => table.isNotEmpty).toList(growable: false);
  if (values.isEmpty) {
    return '<none>';
  }
  if (values.length <= limit) {
    return values.join(',');
  }
  final visible = values.take(limit).join(',');
  return '$visible (+${values.length - limit} more)';
}

String _consistencyIncomingPayloadSummary(Map<String, dynamic> checksums) {
  final missingPrimaryKeyTables = <String>[];
  final malformedTables = <String>[];
  var tablesWithPrimaryKeys = 0;
  var tablesWithFingerprints = 0;

  for (final entry in checksums.entries) {
    final checksumEntry = _consistencyChecksumEntry(entry.value);
    if (checksumEntry == null) {
      malformedTables.add(entry.key);
      continue;
    }

    final primaryKeyColumns = checksumEntry['primaryKeyColumns'];
    final rowFingerprints = checksumEntry['rowFingerprints'];
    if (primaryKeyColumns is List && primaryKeyColumns.isNotEmpty) {
      tablesWithPrimaryKeys++;
    } else {
      missingPrimaryKeyTables.add(entry.key);
    }
    if (rowFingerprints is List && rowFingerprints.isNotEmpty) {
      tablesWithFingerprints++;
    }
  }

  return 'checksums=${checksums.length} '
      'pkTables=$tablesWithPrimaryKeys '
      'fingerprintTables=$tablesWithFingerprints '
      'missingPk=${_formatConsistencyPayloadTableList(missingPrimaryKeyTables)} '
      'malformed=${_formatConsistencyPayloadTableList(malformedTables)}';
}

String? _consistencyIncomingPayloadSample(Map<String, dynamic> checksums) {
  if (checksums.isEmpty) {
    return null;
  }

  var sampleEntry = checksums.entries.first;
  for (final entry in checksums.entries) {
    final checksumEntry = _consistencyChecksumEntry(entry.value);
    final primaryKeyColumns = checksumEntry?['primaryKeyColumns'];
    if (primaryKeyColumns is List && primaryKeyColumns.isNotEmpty) {
      sampleEntry = entry;
      break;
    }
  }

  final checksumEntry = _consistencyChecksumEntry(sampleEntry.value);
  if (checksumEntry == null) {
    return '${sampleEntry.key}: rawType=${sampleEntry.value.runtimeType}';
  }
  return '${sampleEntry.key}: '
      '${_truncateConsistencyPayloadLog(jsonEncode(checksumEntry))}';
}

String _consistencyIncomingEntryKeys(Map<String, dynamic>? requestEntry) {
  if (requestEntry == null) {
    return '<non-map>';
  }
  if (requestEntry.isEmpty) {
    return '<empty>';
  }
  return requestEntry.keys.join(',');
}

Set<String>? _consistencyChecksumStringSet(dynamic value) {
  if (value is! List) {
    return null;
  }

  final entries = value
      .map((entry) => entry.toString().trim())
      .where((entry) => entry.isNotEmpty)
      .toSet();
  if (entries.isEmpty) {
    return null;
  }

  return entries;
}

Map<String, Object?> _consistencyChecksumDefaults(dynamic value) {
  if (value is Map<String, Object?>) {
    return value;
  }
  if (value is Map) {
    return value.map(
      (key, entryValue) => MapEntry(key.toString(), entryValue),
    );
  }
  return const <String, Object?>{};
}

List<String> _consistencyPrimaryKeyColumns(dynamic value) {
  if (value is! List) {
    return const <String>[];
  }

  return value
      .map((entry) => entry.toString().trim())
      .where((entry) => entry.isNotEmpty)
      .toList(growable: false);
}

String _consistencyFingerprintIdentity(Map<String, Object?> keyValues) {
  return jsonEncode(_consistencyCanonicalizeKeyValues(keyValues));
}

Map<String, Object?> _consistencyCanonicalizeKeyValues(
  Map<String, Object?> keyValues,
) {
  final canonical = SplayTreeMap<String, Object?>();
  for (final entry in keyValues.entries) {
    canonical[entry.key] =
        TableConsistencyChecksumCalculator.canonicalizeConsistencyValue(
      entry.value,
    );
  }
  return Map<String, Object?>.unmodifiable(canonical);
}

Map<String, Object?>? _consistencyExtractPrimaryKeyValues(
  Map<String, dynamic> row,
  List<String> primaryKeyColumns,
) {
  if (primaryKeyColumns.isEmpty) {
    return null;
  }

  final rowEntriesByLower = <String, MapEntry<String, dynamic>>{};
  for (final entry in row.entries) {
    rowEntriesByLower.putIfAbsent(entry.key.toLowerCase(), () => entry);
  }

  final keyValues = SplayTreeMap<String, Object?>();
  for (final column in primaryKeyColumns) {
    final entry = rowEntriesByLower[column.toLowerCase()];
    final value = entry?.value;
    if (entry == null || value == null) {
      return null;
    }
    keyValues[column] =
        TableConsistencyChecksumCalculator.canonicalizeConsistencyValue(value);
  }

  return Map<String, Object?>.unmodifiable(keyValues);
}

int _consistencyRowHash(
  Map<String, dynamic> row,
  Map<String, dynamic>? requestEntry,
) {
  return TableConsistencyChecksumCalculator.computeFromRows(
    <Map<String, dynamic>>[row],
    includedColumns: _consistencyChecksumStringSet(requestEntry?['columns']),
    ignoredColumns:
        _consistencyChecksumStringSet(requestEntry?['ignoredColumns']) ??
            const <String>{},
    nullEquivalentDefaults: _consistencyChecksumDefaults(
      requestEntry?['nullEquivalentDefaults'],
    ),
  ).checksum;
}

String _consistencyValueHash(Object? value) {
  final canonicalValue =
      TableConsistencyChecksumCalculator.canonicalizeConsistencyValue(value);
  final digest = sha256.convert(utf8.encode(jsonEncode(canonicalValue)));
  return digest.toString().substring(0, 10);
}

Map<String, String> _consistencyProjectedColumnHashes(
  Map<String, dynamic> row,
  Map<String, dynamic>? requestEntry,
) {
  final columns = _consistencyChecksumStringSet(requestEntry?['columns']);
  final ignoredColumns =
      _consistencyChecksumStringSet(requestEntry?['ignoredColumns']) ??
          const <String>{};
  final ignoredLower =
      ignoredColumns.map((column) => column.toLowerCase()).toSet();
  final defaults = _consistencyChecksumDefaults(
    requestEntry?['nullEquivalentDefaults'],
  );
  final defaultsByLower = {
    for (final entry in defaults.entries) entry.key.toLowerCase(): entry.value,
  };

  final rowEntriesByLower = <String, MapEntry<String, dynamic>>{};
  for (final entry in row.entries) {
    rowEntriesByLower.putIfAbsent(entry.key.toLowerCase(), () => entry);
  }

  final projectedColumns = columns == null || columns.isEmpty
      ? row.keys.toList(growable: false)
      : columns.toList(growable: false);
  final hashes = SplayTreeMap<String, String>();
  for (final column in projectedColumns) {
    final columnLower = column.toLowerCase();
    if (ignoredColumns.contains(column) || ignoredLower.contains(columnLower)) {
      continue;
    }

    var value = rowEntriesByLower[columnLower]?.value;
    if (defaultsByLower.containsKey(columnLower)) {
      final defaultValue = defaultsByLower[columnLower];
      if (value == null ||
          TableConsistencyChecksumCalculator.canonicalizeConsistencyValue(
                value,
              ) ==
              TableConsistencyChecksumCalculator.canonicalizeConsistencyValue(
                defaultValue,
              )) {
        value = defaultValue;
      }
    }

    hashes[column] = _consistencyValueHash(value);
  }
  return Map<String, String>.unmodifiable(hashes);
}

String _consistencySampleUpsertDiffs({
  required ConsistencyTableDeltaPlan deltaPlan,
  required Map<String, dynamic>? requestEntry,
  int limit = 3,
  int columnLimit = 30,
}) {
  final rawClientFingerprints = requestEntry?['rowFingerprints'];
  if (deltaPlan.upsertRows.isEmpty || rawClientFingerprints is! List) {
    return '<none>';
  }

  final clientHashesByIdentity = <String, int>{};
  for (final entry in rawClientFingerprints) {
    if (entry is! Map || entry['key'] is! Map) {
      continue;
    }
    final keyValues = <String, Object?>{};
    (entry['key'] as Map).forEach((key, value) {
      keyValues[key.toString()] = value;
    });
    final rowHash = (entry['rowHash'] as num?)?.toInt() ??
        int.tryParse(entry['rowHash']?.toString() ?? '');
    if (rowHash == null) {
      continue;
    }
    final identity = _consistencyFingerprintIdentity(
      _consistencyCanonicalizeKeyValues(keyValues),
    );
    clientHashesByIdentity[identity] = rowHash;
  }

  final samples = <String>[];
  for (final row in deltaPlan.upsertRows.take(limit)) {
    final keyValues = _consistencyExtractPrimaryKeyValues(
      row,
      deltaPlan.primaryKeyColumns,
    );
    if (keyValues == null) {
      samples.add('<missing-pk>');
      continue;
    }

    final identity = _consistencyFingerprintIdentity(keyValues);
    final centralHash = _consistencyRowHash(row, requestEntry);
    final clientHash = clientHashesByIdentity[identity]?.toString() ?? '<none>';
    final centralColumns = _consistencyProjectedColumnHashes(
      row,
      requestEntry,
    ).entries.take(columnLimit).map((entry) {
      return '${entry.key}:${entry.value}';
    }).join(',');
    samples.add(
      '$identity clientHash=$clientHash centralHash=$centralHash '
      'centralCols={$centralColumns}',
    );
  }

  return samples.isEmpty ? '<none>' : samples.join(' | ');
}

String _consistencyScopeSummary(Map<String, dynamic>? requestEntry) {
  final columns = _consistencyChecksumStringSet(requestEntry?['columns']);
  final ignoredColumns =
      _consistencyChecksumStringSet(requestEntry?['ignoredColumns']);
  final nullDefaults =
      _consistencyChecksumDefaults(requestEntry?['nullEquivalentDefaults']);
  final primaryKeyColumns =
      _consistencyPrimaryKeyColumns(requestEntry?['primaryKeyColumns']);

  return 'columns=${columns == null || columns.isEmpty ? '<all>' : columns.join(',')} '
      'ignored=${ignoredColumns == null || ignoredColumns.isEmpty ? '<none>' : ignoredColumns.join(',')} '
      'nullDefaults=${nullDefaults.isEmpty ? '<none>' : nullDefaults.keys.join(',')} '
      'pk=${primaryKeyColumns.isEmpty ? '<none>' : primaryKeyColumns.join(',')}';
}

List<List<T>> _consistencyChunkList<T>(List<T> items, int chunkSize) {
  if (items.isEmpty) {
    return <List<T>>[];
  }

  final chunks = <List<T>>[];
  for (var index = 0; index < items.length; index += chunkSize) {
    chunks.add(
      items.sublist(
        index,
        index + chunkSize > items.length ? items.length : index + chunkSize,
      ),
    );
  }
  return chunks;
}

class _ConsistencyRowFingerprint {
  const _ConsistencyRowFingerprint({
    required this.keyValues,
    required this.rowHash,
  });

  final Map<String, Object?> keyValues;
  final int rowHash;

  String get identity => _consistencyFingerprintIdentity(keyValues);
}

@visibleForTesting
class CentralRestaurantTableClearResult {
  const CentralRestaurantTableClearResult({
    required this.deletedOrders,
    required this.deletedArticles,
  });

  final int deletedOrders;
  final int deletedArticles;

  bool get deletedAny => deletedOrders > 0 || deletedArticles > 0;
}

@visibleForTesting
Future<CentralRestaurantTableClearResult>
    clearCentralSnapshotOwnedOrdersForAvailableRestaurantTable({
  required DatabaseProvider db,
  required String tableName,
  required int tableId,
  required Map<String, dynamic> row,
}) async {
  if (!_isAvailableCentralRestaurantTableRow(tableName, row)) {
    return const CentralRestaurantTableClearResult(
      deletedOrders: 0,
      deletedArticles: 0,
    );
  }

  final orderIds = await _centralSnapshotOwnedOrderIdsForRestaurantTable(
    db: db,
    tableId: tableId,
  );
  if (orderIds.isEmpty) {
    return const CentralRestaurantTableClearResult(
      deletedOrders: 0,
      deletedArticles: 0,
    );
  }

  var deletedArticles = 0;
  var deletedOrders = 0;
  for (final orderId in orderIds) {
    try {
      deletedArticles += await db.delete(
        'OrderArticle',
        where: '[Order] = ?',
        whereArgs: [orderId],
      );
    } catch (_) {}
    deletedOrders += await db.delete(
      'TableOrder',
      where: 'ID = ?',
      whereArgs: [orderId],
    );
  }

  return CentralRestaurantTableClearResult(
    deletedOrders: deletedOrders,
    deletedArticles: deletedArticles,
  );
}

Future<Set<int>> _centralSnapshotOwnedOrderIdsForRestaurantTable({
  required DatabaseProvider db,
  required int tableId,
}) async {
  final orderIds = <int>{};

  Future<void> addOrdersByWhere(
    String where,
    List<dynamic> whereArgs,
  ) async {
    try {
      final rows = await db.query(
        'TableOrder',
        where: where,
        whereArgs: whereArgs,
      );
      for (final row in rows) {
        final orderId = _parseCentralRowId(row['ID']);
        if (orderId != null) {
          orderIds.add(orderId);
        }
      }
    } catch (_) {}
  }

  await addOrdersByWhere('[Table] = ?', [tableId]);
  await addOrdersByWhere('TableId = ?', [tableId]);

  try {
    final subtableRows = await db.query(
      'RestaurantSubTable',
      where: 'ParentTableId = ?',
      whereArgs: [tableId],
    );
    for (final subtable in subtableRows) {
      final subtableId = _parseCentralRowId(subtable['ID']);
      if (subtableId != null) {
        await addOrdersByWhere('SubTableId = ?', [subtableId]);
      }
    }
  } catch (_) {}

  return orderIds;
}

dynamic _centralSnapshotValue(
  Map<String, dynamic> row,
  String key,
) {
  if (row.containsKey(key)) {
    return row[key];
  }
  final lowerKey = key.toLowerCase();
  for (final entry in row.entries) {
    if (entry.key.toLowerCase() == lowerKey) {
      return entry.value;
    }
  }
  return null;
}

int? _centralSnapshotInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}

double? _centralSnapshotDouble(dynamic value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '');
}

int? _centralSnapshotBoolBit(dynamic value) {
  if (value is bool) return value ? 1 : 0;
  final numeric = _centralSnapshotInt(value);
  if (numeric != null) return numeric == 0 ? 0 : 1;
  switch (value?.toString().trim().toLowerCase()) {
    case 'true':
      return 1;
    case 'false':
      return 0;
    default:
      return null;
  }
}

int _centralSnapshotEnumIndex(
  dynamic value,
  Map<String, int> names, {
  required int fallback,
}) {
  final numeric = _centralSnapshotInt(value);
  if (numeric != null) return numeric;
  return names[value?.toString().trim().toLowerCase()] ?? fallback;
}

List<Map<String, dynamic>> _centralSnapshotMaps(dynamic value) {
  if (value is! List) return const <Map<String, dynamic>>[];
  return value
      .whereType<Map>()
      .map(
        (row) => row.map(
          (key, entryValue) => MapEntry(key.toString(), entryValue),
        ),
      )
      .toList(growable: false);
}

Future<Set<String>?> _centralSnapshotValidColumns(
  DatabaseProvider db,
  String tableName,
) async {
  try {
    final rows = await db.rawQuery(
      'SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = ?',
      [tableName],
    );
    if (rows.isEmpty) return null;
    return rows.map((row) => row['COLUMN_NAME'].toString()).toSet();
  } catch (_) {
    return null;
  }
}

Future<int> _insertCentralSnapshotRow({
  required DatabaseProvider db,
  required String tableName,
  required Map<String, dynamic> row,
  required Set<String>? validColumns,
}) async {
  final filtered = Map<String, dynamic>.from(row);
  if (validColumns != null) {
    filtered.removeWhere((key, _) => !validColumns.contains(key));
  }
  if (filtered.isEmpty) {
    throw StateError('No persistable columns found for $tableName snapshot');
  }

  final explicitId = _centralSnapshotInt(filtered['ID']);
  if (explicitId == null) {
    return db.insert(tableName, filtered);
  }

  final columns = filtered.keys.map((column) => '[$column]').join(', ');
  final placeholders = List.filled(filtered.length, '?').join(', ');
  await db.rawQuery(
    'INSERT INTO [$tableName] ($columns) VALUES ($placeholders)',
    filtered.values.toList(),
  );
  return explicitId;
}

Map<String, dynamic> _centralTableOrderSnapshotRow({
  required Map<String, dynamic> order,
  required int tableId,
  required int? subtableId,
}) {
  return <String, dynamic>{
    'ID': _centralSnapshotInt(_centralSnapshotValue(order, 'ID')),
    'OrderNumber': _centralSnapshotValue(order, 'OrderNumber'),
    'Status': _centralSnapshotEnumIndex(
      _centralSnapshotValue(order, 'Status'),
      const {
        'draft': 0,
        'confirmed': 1,
        'inprogress': 2,
        'preparing': 2,
        'completed': 3,
        'ready': 3,
        'served': 4,
        'cancelled': 4,
      },
      fallback: 0,
    ),
    'Priority': _centralSnapshotEnumIndex(
      _centralSnapshotValue(order, 'Priority'),
      const {'low': 0, 'normal': 1, 'high': 2, 'urgent': 3},
      fallback: 0,
    ),
    'OrderDate': _centralSnapshotValue(order, 'OrderDate'),
    'EstimatedDeliveryTime':
        _centralSnapshotValue(order, 'EstimatedDeliveryTime'),
    'ActualDeliveryTime': _centralSnapshotValue(order, 'ActualDeliveryTime'),
    'ClientName': _centralSnapshotValue(order, 'ClientName'),
    'SpecialInstructions': _centralSnapshotValue(order, 'SpecialInstructions'),
    'TotalAmount':
        _centralSnapshotDouble(_centralSnapshotValue(order, 'TotalAmount')),
    'TaxAmount':
        _centralSnapshotDouble(_centralSnapshotValue(order, 'TaxAmount')),
    'DiscountAmount':
        _centralSnapshotDouble(_centralSnapshotValue(order, 'DiscountAmount')),
    'WaiterName': _centralSnapshotValue(order, 'WaiterName'),
    'CreatedAt': _centralSnapshotValue(order, 'CreatedAt'),
    'LastModified': _centralSnapshotValue(order, 'LastModified'),
    'KitchenTicketPrinted': _centralSnapshotBoolBit(
      _centralSnapshotValue(order, 'KitchenTicketPrinted'),
    ),
    'Table': tableId,
    'SubTableId': subtableId,
  };
}

Map<String, dynamic> _centralOrderArticleSnapshotRow({
  required Map<String, dynamic> article,
  required int orderId,
}) {
  return <String, dynamic>{
    'ID': _centralSnapshotInt(_centralSnapshotValue(article, 'ID')),
    'Order': orderId,
    'ArticleName': _centralSnapshotValue(article, 'ArticleName'),
    'DisplayName': _centralSnapshotValue(article, 'DisplayName'),
    'Quantity': _centralSnapshotInt(_centralSnapshotValue(article, 'Quantity')),
    'UnitPrice':
        _centralSnapshotDouble(_centralSnapshotValue(article, 'UnitPrice')),
    'OriginalPrice':
        _centralSnapshotDouble(_centralSnapshotValue(article, 'OriginalPrice')),
    'DiscountAmount': _centralSnapshotDouble(
      _centralSnapshotValue(article, 'DiscountAmount'),
    ),
    'TaxAmount':
        _centralSnapshotDouble(_centralSnapshotValue(article, 'TaxAmount')),
    'TaxRate':
        _centralSnapshotDouble(_centralSnapshotValue(article, 'TaxRate')),
    'TaxTypeId': _centralSnapshotValue(article, 'TaxTypeId'),
    'MenuItem': _centralSnapshotInt(_centralSnapshotValue(article, 'MenuItem')),
    'SpecialInstructions':
        _centralSnapshotValue(article, 'SpecialInstructions'),
    'Category': _centralSnapshotValue(article, 'Category'),
    'CategoryId':
        _centralSnapshotInt(_centralSnapshotValue(article, 'CategoryId')),
    'ImageUrl': _centralSnapshotValue(article, 'ImageUrl'),
    'Barcode': _centralSnapshotValue(article, 'Barcode'),
    'IsMenu': _centralSnapshotBoolBit(_centralSnapshotValue(article, 'IsMenu')),
    'ItemNo': _centralSnapshotInt(_centralSnapshotValue(article, 'ItemNo')),
    'AddedAt': _centralSnapshotValue(article, 'AddedAt'),
    'LastModifiedAt': _centralSnapshotValue(article, 'LastModifiedAt'),
    'MenuDetailsJson': _centralSnapshotValue(article, 'MenuDetailsJson'),
    'ModifiersJson': _centralSnapshotValue(article, 'ModifiersJson'),
    'DiscountType': _centralSnapshotValue(article, 'DiscountType'),
    'DiscountValue': _centralSnapshotDouble(
      _centralSnapshotValue(article, 'DiscountValue'),
    ),
    'WeightQuantity': _centralSnapshotDouble(
      _centralSnapshotValue(article, 'WeightQuantity'),
    ),
    'WeightUnitName': _centralSnapshotValue(article, 'WeightUnitName'),
    'WeightDecimals':
        _centralSnapshotInt(_centralSnapshotValue(article, 'WeightDecimals')),
    'WeightUnitPrice': _centralSnapshotDouble(
      _centralSnapshotValue(article, 'WeightUnitPrice'),
    ),
    'OrderGroup':
        _centralSnapshotInt(_centralSnapshotValue(article, 'OrderGroup')),
    'OrderGroupStatus': _centralSnapshotInt(
      _centralSnapshotValue(article, 'OrderGroupStatus'),
    ),
    'KitchenTicketPrinted': _centralSnapshotBoolBit(
      _centralSnapshotValue(article, 'KitchenTicketPrinted'),
    ),
    'KitchenTicketPrintedQuantity': _centralSnapshotInt(
      _centralSnapshotValue(article, 'KitchenTicketPrintedQuantity'),
    ),
  };
}

void _validateCentralSnapshotChildren(
  Map<String, dynamic> tableState,
  String ordersIntent,
) {
  if (!const {'replace', 'clear', 'unchanged'}.contains(ordersIntent)) {
    throw ArgumentError.value(ordersIntent, 'ordersIntent');
  }
  if (ordersIntent != 'replace') return;
  final orderIds = <int>{};
  final articleIds = <int>{};
  final subtableIds = <int>{};

  List<Map<String, dynamic>> rows(dynamic value, String field) {
    if (value is! List || value.any((row) => row is! Map)) {
      throw ArgumentError('Snapshot $field must be a list of rows');
    }
    return _centralSnapshotMaps(value);
  }

  void requireId(Map<String, dynamic> row, Set<int> ids, String field) {
    final id = _centralSnapshotInt(_centralSnapshotValue(row, 'ID'));
    if (id == null || id <= 0 || !ids.add(id)) {
      throw ArgumentError('Snapshot $field requires unique positive row IDs');
    }
  }

  void validateOrders(dynamic value) {
    for (final order in rows(value, 'Orders')) {
      requireId(order, orderIds, 'Orders');
      for (final article
          in rows(_centralSnapshotValue(order, 'OrderArticles'), 'OrderArticles')) {
        requireId(article, articleIds, 'OrderArticles');
      }
    }
  }

  final orders = _centralSnapshotValue(tableState, 'Orders');
  final subtables = _centralSnapshotValue(tableState, 'Subtables');
  if (orders == null && subtables == null) {
    throw ArgumentError('Replacement snapshot must include its children');
  }
  if (orders != null) validateOrders(orders);
  if (subtables != null) {
    for (final subtable in rows(subtables, 'Subtables')) {
      requireId(subtable, subtableIds, 'Subtables');
      validateOrders(_centralSnapshotValue(subtable, 'Orders'));
    }
  }
}

const _centralSyncNonIdKeyColumns = <String, String>{
  'ArticleCategoryLanguage': 'ArticleCategoryId',
  'ArticleGroupModifierLanguage': 'ArticleGroupModifierId',
  'ArticleModifierItemLanguage': 'ArticleModifierItemId',
  'StorePrinterDescriptor': 'SharedPrinterId',
};

({String where, List<dynamic> whereArgs}) _centralSyncRowIdentity({
  required String tableName,
  required int recordId,
  required Map<String, dynamic> values,
}) {
  final keyColumn = _centralSyncNonIdKeyColumns[tableName];
  if (keyColumn == null) {
    return (where: 'ID = ?', whereArgs: [recordId]);
  }
  if (tableName == 'StorePrinterDescriptor') {
    final printerId = _centralSnapshotValue(values, keyColumn)?.toString().trim();
    if (printerId == null || printerId.isEmpty) {
      throw StateError('$tableName requires $keyColumn');
    }
    return (where: '[$keyColumn] = ?', whereArgs: [printerId]);
  }
  final parentId = _centralSnapshotInt(
    _centralSnapshotValue(values, keyColumn),
  );
  final language = _centralSnapshotValue(values, 'Language')
      ?.toString().trim().toLowerCase();
  if (parentId == null || language == null || language.isEmpty) {
    throw StateError('$tableName requires $keyColumn and Language');
  }
  return (
    where: '[$keyColumn] = ? AND LOWER([Language]) = ?',
    whereArgs: [parentId, language],
  );
}

@visibleForTesting
Future<int> deleteCentralSyncRow({
  required DatabaseProvider db,
  required String tableName,
  required int recordId,
  required Map<String, dynamic> values,
}) {
  final identity = _centralSyncRowIdentity(
    tableName: tableName,
    recordId: recordId,
    values: values,
  );
  return db.delete(tableName, where: identity.where, whereArgs: identity.whereArgs);
}

@visibleForTesting
Future<int> updateCentralSyncRow({
  required DatabaseProvider db,
  required String tableName,
  required int recordId,
  required Map<String, dynamic> values,
}) async {
  final identity = _centralSyncRowIdentity(
    tableName: tableName,
    recordId: recordId,
    values: values,
  );
  final updated = await db.update(
    tableName,
    values,
    where: identity.where,
    whereArgs: identity.whereArgs,
  );
  if (updated <= 0 && isCentralStoreStateData(tableName)) {
    throw StateError(
      'Missing $tableName#$recordId; an authoritative row snapshot is required',
    );
  }
  return updated;
}

Future<T> withCentralReplicaRefresh<T>({
  required DatabaseProvider sourceDb,
  required DatabaseProvider targetDb,
  required Future<T> Function() refresh,
}) {
  return sourceDb.withTransaction(() => targetDb.withTransaction(refresh));
}

Future<((int, int), (int, int))> computeCentralReplicaTableChecksums({
  required DatabaseProvider sourceDb,
  required DatabaseProvider targetDb,
  required String tableName,
}) async {
  final sourceRows = await sourceDb.query(tableName);
  final targetRows = await targetDb.query(tableName);
  final sourceColumns = sourceRows
      .expand((row) => row.keys)
      .map((column) => column.toLowerCase())
      .toSet();
  final sourceChecksum = TableConsistencyChecksumCalculator.computeFromRows(
    sourceRows,
    includedColumns: sourceColumns,
  );
  final targetChecksum = TableConsistencyChecksumCalculator.computeFromRows(
    targetRows,
    includedColumns: sourceColumns,
  );
  return (
    (sourceChecksum.rowCount, sourceChecksum.checksum),
    (targetChecksum.rowCount, targetChecksum.checksum),
  );
}

@visibleForTesting
Future<List<String>> ensureCentralReplicaTableColumns({
  required DatabaseProvider sourceDb,
  required DatabaseProvider targetDb,
  required String tableName,
}) async {
  final sourceColumns = await sourceDb.rawQuery(
    'SELECT COLUMN_NAME, DATA_TYPE, CHARACTER_MAXIMUM_LENGTH, '
    'NUMERIC_PRECISION, NUMERIC_SCALE, DATETIME_PRECISION '
    'FROM INFORMATION_SCHEMA.COLUMNS '
    "WHERE TABLE_SCHEMA = 'dbo' AND TABLE_NAME = ?",
    [tableName],
  );
  final targetColumns = await targetDb.rawQuery(
    'SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS '
    "WHERE TABLE_SCHEMA = 'dbo' AND TABLE_NAME = ?",
    [tableName],
  );
  if (sourceColumns.isEmpty || targetColumns.isEmpty) {
    throw StateError('Missing replica table schema for $tableName');
  }
  final validColumns = targetColumns
      .map((column) => column['COLUMN_NAME'].toString())
      .toList();
  final validLower = validColumns.map((column) => column.toLowerCase()).toSet();
  for (final column in sourceColumns) {
    final name = column['COLUMN_NAME'].toString();
    if (validLower.contains(name.toLowerCase())) continue;
    final type = column['DATA_TYPE'].toString().toLowerCase();
    if (!RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(type)) {
      throw StateError('Invalid replica column type for $tableName.$name');
    }
    String parameter(String key) {
      final value = int.tryParse(column[key].toString());
      if (value == null || value < 0) {
        throw StateError('Missing replica column $key for $tableName.$name');
      }
      return value.toString();
    }
    var typeDefinition = '[$type]';
    if (const {'char', 'varchar', 'nchar', 'nvarchar', 'binary', 'varbinary'}
        .contains(type)) {
      final length = column['CHARACTER_MAXIMUM_LENGTH'].toString();
      typeDefinition += '(${length == '-1' ? 'max' : parameter('CHARACTER_MAXIMUM_LENGTH')})';
    } else if (type == 'decimal' || type == 'numeric') {
      typeDefinition += '(${parameter('NUMERIC_PRECISION')},${parameter('NUMERIC_SCALE')})';
    } else if (const {'datetime2', 'datetimeoffset', 'time'}.contains(type)) {
      typeDefinition += '(${parameter('DATETIME_PRECISION')})';
    }
    await targetDb.execute(buildSchemaColumnRepairSql(
      tableName: tableName,
      columnName: name,
      typeDefinition: typeDefinition,
    ));
    validColumns.add(name);
    validLower.add(name.toLowerCase());
    print('[CentralServerManager] Repaired replica column $tableName.$name');
  }
  return validColumns;
}

@visibleForTesting
Future<bool> centralReplicaTablesMatch({
  required DatabaseProvider sourceDb,
  required DatabaseProvider targetDb,
  required String tableName,
}) async {
  Future<bool> canonicalMatch() async {
    final checksums = await computeCentralReplicaTableChecksums(
      sourceDb: sourceDb,
      targetDb: targetDb,
      tableName: tableName,
    );
    return checksums.$1 == checksums.$2;
  }
  if (!sourceDb.isSqlServer || !targetDb.isSqlServer) return canonicalMatch();
  const databaseSql = 'SELECT DB_NAME() AS DatabaseName, '
      "CONVERT(nvarchar(128), SERVERPROPERTY('ServerName')) AS ServerName";
  final sourceInfo = (await sourceDb.rawQuery(databaseSql)).single;
  final targetInfo = (await targetDb.rawQuery(databaseSql)).single;
  if (sourceInfo['ServerName'] == null ||
      sourceInfo['ServerName'] != targetInfo['ServerName']) {
    return canonicalMatch();
  }
  const columnsSql = 'SELECT COLUMN_NAME, DATA_TYPE, CHARACTER_MAXIMUM_LENGTH, '
      'NUMERIC_PRECISION, NUMERIC_SCALE, DATETIME_PRECISION '
      'FROM INFORMATION_SCHEMA.COLUMNS '
      "WHERE TABLE_SCHEMA = 'dbo' AND TABLE_NAME = ? ORDER BY ORDINAL_POSITION";
  final sourceColumns = await sourceDb.rawQuery(columnsSql, [tableName]);
  final targetColumns = {
    for (final column in await targetDb.rawQuery(columnsSql, [tableName]))
      column['COLUMN_NAME'].toString().toLowerCase(): column,
  };
  const supportedTypes = {
    'bigint', 'int', 'smallint', 'tinyint', 'bit', 'decimal', 'numeric',
    'money', 'smallmoney', 'float', 'real', 'date', 'datetime', 'smalldatetime',
    'datetime2', 'time', 'uniqueidentifier',
    'char', 'varchar', 'nchar', 'nvarchar', 'binary', 'varbinary',
  };
  String quote(String identifier) => '[${identifier.replaceAll(']', ']]')}]';
  final projections = <String>[];
  for (final column in sourceColumns) {
    final name = column['COLUMN_NAME'].toString();
    final type = column['DATA_TYPE'].toString().toLowerCase();
    final target = targetColumns[name.toLowerCase()];
    if (target == null || !supportedTypes.contains(type) ||
        const ['DATA_TYPE', 'CHARACTER_MAXIMUM_LENGTH', 'NUMERIC_PRECISION',
          'NUMERIC_SCALE', 'DATETIME_PRECISION'].any(
          (key) => column[key]?.toString().toLowerCase() != target[key]?.toString().toLowerCase(),
        )) {
      return canonicalMatch();
    }
    final identifier = quote(name);
    projections.add(const {'char', 'varchar', 'nchar', 'nvarchar'}.contains(type)
        ? 'CONVERT(varbinary(max), CONVERT(nvarchar(max), $identifier))'
        : identifier);
  }
  if (projections.isEmpty) return canonicalMatch();
  final columns = projections.join(', ');
  String groupedRows(Object? databaseName) {
    if (databaseName is! String || databaseName.isEmpty) {
      throw StateError('Missing replica database name for $tableName');
    }
    return 'SELECT $columns, COUNT_BIG(*) FROM ${quote(databaseName)}.'
        '[dbo].${quote(tableName)} GROUP BY $columns';
  }
  final sourceRows = groupedRows(sourceInfo['DatabaseName']);
  final targetRows = groupedRows(targetInfo['DatabaseName']);
  final result = await sourceDb.rawQuery(
    'SELECT CASE WHEN EXISTS ($sourceRows EXCEPT $targetRows) '
    'OR EXISTS ($targetRows EXCEPT $sourceRows) '
    'THEN 0 ELSE 1 END AS TablesMatch',
  );
  final matches = int.tryParse(result.single['TablesMatch'].toString());
  if (matches != 0 && matches != 1) {
    throw StateError('Invalid replica comparison result for $tableName');
  }
  return matches == 1;
}

@visibleForTesting
Future<void> verifyCentralReplicaTables({
  required DatabaseProvider sourceDb,
  required DatabaseProvider targetDb,
  required List<String> tableNames,
  Set<String> setBasedCopiedTables = const <String>{},
}) async {
  for (final tableName in tableNames) {
    if (setBasedCopiedTables.contains(tableName)) continue;
    final matches = await centralReplicaTablesMatch(
      sourceDb: sourceDb,
      targetDb: targetDb,
      tableName: tableName,
    );
    if (!matches) {
      throw StateError('Control replica verification failed for $tableName');
    }
  }
}

@visibleForTesting
String? buildCentralReplicaBulkCopySql({
  required String sourceDatabaseName,
  required String tableName,
  required List<String> sourceColumns,
  required List<String> targetColumns,
}) {
  String quote(String identifier) =>
      '[${identifier.replaceAll(']', ']]')}]';

  final targetColumnsByLower = {
    for (final column in targetColumns) column.toLowerCase(): column,
  };
  final commonColumns = sourceColumns
      .where((column) => targetColumnsByLower.containsKey(column.toLowerCase()))
      .toList(growable: false);
  if (commonColumns.isEmpty) return null;

  final insertColumns = commonColumns
      .map((column) => quote(targetColumnsByLower[column.toLowerCase()]!))
      .join(', ');
  final selectColumns = commonColumns.map(quote).join(', ');
  return 'INSERT INTO [dbo].${quote(tableName)} ($insertColumns) '
      'SELECT $selectColumns FROM ${quote(sourceDatabaseName)}.'
      '[dbo].${quote(tableName)}';
}

Future<int> insertCentralReplicaRows({
  required DatabaseProvider db,
  required String tableName,
  required List<Map<String, dynamic>> rows,
  List<String>? validColumns,
}) async {
  if (rows.isEmpty) return 0;
  final columnsByLower = validColumns == null
      ? null
      : {for (final column in validColumns) column.toLowerCase(): column};

  return db.withTransaction(() async {
    final identityColumns = db.isSqlServer
        ? await db.rawQuery(
            'SELECT [name] FROM sys.identity_columns '
            'WHERE [object_id] = OBJECT_ID(?)',
            ['[dbo].[$tableName]'],
          )
        : const <Map<String, dynamic>>[];
    var identityEnabled = false;
    var inserted = 0;
    try {
      if (identityColumns.isNotEmpty) {
        try {
          await db.execute('SET IDENTITY_INSERT [$tableName] ON');
          identityEnabled = true;
        } catch (error) {
          throw StateError(
            'Failed enabling IDENTITY_INSERT for $tableName: $error',
          );
        }
      }

      for (final row in rows) {
        final filteredRow = columnsByLower != null
            ? Map<String, dynamic>.fromEntries(
                row.entries
                    .where((entry) => columnsByLower.containsKey(entry.key.toLowerCase()))
                    .map((entry) => MapEntry(
                          columnsByLower[entry.key.toLowerCase()]!,
                          entry.value,
                        )),
              )
            : Map<String, dynamic>.from(row);
        if (filteredRow.isEmpty) continue;

        final columns = filteredRow.keys.map((column) => '[$column]').join(', ');
        final placeholders = List.filled(filteredRow.length, '?').join(', ');
        try {
          await db.rawQuery(
            'INSERT INTO [$tableName] ($columns) VALUES ($placeholders)',
            filteredRow.values.toList(),
          );
          inserted++;
        } catch (error) {
          throw StateError('Failed inserting replica row for $tableName: $error');
        }
      }
      return inserted;
    } finally {
      if (identityEnabled) {
        await db.execute('SET IDENTITY_INSERT [$tableName] OFF');
      }
    }
  });
}

DeviceAuthenticatedCallback createControlReplicaAuthenticationHandler({
  required Future<void> Function({
    required String controlTermId,
    required String sourceStoreId,
    required List<String> tables,
  }) synchronizeReplica,
}) {
  return (deviceId, {storeId, keyType}) async {
    if (keyType != 'aplicacion_control' ||
        storeId == null ||
        storeId.isEmpty) {
      return;
    }
    await synchronizeReplica(
      controlTermId: deviceId,
      sourceStoreId: storeId,
      tables: kControlReplicaTables,
    );
  };
}

@visibleForTesting
Future<void> persistCentralAuthoritativeTableSnapshotChildren({
  required DatabaseProvider db,
  required int tableId,
  required Map<String, dynamic> tableState,
  required String ordersIntent,
}) async {
  _validateCentralSnapshotChildren(tableState, ordersIntent);
  if (ordersIntent == 'unchanged') return;

  final existingSubtables = await db.query(
    'RestaurantSubTable',
    where: 'ParentTableId = ?',
    whereArgs: [tableId],
  );
  final existingOrderIds =
      await _centralSnapshotOwnedOrderIdsForRestaurantTable(
    db: db,
    tableId: tableId,
  );
  for (final orderId in existingOrderIds) {
    await db.delete(
      'OrderArticle',
      where: '[Order] = ?',
      whereArgs: [orderId],
    );
    await db.delete('TableOrder', where: 'ID = ?', whereArgs: [orderId]);
  }

  if (ordersIntent == 'clear') return;
  if (ordersIntent != 'replace') {
    throw ArgumentError.value(ordersIntent, 'ordersIntent');
  }

  for (final subtable in existingSubtables) {
    final subtableId = _centralSnapshotInt(subtable['ID']);
    if (subtableId != null) {
      await db.delete(
        'RestaurantSubTable',
        where: 'ID = ?',
        whereArgs: [subtableId],
      );
    }
  }

  final subtableColumns =
      await _centralSnapshotValidColumns(db, 'RestaurantSubTable');
  final incomingSubtables =
      _centralSnapshotMaps(_centralSnapshotValue(tableState, 'Subtables'));
  final subtableIds = <Map<String, dynamic>, int>{};
  if (incomingSubtables.any(
    (subtable) =>
        _centralSnapshotInt(_centralSnapshotValue(subtable, 'ID')) != null,
  )) {
    await db.execute('SET IDENTITY_INSERT [RestaurantSubTable] ON');
  }
  try {
    for (final subtable in incomingSubtables) {
      final row = <String, dynamic>{
        'ID': _centralSnapshotInt(_centralSnapshotValue(subtable, 'ID')),
        'TableNumber':
            _centralSnapshotInt(_centralSnapshotValue(subtable, 'TableNumber')),
        'TableName': _centralSnapshotValue(subtable, 'TableName'),
        'Status': _centralSnapshotEnumIndex(
          _centralSnapshotValue(subtable, 'Status'),
          const {'available': 0, 'occupied': 1, 'reserved': 2, 'dirty': 3},
          fallback: 0,
        ),
        'BillAmount': _centralSnapshotDouble(
          _centralSnapshotValue(subtable, 'BillAmount'),
        ),
        'ParentTableId': tableId,
        'SubtableNumber': _centralSnapshotInt(
          _centralSnapshotValue(subtable, 'SubtableNumber'),
        ),
        'AssignedServer': _centralSnapshotValue(subtable, 'AssignedServer'),
        'CurrentGuests': _centralSnapshotInt(
          _centralSnapshotValue(subtable, 'CurrentGuests'),
        ),
        'CurrentOrderId': _centralSnapshotInt(
          _centralSnapshotValue(subtable, 'CurrentOrderId'),
        ),
        'PaymentStatus': _centralSnapshotEnumIndex(
          _centralSnapshotValue(subtable, 'PaymentStatus'),
          const {'pending': 0, 'partial': 1, 'paid': 2, 'cancelled': 3},
          fallback: 0,
        ),
        'OccupiedSince': _centralSnapshotValue(subtable, 'OccupiedSince'),
        'KitchenNote': _centralSnapshotValue(subtable, 'KitchenNote'),
        'BlockedByTERMId': _centralSnapshotValue(subtable, 'BlockedByTERMId'),
        'BlockedAt': _centralSnapshotValue(subtable, 'BlockedAt'),
        'ModifiedSince': DateTime.now().toIso8601String(),
      };
      subtableIds[subtable] = await _insertCentralSnapshotRow(
        db: db,
        tableName: 'RestaurantSubTable',
        row: row,
        validColumns: subtableColumns,
      );
    }
  } finally {
    if (incomingSubtables.any(
      (subtable) =>
          _centralSnapshotInt(_centralSnapshotValue(subtable, 'ID')) != null,
    )) {
      await db.execute('SET IDENTITY_INSERT [RestaurantSubTable] OFF');
    }
  }

  final pendingOrders = <({Map<String, dynamic> order, int? subtableId})>[
    for (final order
        in _centralSnapshotMaps(_centralSnapshotValue(tableState, 'Orders')))
      (order: order, subtableId: null),
    for (final subtable in incomingSubtables)
      for (final order
          in _centralSnapshotMaps(_centralSnapshotValue(subtable, 'Orders')))
        (order: order, subtableId: subtableIds[subtable]),
  ];
  final orderColumns = await _centralSnapshotValidColumns(db, 'TableOrder');
  final insertedOrders = <({Map<String, dynamic> order, int orderId})>[];
  if (pendingOrders.any(
    (entry) =>
        _centralSnapshotInt(_centralSnapshotValue(entry.order, 'ID')) != null,
  )) {
    await db.execute('SET IDENTITY_INSERT [TableOrder] ON');
  }
  try {
    for (final entry in pendingOrders) {
      final orderId = await _insertCentralSnapshotRow(
        db: db,
        tableName: 'TableOrder',
        row: _centralTableOrderSnapshotRow(
          order: entry.order,
          tableId: tableId,
          subtableId: entry.subtableId,
        ),
        validColumns: orderColumns,
      );
      insertedOrders.add((order: entry.order, orderId: orderId));
    }
  } finally {
    if (pendingOrders.any(
      (entry) =>
          _centralSnapshotInt(_centralSnapshotValue(entry.order, 'ID')) != null,
    )) {
      await db.execute('SET IDENTITY_INSERT [TableOrder] OFF');
    }
  }

  final articleColumns = await _centralSnapshotValidColumns(db, 'OrderArticle');
  final hasExplicitArticleIds = insertedOrders.any(
    (entry) => _centralSnapshotMaps(
      _centralSnapshotValue(entry.order, 'OrderArticles'),
    ).any(
      (article) =>
          _centralSnapshotInt(_centralSnapshotValue(article, 'ID')) != null,
    ),
  );
  if (hasExplicitArticleIds) {
    await db.execute('SET IDENTITY_INSERT [OrderArticle] ON');
  }
  try {
    for (final entry in insertedOrders) {
      final articles = _centralSnapshotMaps(
        _centralSnapshotValue(entry.order, 'OrderArticles'),
      );
      for (final article in articles) {
        await _insertCentralSnapshotRow(
          db: db,
          tableName: 'OrderArticle',
          row: _centralOrderArticleSnapshotRow(
            article: article,
            orderId: entry.orderId,
          ),
          validColumns: articleColumns,
        );
      }
    }
  } finally {
    if (hasExplicitArticleIds) {
      await db.execute('SET IDENTITY_INSERT [OrderArticle] OFF');
    }
  }
}

bool _isAvailableCentralRestaurantTableRow(
  String tableName,
  Map<String, dynamic> row,
) {
  if (tableName != 'RestaurantTable') {
    return false;
  }
  final status = row['Status'] ?? row['status'];
  if (status == null) {
    return false;
  }
  if (status is num) {
    return status.toInt() == 0;
  }
  final normalized = status.toString().trim().toLowerCase();
  final numericStatus = int.tryParse(normalized);
  if (numericStatus != null) {
    return numericStatus == 0;
  }
  return normalized == 'available';
}

int? _parseCentralRowId(dynamic value) {
  if (value is int) {
    return value;
  }
  return int.tryParse(value?.toString() ?? '');
}

@visibleForTesting
class ConsistencyTableDeltaPlan {
  const ConsistencyTableDeltaPlan({
    required this.useDelta,
    required this.reason,
    required this.primaryKeyColumns,
    required this.upsertRows,
    required this.deletedKeys,
    required this.clientFingerprintCount,
    required this.centralFingerprintCount,
  });

  final bool useDelta;
  final String reason;
  final List<String> primaryKeyColumns;
  final List<Map<String, dynamic>> upsertRows;
  final List<Map<String, Object?>> deletedKeys;
  final int clientFingerprintCount;
  final int centralFingerprintCount;

  String get mode => useDelta ? 'delta' : 'replace';

  List<String> sampleUpsertKeys({int limit = 3}) {
    return upsertRows.take(limit).map((row) {
      final keyValues =
          _consistencyExtractPrimaryKeyValues(row, primaryKeyColumns);
      return keyValues == null
          ? '<missing-pk>'
          : _consistencyFingerprintIdentity(keyValues);
    }).toList(growable: false);
  }

  List<String> sampleDeletedKeys({int limit = 3}) {
    return deletedKeys
        .take(limit)
        .map(_consistencyFingerprintIdentity)
        .toList(growable: false);
  }

  Map<String, dynamic> toMismatchMetadata() => {
        'resyncMode': mode,
        'resyncReason': reason,
        if (primaryKeyColumns.isNotEmpty)
          'primaryKeyColumns': primaryKeyColumns,
        'upsertRowCount': upsertRows.length,
        'deletedRowCount': deletedKeys.length,
      };
}

@visibleForTesting
ConsistencyTableDeltaPlan planConsistencyTableDelta({
  required List<Map<String, dynamic>> centralRows,
  required Map<String, dynamic>? requestEntry,
}) {
  final primaryKeyColumns =
      _consistencyPrimaryKeyColumns(requestEntry?['primaryKeyColumns']);
  if (primaryKeyColumns.isEmpty) {
    return const ConsistencyTableDeltaPlan(
      useDelta: false,
      reason: 'missing_client_primary_keys',
      primaryKeyColumns: <String>[],
      upsertRows: <Map<String, dynamic>>[],
      deletedKeys: <Map<String, Object?>>[],
      clientFingerprintCount: 0,
      centralFingerprintCount: 0,
    );
  }

  final clientFingerprints = <_ConsistencyRowFingerprint>[];
  final rawClientFingerprints = requestEntry?['rowFingerprints'];
  if (rawClientFingerprints is List) {
    for (final entry in rawClientFingerprints) {
      if (entry is! Map) {
        return ConsistencyTableDeltaPlan(
          useDelta: false,
          reason: 'invalid_client_row_fingerprint_entry',
          primaryKeyColumns: primaryKeyColumns,
          upsertRows: const <Map<String, dynamic>>[],
          deletedKeys: const <Map<String, Object?>>[],
          clientFingerprintCount: clientFingerprints.length,
          centralFingerprintCount: 0,
        );
      }

      final rawKey = entry['key'];
      if (rawKey is! Map) {
        return ConsistencyTableDeltaPlan(
          useDelta: false,
          reason: 'missing_client_row_fingerprint_key',
          primaryKeyColumns: primaryKeyColumns,
          upsertRows: const <Map<String, dynamic>>[],
          deletedKeys: const <Map<String, Object?>>[],
          clientFingerprintCount: clientFingerprints.length,
          centralFingerprintCount: 0,
        );
      }

      final keyValues = <String, Object?>{};
      rawKey.forEach((key, value) {
        keyValues[key.toString()] = value;
      });
      final orderedKeyValues = _consistencyCanonicalizeKeyValues(keyValues);
      final rowHash = (entry['rowHash'] as num?)?.toInt() ??
          int.tryParse(entry['rowHash']?.toString() ?? '');
      if (rowHash == null) {
        return ConsistencyTableDeltaPlan(
          useDelta: false,
          reason: 'invalid_client_row_hash',
          primaryKeyColumns: primaryKeyColumns,
          upsertRows: const <Map<String, dynamic>>[],
          deletedKeys: const <Map<String, Object?>>[],
          clientFingerprintCount: clientFingerprints.length,
          centralFingerprintCount: 0,
        );
      }

      clientFingerprints.add(
        _ConsistencyRowFingerprint(
          keyValues: orderedKeyValues,
          rowHash: rowHash,
        ),
      );
    }
  }

  final clientByIdentity = <String, _ConsistencyRowFingerprint>{};
  for (final fingerprint in clientFingerprints) {
    final identity = fingerprint.identity;
    if (clientByIdentity.containsKey(identity)) {
      return ConsistencyTableDeltaPlan(
        useDelta: false,
        reason: 'duplicate_client_primary_key',
        primaryKeyColumns: primaryKeyColumns,
        upsertRows: const <Map<String, dynamic>>[],
        deletedKeys: const <Map<String, Object?>>[],
        clientFingerprintCount: clientFingerprints.length,
        centralFingerprintCount: 0,
      );
    }
    clientByIdentity[identity] = fingerprint;
  }

  if (clientFingerprints.isEmpty &&
      ((requestEntry?['rowCount'] as num?)?.toInt() ?? 0) > 0) {
    return ConsistencyTableDeltaPlan(
      useDelta: false,
      reason: 'missing_client_row_fingerprints',
      primaryKeyColumns: primaryKeyColumns,
      upsertRows: const <Map<String, dynamic>>[],
      deletedKeys: const <Map<String, Object?>>[],
      clientFingerprintCount: 0,
      centralFingerprintCount: 0,
    );
  }

  final centralByIdentity = <String, _ConsistencyRowFingerprint>{};
  final centralRowsByIdentity = <String, Map<String, dynamic>>{};
  for (final row in centralRows) {
    final keyValues = _consistencyExtractPrimaryKeyValues(
      row,
      primaryKeyColumns,
    );
    if (keyValues == null) {
      return ConsistencyTableDeltaPlan(
        useDelta: false,
        reason: 'central_row_missing_primary_key',
        primaryKeyColumns: primaryKeyColumns,
        upsertRows: const <Map<String, dynamic>>[],
        deletedKeys: const <Map<String, Object?>>[],
        clientFingerprintCount: clientFingerprints.length,
        centralFingerprintCount: centralByIdentity.length,
      );
    }

    final identity = _consistencyFingerprintIdentity(keyValues);
    if (centralByIdentity.containsKey(identity)) {
      return ConsistencyTableDeltaPlan(
        useDelta: false,
        reason: 'duplicate_central_primary_key',
        primaryKeyColumns: primaryKeyColumns,
        upsertRows: const <Map<String, dynamic>>[],
        deletedKeys: const <Map<String, Object?>>[],
        clientFingerprintCount: clientFingerprints.length,
        centralFingerprintCount: centralByIdentity.length,
      );
    }

    centralByIdentity[identity] = _ConsistencyRowFingerprint(
      keyValues: keyValues,
      rowHash: _consistencyRowHash(row, requestEntry),
    );
    centralRowsByIdentity[identity] = row;
  }

  final upsertRows = <Map<String, dynamic>>[];
  for (final entry in centralByIdentity.entries) {
    final clientFingerprint = clientByIdentity[entry.key];
    if (clientFingerprint == null ||
        clientFingerprint.rowHash != entry.value.rowHash) {
      upsertRows.add(centralRowsByIdentity[entry.key]!);
    }
  }

  final deletedKeys = <Map<String, Object?>>[];
  for (final entry in clientByIdentity.entries) {
    if (!centralByIdentity.containsKey(entry.key)) {
      deletedKeys.add(entry.value.keyValues);
    }
  }

  if (upsertRows.isEmpty &&
      deletedKeys.isEmpty &&
      (clientByIdentity.isNotEmpty || centralByIdentity.isNotEmpty)) {
    return ConsistencyTableDeltaPlan(
      useDelta: false,
      reason: 'row_fingerprints_match_but_table_checksum_differs',
      primaryKeyColumns: primaryKeyColumns,
      upsertRows: const <Map<String, dynamic>>[],
      deletedKeys: const <Map<String, Object?>>[],
      clientFingerprintCount: clientByIdentity.length,
      centralFingerprintCount: centralByIdentity.length,
    );
  }

  return ConsistencyTableDeltaPlan(
    useDelta: true,
    reason: 'row_fingerprint_delta',
    primaryKeyColumns: primaryKeyColumns,
    upsertRows: List<Map<String, dynamic>>.unmodifiable(upsertRows),
    deletedKeys: List<Map<String, Object?>>.unmodifiable(deletedKeys),
    clientFingerprintCount: clientByIdentity.length,
    centralFingerprintCount: centralByIdentity.length,
  );
}

class ClientMigrationStatus {
  final String clientId;
  final int migrationCount;
  final int latestVersion;
  final String latestDescription;
  final DateTime? updatedAt;

  const ClientMigrationStatus({
    required this.clientId,
    required this.migrationCount,
    required this.latestVersion,
    required this.latestDescription,
    required this.updatedAt,
  });

  bool get hasCachedMigrations => migrationCount > 0;
}

/// Main orchestrator for the Central server.
/// Manages client registration, database creation, and sync server lifecycle.
class CentralServerManager {
  static const String _processedSyncRequestTable = 'ProcessedSyncRequests';
  static const String _downstreamSyncOutboxTable =
      'CentralDownstreamSyncOutbox';
  static const String _downstreamTaskReferenceMaster = 'reference_master';
  static const String _downstreamTaskTransactionalMaster =
      'transactional_master';
  static const String _downstreamTaskReferenceFanout = 'reference_fanout';
  static const String _downstreamTaskReferencePropagation =
      'reference_propagation';
  static const Duration _downstreamOutboxRetryInterval = Duration(seconds: 10);

  final DatabaseProvider _centralDb;
  final ClientRepository _clientRepo;
  final DatabaseManager _dbManager;
  final RestApiKeyRepository _restApiKeyRepo;
  final ConnectionApiKeyRepository _connectionApiKeyRepo;
  final String _baseConnectionString;
  final RemoteTpvAuthService _remoteTpvAuthService;
  final Map<String, ClientSyncServer> _syncServers = {};
  final Map<int, ClientSyncPortMultiplexer> _portMultiplexers = {};

  /// Remote Support relay server (ports 9900–9999).
  final RemoteSupportRelay _relayServer = RemoteSupportRelay();

  /// Whether the relay is running and on which port.
  bool get isRelayRunning => _relayServer.isRunning;
  int? get relayPort => _relayServer.port;
  int get relayActiveSessions => _relayServer.activeSessions;
  int get relayWaitingSessions => _relayServer.waitingSessions;

  /// Per-client lock to serialise initial sync batch processing.
  /// SQL Server only allows IDENTITY_INSERT ON for one table at a time
  /// per session, so concurrent batch processing causes silent failures.
  final Map<String, Future<void>> _syncLocks = {};
  final Map<DatabaseProvider, SqlLiveCaptureStore> _liveCaptureStores = {};
  final Map<DatabaseProvider, CentralTableSnapshotCommitter>
      _snapshotCommitters = {};
  Timer? _downstreamOutboxRetryTimer;
  bool _isDrainingDownstreamOutbox = false;

  CentralServerManager({
    required DatabaseProvider centralDb,
    required ClientRepository clientRepo,
    required DatabaseManager dbManager,
    required RestApiKeyRepository restApiKeyRepo,
    required ConnectionApiKeyRepository connectionApiKeyRepo,
    required String baseConnectionString,
    required RemoteTpvAuthService remoteTpvAuthService,
  })  : _centralDb = centralDb,
        _clientRepo = clientRepo,
        _dbManager = dbManager,
        _restApiKeyRepo = restApiKeyRepo,
        _connectionApiKeyRepo = connectionApiKeyRepo,
        _baseConnectionString = baseConnectionString,
        _remoteTpvAuthService = remoteTpvAuthService;

  /// Initializes the central server schema
  Future<void> initialize() async {
    // Ensure CentralClients table exists
    try {
      await _centralDb.execute('''
        IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'CentralClients')
        CREATE TABLE [dbo].[CentralClients] (
          [ID] [int] IDENTITY(1,1) NOT NULL PRIMARY KEY,
          [ClientId] [nvarchar](100) NOT NULL,
          [Port] [int] NOT NULL,
          [DatabaseName] [nvarchar](200) NOT NULL,
          [STOREId] [nvarchar](100) NULL,
          [DisplayName] [nvarchar](200) NULL,
          [IsActive] [bit] NOT NULL DEFAULT 1,
          [CreatedAt] [datetime] NOT NULL DEFAULT GETDATE(),
          [LastConnectedAt] [datetime] NULL,
          [LastSyncAt] [datetime] NULL,
          [Notes] [nvarchar](1000) NULL,
          [ArticlesManagedByCentral] [bit] NOT NULL DEFAULT 0,
          CONSTRAINT [UQ_CentralClients_ClientId] UNIQUE ([ClientId])
        )
      ''');
    } catch (e) {
      // Table might already exist
      print('[CentralServerManager] CentralClients table check: $e');
    }

    // Migrate: add STOREId column if missing
    try {
      await _centralDb.execute('''
        IF NOT EXISTS (
          SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
          WHERE TABLE_NAME = 'CentralClients' AND COLUMN_NAME = 'STOREId'
        )
        ALTER TABLE [dbo].[CentralClients]
          ADD [STOREId] [nvarchar](100) NULL
      ''');
    } catch (e) {
      print('[CentralServerManager] STOREId migration: $e');
    }

    // Migrate: add ArticlesManagedByCentral column if missing
    try {
      await _centralDb.execute('''
        IF NOT EXISTS (
          SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
          WHERE TABLE_NAME = 'CentralClients' AND COLUMN_NAME = 'ArticlesManagedByCentral'
        )
        ALTER TABLE [dbo].[CentralClients]
          ADD [ArticlesManagedByCentral] [bit] NOT NULL DEFAULT 0
      ''');
    } catch (e) {
      print('[CentralServerManager] ArticlesManagedByCentral migration: $e');
    }

    // Migrate: enforce client id uniqueness so database names and key ownership
    // remain unambiguous. Ports are intentionally not unique: one listener can
    // multiplex multiple clients and route by the presented API key.
    try {
      await _centralDb.execute('''
        IF NOT EXISTS (
          SELECT * FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS
          WHERE TABLE_NAME = 'CentralClients' AND CONSTRAINT_NAME = 'UQ_CentralClients_ClientId'
        )
        ALTER TABLE [dbo].[CentralClients]
          ADD CONSTRAINT [UQ_CentralClients_ClientId] UNIQUE ([ClientId])
      ''');
    } catch (e) {
      print('[CentralServerManager] ClientId uniqueness migration: $e');
    }

    try {
      await _centralDb.execute('''
        IF EXISTS (
          SELECT * FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS
          WHERE TABLE_NAME = 'CentralClients' AND CONSTRAINT_NAME = 'UQ_CentralClients_Port'
        )
        ALTER TABLE [dbo].[CentralClients]
          DROP CONSTRAINT [UQ_CentralClients_Port]
      ''');
    } catch (e) {
      print('[CentralServerManager] Port multiplexing migration: $e');
    }

    // Migrate: make ApiKey column nullable (or drop) for existing tables
    try {
      await _centralDb.execute('''
        IF EXISTS (
          SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
          WHERE TABLE_NAME = 'CentralClients' AND COLUMN_NAME = 'ApiKey'
            AND IS_NULLABLE = 'NO'
        )
        ALTER TABLE [dbo].[CentralClients]
          ALTER COLUMN [ApiKey] [nvarchar](256) NULL
      ''');
    } catch (e) {
      print('[CentralServerManager] ApiKey nullable migration: $e');
    }

    // Ensure REST API key tables exist
    await _restApiKeyRepo.ensureTables();

    await _remoteTpvAuthService.ensureTables();

    // Ensure Connection API key table exists
    await _connectionApiKeyRepo.ensureTables();

    // Ensure ConnectionLog table exists
    try {
      await _centralDb.execute('''
        IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ConnectionLog')
        CREATE TABLE [dbo].[ConnectionLog] (
          [ID] [int] IDENTITY(1,1) NOT NULL PRIMARY KEY,
          [ClientId] [nvarchar](100) NOT NULL,
          [ConnectedAt] [datetime] NOT NULL DEFAULT GETDATE(),
          [DisconnectedAt] [datetime] NULL,
          [RemoteAddress] [nvarchar](100) NULL,
          [DeviceId] [nvarchar](100) NULL,
          [Status] [nvarchar](50) NULL
        )
      ''');
    } catch (e) {
      print('[CentralServerManager] ConnectionLog table check: $e');
    }

    // Cache the latest migration catalogue received per client so Central can
    // re-apply it to existing replicas on startup and for offline stores.
    try {
      await _centralDb.execute('''
        IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'KnownClientMigrations')
        CREATE TABLE [dbo].[KnownClientMigrations] (
          [ClientId] [nvarchar](100) NOT NULL,
          [Version] [int] NOT NULL,
          [Description] [nvarchar](500) NOT NULL,
          [Sql] [nvarchar](max) NOT NULL,
          [SqlHash] [nvarchar](64) NOT NULL,
          [UpdatedAt] [datetime2] NOT NULL DEFAULT GETDATE(),
          CONSTRAINT [PK_KnownClientMigrations] PRIMARY KEY ([ClientId], [Version])
        )
      ''');
    } catch (e) {
      print('[CentralServerManager] KnownClientMigrations table check: $e');
    }

    try {
      await _centralDb.execute('''
        IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = '$_processedSyncRequestTable')
        CREATE TABLE [dbo].[$_processedSyncRequestTable] (
          [ClientId] [nvarchar](100) NOT NULL,
          [StoreId] [nvarchar](100) NOT NULL,
          [DeviceId] [nvarchar](100) NOT NULL,
          [RequestId] [nvarchar](255) NOT NULL,
          [TableName] [nvarchar](255) NOT NULL,
          [PayloadHash] [nvarchar](64) NULL,
          [AcknowledgedChangeLogIdsJson] [nvarchar](max) NULL,
          [Applied] [int] NOT NULL DEFAULT 0,
          [Failed] [int] NOT NULL DEFAULT 0,
          [Error] [nvarchar](1000) NULL,
          [UpdatedAt] [nvarchar](64) NOT NULL,
          CONSTRAINT [PK_$_processedSyncRequestTable]
            PRIMARY KEY ([ClientId], [StoreId], [DeviceId], [RequestId], [TableName])
        )
      ''');
    } catch (e) {
      print('[CentralServerManager] ProcessedSyncRequests table check: $e');
    }
    try {
      await _centralDb.execute('''
        IF NOT EXISTS (
          SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
          WHERE TABLE_NAME = '$_processedSyncRequestTable'
            AND COLUMN_NAME = 'PayloadHash'
        )
        ALTER TABLE [dbo].[$_processedSyncRequestTable]
          ADD [PayloadHash] [nvarchar](64) NULL
      ''');
    } catch (e) {
      print(
          '[CentralServerManager] ProcessedSyncRequests payload hash migration: $e');
    }

    await _ensureDownstreamSyncOutboxSchema();
    _startDownstreamOutboxRetryLoop();
  }

  /// Registers a new client: creates DB and starts sync server
  Future<CentralClient> registerClient({
    required String clientId,
    required int port,
    String? displayName,
    String? notes,
  }) async {
    // Validate uniqueness
    if (!await _clientRepo.isClientIdUnique(clientId)) {
      throw Exception('Client ID "$clientId" already exists');
    }
    final dbName =
        '${clientId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}-$port';

    // Create client record (no API key — keys are added later via Edit dialog)
    final client = CentralClient(
      clientId: clientId,
      port: port,
      databaseName: dbName,
      displayName: displayName,
      notes: notes,
    );

    final id = await _clientRepo.create(client);
    client.id = id;

    // Per-terminal databases are created on-demand when devices connect

    // Start sync server for this client
    await _startSyncServerForClient(client);

    print('[CentralServerManager] Registered client "$clientId" on port $port');
    return client;
  }

  /// Updates an existing client
  Future<void> updateClient(CentralClient client) async {
    final previous =
        client.id == null ? null : await _clientRepo.getById(client.id!);

    // Validate uniqueness (excluding self)
    if (!await _clientRepo.isClientIdUnique(
      client.clientId,
      excludeId: client.id,
    )) {
      throw Exception('Client ID "${client.clientId}" already exists');
    }
    await _clientRepo.update(client);

    if (previous == null) {
      return;
    }

    final routeChanged = previous.clientId != client.clientId ||
        previous.port != client.port ||
        previous.isActive != client.isActive;

    if (routeChanged) {
      await _stopSyncServerForClient(previous.clientId);
      if (client.isActive) {
        await _startSyncServerForClient(client);
      }
      return;
    }

    final runningServer = _syncServers[client.clientId];
    if (runningServer != null && runningServer.isRunning) {
      runningServer.articlesManagedByCentral = client.articlesManagedByCentral;
    }
  }

  /// Deletes a client and stops its sync server
  Future<void> deleteClient(int id) async {
    final client = await _clientRepo.getById(id);
    if (client == null) return;

    // Stop sync server
    await _stopSyncServerForClient(client.clientId);

    // Delete client record
    await _clientRepo.delete(id);

    print('[CentralServerManager] Deleted client "${client.clientId}"');
  }

  /// Gets all registered clients
  Future<List<CentralClient>> getClients() async {
    return await _clientRepo.getAll();
  }

  Future<List<RemoteTpvUser>> getRemoteTpvUsers(String clientId) {
    return _remoteTpvAuthService.getUsersForClient(
      clientId,
      includeUnassigned: true,
    );
  }

  Future<RemoteTpvUser> createRemoteTpvUser({
    required String username,
    required String displayName,
    required String password,
    required String clientId,
    required Iterable<String> storeIds,
    required Iterable<String> permissions,
    bool isActive = true,
  }) {
    return _remoteTpvAuthService.createUser(
      username: username,
      displayName: displayName,
      password: password,
      clientId: clientId,
      storeIds: storeIds,
      permissions: permissions,
      isActive: isActive,
    );
  }

  Future<RemoteTpvUser> updateRemoteTpvUser({
    required int userId,
    required String username,
    required String displayName,
    required String clientId,
    required Iterable<String> storeIds,
    required Iterable<String> permissions,
    String? password,
    bool isActive = true,
  }) {
    return _remoteTpvAuthService.updateUser(
      userId: userId,
      username: username,
      displayName: displayName,
      clientId: clientId,
      storeIds: storeIds,
      permissions: permissions,
      password: password,
      isActive: isActive,
    );
  }

  /// Gets a client by ID
  Future<CentralClient?> getClient(int id) async {
    return await _clientRepo.getById(id);
  }

  Future<Map<String, ClientMigrationStatus>> getMigrationStatusSummaries({
    List<String>? clientIds,
  }) async {
    final rows = await _centralDb.rawQuery('''
      WITH LatestMigration AS (
        SELECT
          [ClientId],
          [Version],
          [Description],
          [UpdatedAt],
          ROW_NUMBER() OVER (
            PARTITION BY [ClientId]
            ORDER BY [Version] DESC, [UpdatedAt] DESC
          ) AS [RowNum]
        FROM [dbo].[KnownClientMigrations]
      )
      SELECT
        summary.[ClientId],
        summary.[MigrationCount],
        summary.[LatestVersion],
        latest.[Description] AS [LatestDescription],
        latest.[UpdatedAt]
      FROM (
        SELECT
          [ClientId],
          COUNT(*) AS [MigrationCount],
          MAX([Version]) AS [LatestVersion]
        FROM [dbo].[KnownClientMigrations]
        GROUP BY [ClientId]
      ) summary
      LEFT JOIN LatestMigration latest
        ON latest.[ClientId] = summary.[ClientId]
       AND latest.[RowNum] = 1
      ORDER BY summary.[ClientId] ASC
    ''');

    final allowedClientIds = clientIds?.toSet();
    final summaries = <String, ClientMigrationStatus>{};

    for (final row in rows) {
      final clientId = row['ClientId']?.toString() ?? '';
      if (clientId.isEmpty) {
        continue;
      }
      if (allowedClientIds != null && !allowedClientIds.contains(clientId)) {
        continue;
      }

      summaries[clientId] = ClientMigrationStatus(
        clientId: clientId,
        migrationCount: _parseMigrationVersion(row['MigrationCount']),
        latestVersion: _parseMigrationVersion(row['LatestVersion']),
        latestDescription: row['LatestDescription']?.toString() ?? '',
        updatedAt: _parseDateTime(row['UpdatedAt']),
      );
    }

    return summaries;
  }

  Future<ClientMigrationStatus> getMigrationStatusForClient(
    String clientId,
  ) async {
    final summaries = await getMigrationStatusSummaries(clientIds: [clientId]);
    return summaries[clientId] ??
        ClientMigrationStatus(
          clientId: clientId,
          migrationCount: 0,
          latestVersion: 0,
          latestDescription: '',
          updatedAt: null,
        );
  }

  /// Gets sync server status for all clients
  Map<String, bool> getSyncServerStatuses() {
    return _syncServers.map((key, server) => MapEntry(key, server.isRunning));
  }

  /// Gets connected device count for a client
  int getConnectedDeviceCount(String clientId) {
    return _syncServers[clientId]?.connectedDevices ?? 0;
  }

  /// Broadcasts a config update event to all devices connected to a specific client
  void broadcastConfigToClient(
    String clientId,
    String eventType,
    Map<String, dynamic> data,
  ) {
    final server = _syncServers[clientId];
    if (server != null && server.isRunning) {
      // Update the sync server's local flag so new connections get the current value
      if (eventType == 'articles_managed_by_central') {
        server.articlesManagedByCentral =
            data['articlesManagedByCentral'] as bool? ?? false;
      }
      server.broadcastSystemEvent('config_update', {
        'configType': eventType,
        ...data,
      });
      print(
        '[CentralServerManager] Broadcasted config "$eventType" to client "$clientId"',
      );
    }
  }

  /// Starts sync servers for all active clients
  Future<void> startAllSyncServers() async {
    final clients = await _clientRepo.getAll();

    await _applyCachedMigrationsOnStartup(clients);

    for (final client in clients) {
      if (client.isActive) {
        await _startSyncServerForClient(client);
      }
    }

    // Start Remote Support relay
    try {
      await _relayServer.start();
      print(
        '[CentralServerManager] Remote Support relay started on port ${_relayServer.port}',
      );
    } catch (e) {
      print('[CentralServerManager] Failed to start Remote Support relay: $e');
    }
  }

  /// Starts a sync server for a specific client
  Future<void> _startSyncServerForClient(CentralClient client) async {
    if (_syncServers.containsKey(client.clientId)) {
      return; // Already running
    }

    try {
      final syncServer = ClientSyncServer(
        clientId: client.clientId,
        port: client.port,
        defaultStoreId: client.storeId,
        publicPathAliases: {
          if (client.displayName?.trim().isNotEmpty == true)
            client.displayName!.trim(),
        },
        restApiKeyRepo: _restApiKeyRepo,
        connectionApiKeyRepo: _connectionApiKeyRepo,
        remoteTpvAuthService: _remoteTpvAuthService,
        remoteTpvAuthContextResolver: _remoteTpvAuthService.resolve,
        onDeviceAuthenticated: createControlReplicaAuthenticationHandler(
          synchronizeReplica: ({
            required String controlTermId,
            required String sourceStoreId,
            required List<String> tables,
          }) => _syncControlReplicaFromStore(
            client: client,
            controlTermId: controlTermId,
            sourceStoreId: sourceStoreId,
            tables: tables,
          ),
        ),
        // Ensure per-store database is created on first connect.
        // The storeId identifies which store (tienda) the device belongs to.
        // If no storeId is provided, deviceId (termId) is used as fallback.
        ensureDeviceDatabase: (deviceId, {String? storeId}) async {
          final dbKey = storeId ?? deviceId;
          final exists = await _dbManager.clientDatabaseExists(
            client.clientId,
            client.port,
            storeId: dbKey,
          );
          if (!exists) {
            print(
              '[CentralServerManager] Creating per-store DB for '
              '"${client.clientId}" store/device "$dbKey"',
            );
            await _dbManager.createClientDatabase(
              client.clientId,
              client.port,
              storeId: dbKey,
            );
          }
          // Also ensure the master DB (clientId-port, no storeId) exists.
          // The master DB aggregates data from all stores and serves the
          // REST API for external ERP/BI integrations.
          await _dbManager.ensureMasterDatabase(client.clientId, client.port);
        },
        isDatabaseEmpty: (deviceId, {String? storeId}) =>
            _dbManager.isClientDatabaseEmpty(
          client.clientId,
          client.port,
          storeId: storeId ?? deviceId,
        ),
        // Provide access to the master DB for the REST API handler
        getMasterDb: () =>
            _dbManager.getMasterProvider(client.clientId, client.port),
        onRestApiWrite: ({
          required String tableName,
          required List<Map<String, dynamic>> changes,
          Set<String>? targetStoreIds,
        }) =>
            _handleRestApiWriteFanout(
          client: client,
          tableName: tableName,
          changes: changes,
          targetStoreIds: targetStoreIds,
        ),
      );

      // Set the articles managed flag from the client configuration
      syncServer.articlesManagedByCentral = client.articlesManagedByCentral;

      // Listen for initial sync uploads (first-time clients).
      // Serialised via _syncLocks to avoid concurrent IDENTITY_INSERT conflicts.
      syncServer.initialSyncRequests.listen((data) {
        final deviceId = data['_deviceId'] as String? ?? 'unknown';
        final storeId = syncServer.getDeviceStoreId(deviceId) ??
            data['storeId'] as String? ?? deviceId;
        final lane = liveCaptureTables.contains(data['tableName']) ? 'dataSync' : 'initialSync';
        final key = '${client.clientId}-$storeId-$lane';
        _syncLocks[key] = (_syncLocks[key] ?? Future.value()).then((_) async {
          await _handleInitialSyncUpload(client, syncServer, data);
        });
      });

      syncServer.centralOverwriteRequestEvents.listen((data) {
        final deviceId = data['_deviceId'] as String? ?? 'unknown';
        final storeId = syncServer.getDeviceStoreId(deviceId) ??
            data['storeId'] as String? ?? deviceId;
        final key = '${client.clientId}-$storeId-dataSync';
        _syncLocks[key] = (_syncLocks[key] ?? Future.value()).then((_) async {
          await _handleCentralOverwriteRequest(client, syncServer, data);
        });
      });

      syncServer.centralOverwriteCompleteEvents.listen((data) {
        final deviceId = data['_deviceId'] as String? ?? 'unknown';
        final storeId = syncServer.getDeviceStoreId(deviceId) ??
            data['storeId'] as String? ?? deviceId;
        final key = '${client.clientId}-$storeId-dataSync';
        _syncLocks[key] = (_syncLocks[key] ?? Future.value()).then((_) async {
          await _handleCentralOverwriteComplete(client, syncServer, data);
        });
      });

      // Listen for ongoing ChangeLog-based data sync from TPV (Phase 2)
      // Serialised via _syncLocks to avoid concurrent IDENTITY_INSERT conflicts.
      syncServer.dataSyncEvents.listen((data) {
        final deviceId = data['_deviceId'] as String? ?? 'unknown';
        final sourceStoreId = syncServer.getDeviceStoreId(deviceId) ??
            data['sourceSTOREId'] as String? ??
            deviceId;
        final key = '${client.clientId}-$sourceStoreId-dataSync';
        _syncLocks[key] = (_syncLocks[key] ?? Future.value()).then((_) async {
          await _handleDataSync(client, syncServer, data);
        });
      });

      // Persist authoritative store table snapshots into Central's per-store
      // mirror DB so control restart/consistency reads see the same occupancy
      // state that live connected controls already receive over WebSocket.
      syncServer.tableStateChanges.listen((data) {
        final deviceId = data['_deviceId'] as String? ?? 'unknown';
        final sourceStoreId = data['_boundStoreId'] as String? ??
            syncServer.getDeviceStoreId(deviceId) ??
            deviceId;
        final key = '${client.clientId}-$sourceStoreId-dataSync';
        _syncLocks[key] = (_syncLocks[key] ?? Future.value()).then((_) async {
          await _handleTableStateChanged(client, syncServer, data);
        });
      });

      syncServer.liveStateCaptureEvents.listen((data) {
        final storeId = data['_boundStoreId'] as String;
        final key = '${client.clientId}-$storeId-dataSync';
        _syncLocks[key] = (_syncLocks[key] ?? Future<void>.value()).then((_) =>
            _handleLiveStateCapture(client, syncServer, data));
      });

      // Listen for restore requests from TPV (Phase 4)
      syncServer.restoreRequestEvents.listen((data) async {
        await _handleRestoreRequest(client, syncServer, data);
      });

      // Listen for consistency check requests from TPV (Phase 5)
      syncServer.consistencyRequestEvents.listen((data) async {
        await _handleConsistencyRequest(client, syncServer, data);
      });

      // Listen for migration sync from TPV (auto-apply missing DB migrations)
      syncServer.migrationSyncEvents.listen((data) async {
        await _handleMigrationSync(client, syncServer, data);
      });

      final multiplexer = _portMultiplexers.putIfAbsent(
        client.port,
        () => ClientSyncPortMultiplexer(
          port: client.port,
          restApiKeyRepo: _restApiKeyRepo,
          connectionApiKeyRepo: _connectionApiKeyRepo,
        ),
      );
      await multiplexer.start();
      await multiplexer.addClient(syncServer);
      _syncServers[client.clientId] = syncServer;
    } catch (e) {
      print(
        '[CentralServerManager] Failed to start sync server for "${client.clientId}": $e',
      );
    }
  }

  CentralLiveCaptureReceiver _liveCaptureReceiver(DatabaseProvider db) =>
      CentralLiveCaptureReceiver(_liveCaptureStores.putIfAbsent(db, () => SqlLiveCaptureStore(db)));

  Future<void> _handleLiveStateCapture(
    CentralClient client, ClientSyncServer syncServer, Map<String, dynamic> data,
  ) async {
    final deviceId = data['_deviceId'] as String;
    final storeId = data['_boundStoreId'] as String;
    final connectionId = data['_connectionId'] as String;
    if (data['type'] != 'live_state_capture_chunk') {
      print(
        '[CentralServerManager] Live capture received for client '
        '"${client.clientId}" store "$storeId" device "$deviceId": '
        'type=${data['type']} request=${data['requestId']} '
        'sourceDatabaseId=${data['sourceDatabaseId']} revision=${data['captureRevision']}',
      );
    }
    try {
      final db = await _dbManager.getClientProvider(client.clientId, client.port, storeId: storeId);
      final receiver = _liveCaptureReceiver(db);
      await _liveCaptureStores[db]!.ensureSchema();
      await _drainLiveCaptureDelivery(client, syncServer, storeId, _liveCaptureStores[db]!);
      final response = await receiver.receive(deviceId, data);
      if (response['type'] == 'live_state_capture_error' ||
          response['type'] == 'live_state_capture_ack') {
        print(
          '[CentralServerManager] Live capture result for client '
          '"${client.clientId}" store "$storeId" device "$deviceId": '
          'request=${data['requestId']} revision=${data['captureRevision']} '
          'type=${response['type']} status=${response['status']} '
          'committedRevision=${response['committedRevision']} '
          'code=${response['code']} retryable=${response['retryable']} '
          'message=${response['message']}',
        );
      }
      if (response['type'] == 'live_state_capture_ack') {
        await _drainLiveCaptureDelivery(client, syncServer, storeId, _liveCaptureStores[db]!);
        await _clientRepo.updateLastSync(client.clientId);
      }
      await syncServer.sendCaptureResponse(connectionId, deviceId, response);
    } catch (error) {
      final failure = error is LiveCaptureError ? error :
          LiveCaptureError('receiver_failure', error.toString(), retryable: true);
      print(
        '[CentralServerManager] Live capture failed for client '
        '"${client.clientId}" store "$storeId" device "$deviceId" '
        'request "${data['requestId'] ?? 'unknown'}": '
        '${failure.code}: ${failure.message}',
      );
      await syncServer.sendCaptureResponse(connectionId, deviceId, {
        'type': 'live_state_capture_error',
        for (final field in const ['protocolVersion', 'requestId', 'sourceDatabaseId',
          'captureRevision', 'previousRevision', 'payloadHash', 'chunkNumber', 'sha256'])
          if (data.containsKey(field)) field: data[field],
        'code': failure.code, 'message': failure.message,
        'retryable': failure.retryable, 'requiresRebootstrap': failure.requiresRebootstrap,
      });
    }
  }

  Future<void> _drainLiveCaptureDelivery(
    CentralClient client, ClientSyncServer syncServer, String storeId, SqlLiveCaptureStore store,
  ) async {
    while (true) {
      final page = await store.deliveryPage();
      if (page.isEmpty) return;
      final table = page.first['TableName'].toString();
      final batch = selectLiveCaptureDeliveryBatch(page);
      final changes = batch.map((row) => <String, dynamic>{
        'changeLogId': _coerceInt(row['ID']),
        'recordId': _coerceInt(row['RecordId']),
        'changeType': _coerceInt(row['ChangeType']),
        if (row['ChangeData'] != null) 'changeData': row['ChangeData'].toString(),
      }).toList(growable: false);
      final mirrored = await _mirrorDataSyncChangesToControlReplicas(
        client: client, syncServer: syncServer, sourceStoreId: storeId,
        tableName: table, changes: changes,
      );
      if (!mirrored) throw StateError('Capture control mirror delivery must retry');
      await syncServer.broadcastSystemEventToStore(storeId, 'data_sync', {
        'tableName': table, 'changes': changes,
        'requestId': 'capture:${batch.first['RequestId']}:${batch.first['ID']}:${batch.last['ID']}',
        'sourceSTOREId': storeId,
        'sourceTERMId': 'central-live-capture',
      }, requiredKeyType: 'aplicacion_control');
      await store.acknowledgeDelivery(_coerceInt(batch.last['ID'])!);
    }
  }

  Future<bool> _hasLiveCaptureAuthority(DatabaseProvider db, Iterable<String> tables) async =>
      _liveCaptureReceiver(db).blocksLegacyWrites(tables);

  void _sendCaptureRequired(
    ClientSyncServer server, String? connectionId, Map<String, dynamic> data,
  ) {
    if (connectionId == null) return;
    server.sendToDevice(connectionId, {
      'type': 'live_state_capture_error',
      if (data['requestId'] != null) 'requestId': data['requestId'],
      'code': 'capture_required', 'retryable': false, 'requiresRebootstrap': false,
      'message': 'Protected restaurant rows are owned by the durable capture stream',
    });
  }

  /// Handles first-time data upload from a client.
  /// Uses IDENTITY_INSERT to preserve original IDs from the TPV.
  Future<void> _handleInitialSyncUpload(
    CentralClient client,
    ClientSyncServer syncServer,
    Map<String, dynamic> data,
  ) async {
    try {
      final connectionId = data['_connectionId'] as String?;
      final tableName = data['tableName'] as String?;
      final records = data['records'] as List?;
      final batchNumber = data['batchNumber'] ?? '?';
      final totalBatches = data['totalBatches'] ?? '?';
      final deviceId = data['_deviceId'] as String? ?? 'unknown';
      final storeId = data['storeId'] as String?;

      if (tableName == null || records == null || records.isEmpty) {
        print(
          '[CentralServerManager] Initial sync: empty or invalid payload for "${client.clientId}"',
        );
        return;
      }

      if (!shouldSyncToCentral(tableName)) {
        print(
          '[CentralServerManager] Skipping non-central initial sync table "$tableName" '
          'from "${client.clientId}" device "$deviceId"',
        );
        if (connectionId != null && connectionId.isNotEmpty) {
          syncServer.sendToDevice(connectionId, {
            'type': 'initial_sync_acknowledged',
            'tableName': tableName,
            'recordCount': 0,
            'batchNumber': batchNumber,
            'totalBatches': totalBatches,
            'storeId': storeId ?? deviceId,
            'deviceId': deviceId,
            'skipped': true,
            'timestamp': DateTime.now().toIso8601String(),
          });
        }
        return;
      }

      print(
        '[CentralServerManager] Initial sync "$tableName" batch $batchNumber/$totalBatches '
        '(${records.length} rows) from "${client.clientId}" device "$deviceId" store "${storeId ?? deviceId}"',
      );

      // Get the per-store database (storeId preferred, fallback to deviceId)
      final boundStoreId = syncServer.getDeviceStoreId(deviceId);
      if (liveCaptureTables.contains(tableName) &&
          (boundStoreId == null || (storeId != null && storeId != boundStoreId))) {
        _sendCaptureRequired(syncServer, connectionId, data);
        return;
      }
      final dbKey = liveCaptureTables.contains(tableName)
          ? boundStoreId! : (storeId ?? deviceId);
      final deviceDb = await _dbManager.getClientProvider(
        client.clientId,
        client.port,
        storeId: dbKey,
      );
      if (await _hasLiveCaptureAuthority(deviceDb, [tableName])) {
        _sendCaptureRequired(syncServer, connectionId, data);
        return;
      }

      if (operatorSyncTables.contains(tableName)) {
        final changes = records.map((record) {
          final row = Map<String, dynamic>.from(record as Map);
          return <String, dynamic>{
            'recordId': _coerceInt(row['ID'] ?? row['id']),
            'changeType': row['SyncDeleted'] == true || row['SyncDeleted'] == 1 ? 3 : 2,
            'changeData': jsonEncode(row),
          };
        }).toList();
        final result = await applyCentralOperatorSyncChanges(db: deviceDb, tableName: tableName, changes: changes);
        await _replicateChangesToMasterDb(client, tableName, result.appliedChanges);
        await _clientRepo.updateLastSync(client.clientId);
        if (connectionId != null && connectionId.isNotEmpty) {
          syncServer.sendToDevice(connectionId, {
            'type': 'initial_sync_acknowledged', 'tableName': tableName,
            'recordCount': records.length, 'batchNumber': batchNumber, 'totalBatches': totalBatches,
            'storeId': dbKey, 'deviceId': deviceId, 'timestamp': DateTime.now().toIso8601String(),
          });
        }
        return;
      }

      // Enable IDENTITY_INSERT so we can preserve original IDs
      try {
        await deviceDb.execute('SET IDENTITY_INSERT [$tableName] ON');
      } catch (_) {
        // Table may not have an IDENTITY column (e.g. ArticleCategoryRestaurant)
      }

      int inserted = 0;
      int failed = 0;

      // Query valid columns for this table once to filter out unknown columns
      List<String>? validColumns;
      try {
        final colRows = await deviceDb.rawQuery(
          "SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = ?",
          [tableName],
        );
        validColumns = colRows.map((r) => r['COLUMN_NAME'] as String).toList();
      } catch (_) {}

      for (final record in records) {
        if (record is Map<String, dynamic>) {
          try {
            // Filter record to only include columns that exist in the target table
            final currentValidColumns = validColumns;
            final filteredRecord = currentValidColumns != null
                ? Map<String, dynamic>.fromEntries(
                    record.entries
                        .where((e) => currentValidColumns.contains(e.key)),
                  )
                : record;

            // Build explicit INSERT to include the ID column
            final columns = filteredRecord.keys.toList();
            final columnNames = columns.map((c) => '[$c]').join(', ');
            final placeholders = List.filled(columns.length, '?').join(', ');
            final values = columns.map((c) => filteredRecord[c]).toList();

            // Debug logging for specific tables
            if (tableName == 'Invoices') {
              print('[DEBUG Invoices] INSERT columns: $columnNames');
              print('[DEBUG Invoices] INSERT values: $values');
            }

            await deviceDb.rawQuery(
              'INSERT INTO [$tableName] ($columnNames) VALUES ($placeholders)',
              values,
            );
            inserted++;
          } catch (e) {
            // Log the actual INSERT error for diagnosis
            if (failed == 0) {
              print(
                '[CentralServerManager] FIRST INSERT error for $tableName: $e',
              );
            }
            if (tableName == 'Invoices') {
              print('[DEBUG Invoices] INSERT failed: $e');
              print('[DEBUG Invoices] Record: ${record}');
            }
            // Try update if insert fails (record may already exist)
            try {
              final id = _centralSyncNonIdKeyColumns.containsKey(tableName)
                  ? 0 : _coerceInt(record['ID'] ?? record['id']);
              if (id != null) {
                final updateData = Map<String, dynamic>.from(record);
                updateData.remove('ID');
                // Filter to valid columns
                if (validColumns != null) {
                  updateData.removeWhere(
                    (key, _) => !validColumns!.contains(key),
                  );
                }
                if (updateData.isNotEmpty) {
                  final affected = await updateCentralSyncRow(
                    db: deviceDb,
                    tableName: tableName,
                    recordId: id,
                    values: updateData,
                  );
                  if (affected > 0) {
                    inserted++;
                  } else {
                    failed++;
                  }
                }
              } else {
                failed++;
              }
            } catch (e2) {
              failed++;
              print(
                '[CentralServerManager] Failed to upsert $tableName row: $e2',
              );
            }
          }
        }
      }

      // Disable IDENTITY_INSERT
      try {
        await deviceDb.execute('SET IDENTITY_INSERT [$tableName] OFF');
      } catch (_) {}

      print(
        '[CentralServerManager] Sync $tableName: $inserted OK, $failed failed',
      );

      if (tableName == 'Sales' && inserted > 0) {
        final salesBackfill = SalesPerDayBackfillService(deviceDb);
        await salesBackfill.refreshDays(_extractSalesDatesFromRecords(records));
      }

      // === Replicate to master DB ===
      await _replicateToMasterDb(
        client,
        tableName,
        records,
        sourceStoreId: dbKey,
      );

      // Update last sync time
      await _clientRepo.updateLastSync(client.clientId);

      // Acknowledge the sync batch only to the uploader so other devices do
      // not observe unrelated initial-sync progress.
      if (connectionId != null && connectionId.isNotEmpty) {
        syncServer.sendToDevice(connectionId, {
          'type': 'initial_sync_acknowledged',
          'tableName': tableName,
          'recordCount': inserted,
          'batchNumber': batchNumber,
          'totalBatches': totalBatches,
          'storeId': dbKey,
          'deviceId': deviceId,
          'timestamp': DateTime.now().toIso8601String(),
        });
      }
    } catch (e) {
      print('[CentralServerManager] Error processing initial sync: $e');
    }
  }

  Future<void> _handleCentralOverwriteRequest(
    CentralClient client,
    ClientSyncServer syncServer,
    Map<String, dynamic> data,
  ) async {
    final connectionId = data['_connectionId'] as String?;
    final deviceId = data['_deviceId'] as String? ?? 'unknown';
    final requestId = data['requestId']?.toString() ??
        'central_overwrite_${client.clientId}_${deviceId}_${DateTime.now().millisecondsSinceEpoch}';
    final sourceStoreId = data['storeId']?.toString().trim().isNotEmpty == true
        ? data['storeId'].toString().trim()
        : (data['sourceSTOREId']?.toString().trim().isNotEmpty == true
            ? data['sourceSTOREId'].toString().trim()
            : (syncServer.getDeviceStoreId(deviceId) ?? deviceId));
    final requestedTables = (data['tables'] as List?)
        ?.map((table) => table.toString().trim())
        .where((table) => table.isNotEmpty)
        .toList();
    final tables = (requestedTables == null || requestedTables.isEmpty)
        ? kCentralSyncTableOrder
        : filterCentralSyncTables(requestedTables);

    Future<void> sendReady({
      required bool success,
      String? message,
      Object? error,
    }) async {
      if (connectionId == null || connectionId.isEmpty) {
        return;
      }
      syncServer.sendToDevice(connectionId, {
        'type': 'central_overwrite_ready',
        'requestId': requestId,
        'success': success,
        'storeId': sourceStoreId,
        'deviceId': deviceId,
        'tables': tables,
        if (message != null) 'message': message,
        if (error != null) 'error': error.toString(),
        'timestamp': DateTime.now().toIso8601String(),
      });
    }

    if (!syncServer.isStoreServerDevice(deviceId)) {
      await sendReady(
        success: false,
        message: 'Solo un servidor tienda puede sobrescribir Central.',
      );
      return;
    }
    if (sourceStoreId != syncServer.getDeviceStoreId(deviceId)) {
      await sendReady(success: false, message: 'Store differs from authenticated binding');
      return;
    }
    if (sourceStoreId.isEmpty || tables.isEmpty) {
      await sendReady(
        success: false,
        message: 'Solicitud de sobrescritura Central incompleta.',
      );
      return;
    }

    try {
      final storeDb = await _dbManager.getClientProvider(
        client.clientId, client.port, storeId: sourceStoreId,
      );
      final overwrite = await _liveCaptureReceiver(storeDb).prepareOverwrite(
        deviceId, tables,
        liveStateCaptureReset: data['liveStateCaptureReset'] == true,
      );
      final captureReset = overwrite.captureReset;
      print(
        '[CentralServerManager] Central overwrite reset requested by '
        '"$deviceId" for store "$sourceStoreId" (${tables.length} tables)',
      );
      final legacyTables = overwrite.legacyTables;
      if (legacyTables.isNotEmpty) {
        await _prepareCentralStoreOverwrite(
          client: client,
          syncServer: syncServer,
          sourceStoreId: sourceStoreId,
          tables: legacyTables,
        );
      }
      await sendReady(success: true, message: captureReset
          ? 'Capture reset authorized; send store baseline with a new sourceDatabaseId'
          : 'Central preparada');
    } catch (e) {
      print('[CentralServerManager] Central overwrite reset failed: $e');
      await sendReady(success: false, error: e);
    }
  }

  Future<void> _handleCentralOverwriteComplete(
    CentralClient client,
    ClientSyncServer syncServer,
    Map<String, dynamic> data,
  ) async {
    final connectionId = data['_connectionId'] as String?;
    final deviceId = data['_deviceId'] as String? ?? 'unknown';
    final requestId = data['requestId']?.toString() ??
        'central_overwrite_${client.clientId}_${deviceId}_${DateTime.now().millisecondsSinceEpoch}';
    final sourceStoreId = data['storeId']?.toString().trim().isNotEmpty == true
        ? data['storeId'].toString().trim()
        : (data['sourceSTOREId']?.toString().trim().isNotEmpty == true
            ? data['sourceSTOREId'].toString().trim()
            : (syncServer.getDeviceStoreId(deviceId) ?? deviceId));
    final requestedTables = (data['tables'] as List?)
        ?.map((table) => table.toString().trim())
        .where((table) => table.isNotEmpty)
        .toList();
    final tables = (requestedTables == null || requestedTables.isEmpty)
        ? kCentralSyncTableOrder
        : filterCentralSyncTables(requestedTables);

    Future<void> sendCompleteAck({
      required bool success,
      int mirrorCount = 0,
      String? message,
      Object? error,
    }) async {
      if (connectionId == null || connectionId.isEmpty) {
        return;
      }
      syncServer.sendToDevice(connectionId, {
        'type': 'central_overwrite_complete_ack',
        'requestId': requestId,
        'success': success,
        'storeId': sourceStoreId,
        'deviceId': deviceId,
        'mirrorCount': mirrorCount,
        if (message != null) 'message': message,
        if (error != null) 'error': error.toString(),
        'timestamp': DateTime.now().toIso8601String(),
      });
    }

    if (!syncServer.isStoreServerDevice(deviceId)) {
      await sendCompleteAck(
        success: false,
        message: 'Solo un servidor tienda puede completar la sobrescritura.',
      );
      return;
    }
    if (sourceStoreId != syncServer.getDeviceStoreId(deviceId)) {
      await sendCompleteAck(success: false, message: 'Store differs from authenticated binding');
      return;
    }

    try {
      final storeDb = await _dbManager.getClientProvider(
        client.clientId, client.port, storeId: sourceStoreId,
      );
      final captureOwned = await _hasLiveCaptureAuthority(storeDb, tables);
      final mirrorCount = await _rebuildControlReplicasForStore(
        client: client,
        syncServer: syncServer,
        sourceStoreId: sourceStoreId,
        tables: captureOwned ? tables.where((table) => !liveCaptureTables.contains(table)).toList() : tables,
      );
      await _clientRepo.updateLastSync(client.clientId);
      print(
        '[CentralServerManager] Central overwrite complete for '
        'store "$sourceStoreId"; rebuilt $mirrorCount control replica(s)',
      );
      await sendCompleteAck(
        success: true,
        mirrorCount: mirrorCount,
        message: 'Sobrescritura Central completada',
      );
    } catch (e) {
      print('[CentralServerManager] Central overwrite completion failed: $e');
      await sendCompleteAck(success: false, error: e);
    }
  }

  /// Stops sync server for a specific client
  Future<void> _stopSyncServerForClient(String clientId) async {
    final server = _syncServers.remove(clientId);
    if (server != null) {
      final multiplexer = _portMultiplexers[server.port];
      multiplexer?.removeClient(clientId);
      await server.dispose();
      if (multiplexer != null && !multiplexer.hasClients) {
        await multiplexer.stop();
        _portMultiplexers.remove(server.port);
      }
    }
  }

  /// Handles ongoing ChangeLog-based data sync from a TPV.
  /// Each message contains a table name and a list of changes (insert/update/delete)
  /// with the full row data, mirroring the TPV's ChangeLog entries.
  Future<void> _handleDataSync(
    CentralClient client,
    ClientSyncServer syncServer,
    Map<String, dynamic> data,
  ) async {
    final connectionId = data['_connectionId']?.toString();
    final requestId = data['requestId']?.toString();
    final tableName = data['tableName']?.toString();
    final rawChanges = data['changes'];
    final changes = rawChanges is List ? rawChanges : null;
    final deviceId = data['_deviceId']?.toString() ?? 'unknown';

    void sendRejectedAck(String error, {int? failed}) {
      if (connectionId == null ||
          connectionId.isEmpty ||
          requestId == null ||
          requestId.isEmpty ||
          tableName == null ||
          tableName.isEmpty) {
        return;
      }
      syncServer.sendDataSyncAck(
        connectionId,
        requestId: requestId,
        tableName: tableName,
        acknowledgedChangeLogIds: const <int>[],
        applied: 0,
        failed: failed ?? changes?.length ?? 0,
        deviceId: deviceId,
        error: error,
      );
    }

    try {
      if (tableName == null || tableName.isEmpty || changes == null) {
        sendRejectedAck('Malformed data_sync payload');
        return;
      }

      if (changes.isEmpty) {
        if (connectionId != null &&
            connectionId.isNotEmpty &&
            requestId != null &&
            requestId.isNotEmpty) {
          syncServer.sendDataSyncAck(
            connectionId,
            requestId: requestId,
            tableName: tableName,
            acknowledgedChangeLogIds: const <int>[],
            applied: 0,
            failed: 0,
            deviceId: deviceId,
          );
        }
        return;
      }

      if (!shouldSyncToCentral(tableName)) {
        print(
          '[CentralServerManager] Rejected data_sync "$tableName" from '
          'device "$deviceId": table is not allowed to sync to Central',
        );
        sendRejectedAck('Table is not allowed to sync to Central');
        return;
      }

      final isControlSource = syncServer.isControlDevice(deviceId);
      if (isControlSource && !isReferenceData(tableName)) {
        print(
          '[CentralServerManager] Rejected data_sync "$tableName" from '
          'control device "$deviceId": control can only write master data',
        );
        sendRejectedAck('Control devices can only sync master/reference data');
        return;
      }

      final claimedStoreId = data['_claimedSourceSTOREId']?.toString() ??
          data['sourceSTOREId']?.toString();
      final storeScope = resolveDataSyncStoreScope(
        deviceId: deviceId,
        boundStoreId: data['_boundStoreId']?.toString() ??
            syncServer.getDeviceStoreId(deviceId),
        claimedStoreId: claimedStoreId,
      );
      if (!storeScope.isAccepted) {
        final error = storeScope.error ?? 'Invalid data_sync store scope';
        LoggingUtil.warning(
          '[CentralServerManager] Rejected data_sync "$tableName" from '
          'device "$deviceId": $error',
        );
        sendRejectedAck(error);
        return;
      }

      final dbKey = storeScope.storeId!;
      if (liveCaptureTables.contains(tableName)) {
        final authorityDb = await _dbManager.getClientProvider(
          client.clientId, client.port, storeId: dbKey,
        );
        if (await _hasLiveCaptureAuthority(authorityDb, [tableName])) {
          sendRejectedAck('capture_required: protected rows require durable live-state capture');
          return;
        }
      }
      final targetStoreKeys =
          isReferenceData(tableName) ? referenceDataTargetStoreIds(data) : null;
      final requestFingerprint = dataSyncRequestFingerprint(
        sourceStoreId: dbKey,
        tableName: tableName,
        changes: changes,
        targetStoreIds: targetStoreKeys,
      );
      final sourceRequestId = requestId?.isNotEmpty == true
          ? requestId!
          : (data['_messageId']?.toString().isNotEmpty == true
              ? data['_messageId'].toString()
              : const Uuid().v4());
      if (requestId != null && requestId.isNotEmpty && connectionId != null) {
        final storedAck = await _loadProcessedSyncRequest(
          clientId: client.clientId,
          storeId: dbKey,
          deviceId: deviceId,
          requestId: requestId,
          tableName: tableName,
        );
        if (storedAck != null) {
          final storedPayloadHash = storedAck['payloadHash']?.toString();
          if (storedPayloadHash != null &&
              storedPayloadHash.isNotEmpty &&
              storedPayloadHash != requestFingerprint) {
            final error =
                'Request ID "$requestId" was already used for a different payload';
            LoggingUtil.warning(
              '[CentralServerManager] Rejected conflicting replay for '
              '$requestId ($tableName) from "$deviceId"',
            );
            sendRejectedAck(error);
            return;
          }
          syncServer.sendDataSyncAck(
            connectionId,
            requestId: requestId,
            tableName: tableName,
            acknowledgedChangeLogIds:
                (storedAck['acknowledgedChangeLogIds'] as List<dynamic>)
                    .whereType<int>()
                    .toList(),
            applied: storedAck['applied'] as int? ?? 0,
            failed: storedAck['failed'] as int? ?? 0,
            deviceId: deviceId,
            error: storedAck['error'] as String?,
          );
          print(
            '[CentralServerManager] Replayed stored data_sync_ack for '
            'request $requestId ($tableName) from "${client.clientId}" '
            'device "$deviceId" store "$dbKey"',
          );
          return;
        }
      }
      print(
        '[CentralServerManager] data_sync "$tableName" '
        '(${changes.length} changes) from "${client.clientId}" device "$deviceId" store "$dbKey"',
      );

      // Get the per-store database (storeId preferred, fallback to deviceId)
      final deviceDb = await _dbManager.getClientProvider(
        client.clientId,
        client.port,
        storeId: dbKey,
      );

      // Get valid columns for the target table
      List<String>? validColumns;
      try {
        final colRows = await deviceDb.rawQuery(
          "SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = ?",
          [tableName],
        );
        validColumns = colRows.map((r) => r['COLUMN_NAME'] as String).toList();
      } catch (_) {}

      Future<void> clearStaleOrdersIfRestaurantTableAvailable({
        required int tableId,
        required Map<String, dynamic> row,
      }) async {
        final clearResult =
            await clearCentralSnapshotOwnedOrdersForAvailableRestaurantTable(
          db: deviceDb,
          tableName: tableName,
          tableId: tableId,
          row: row,
        );
        if (clearResult.deletedAny) {
          print(
            '[CentralServerManager] Cleared stale snapshot-owned orders after '
            'RestaurantTable#$tableId became available in store "$dbKey" '
            '(orders=${clearResult.deletedOrders} articles=${clearResult.deletedArticles})',
          );
        }
      }

      int applied = 0;
      int failed = 0;
      final acknowledgedChangeLogIds = <int>[];
      final appliedChanges = <Map<String, dynamic>>[];

      await _withSqlTransientRetry(
          () => deviceDb.withTransaction(() async {
                if (operatorSyncTables.contains(tableName)) {
                  final result = await applyCentralOperatorSyncChanges(db: deviceDb, tableName: tableName, changes: changes);
                  applied = result.applied;
                  acknowledgedChangeLogIds.addAll(result.acknowledgedChangeLogIds);
                  appliedChanges.addAll(result.appliedChanges);
                  return;
                }
                for (final change in changes) {
                  if (change is! Map) {
                    failed++;
                    continue;
                  }
                  final normalizedChange = Map<String, dynamic>.from(change);
                  try {
                    final changeLogId =
                        _coerceInt(normalizedChange['changeLogId']);
                    final recordId = _coerceInt(normalizedChange['recordId']);
                    final changeType =
                        _coerceInt(normalizedChange['changeType']);
                    final changeDataStr =
                        normalizedChange['changeData']?.toString();
                    var changeApplied = false;

                    if (recordId == null ||
                        changeType == null ||
                        changeType < 1 ||
                        changeType > 3) {
                      failed++;
                      continue;
                    }

                    // Parse the change data JSON
                    Map<String, dynamic>? changeData;
                    if (changeDataStr != null && changeDataStr.isNotEmpty) {
                      try {
                        changeData = Map<String, dynamic>.from(
                          jsonDecode(changeDataStr) as Map<String, dynamic>,
                        );
                      } catch (_) {
                        failed++;
                        continue;
                      }
                    }

                    switch (changeType) {
                      case 1: // insert
                        if (changeData != null) {
                          if (!_centralSyncNonIdKeyColumns.containsKey(tableName)) {
                            changeData['ID'] = recordId;
                          }
                          if (validColumns != null) {
                            changeData.removeWhere(
                                (k, _) => !validColumns!.contains(k));
                          }
                          // Try IDENTITY_INSERT for tables with identity columns
                          try {
                            await deviceDb
                                .execute('SET IDENTITY_INSERT [$tableName] ON');
                          } catch (_) {}
                          try {
                            final columns =
                                changeData.keys.map((c) => '[$c]').join(', ');
                            final placeholders = List.filled(
                              changeData.length,
                              '?',
                            ).join(', ');
                            await deviceDb.rawQuery(
                              'INSERT INTO [$tableName] ($columns) VALUES ($placeholders)',
                              changeData.values.toList(),
                            );
                            await clearStaleOrdersIfRestaurantTableAvailable(
                              tableId: recordId,
                              row: changeData,
                            );
                            applied++;
                            changeApplied = true;
                          } catch (e) {
                            // May already exist — try update instead
                            changeData.remove('ID');
                            if (changeData.isNotEmpty) {
                              try {
                                await updateCentralSyncRow(
                                  db: deviceDb,
                                  tableName: tableName,
                                  recordId: recordId,
                                  values: changeData,
                                );
                                await clearStaleOrdersIfRestaurantTableAvailable(
                                  tableId: recordId,
                                  row: changeData,
                                );
                                applied++;
                                changeApplied = true;
                              } catch (_) {
                                failed++;
                              }
                            } else {
                              failed++;
                            }
                          } finally {
                            try {
                              await deviceDb.execute(
                                'SET IDENTITY_INSERT [$tableName] OFF',
                              );
                            } catch (_) {}
                          }
                        } else {
                          failed++;
                        }
                        break;

                      case 2: // update
                        if (changeData != null) {
                          changeData.remove('ID');
                          changeData.remove('id');
                          if (validColumns != null) {
                            changeData.removeWhere(
                                (k, _) => !validColumns!.contains(k));
                          }
                          if (changeData.isNotEmpty) {
                            final updated = await updateCentralSyncRow(
                              db: deviceDb,
                              tableName: tableName,
                              recordId: recordId,
                              values: changeData,
                            );
                            if (updated > 0 || !isReferenceData(tableName)) {
                              await clearStaleOrdersIfRestaurantTableAvailable(
                                tableId: recordId,
                                row: changeData,
                              );
                              applied++;
                              changeApplied = true;
                            } else {
                              final inserted =
                                  await _insertMissingReferenceDataRow(
                                db: deviceDb,
                                tableName: tableName,
                                recordId: recordId,
                                rowData: changeData,
                                validColumns: validColumns,
                              );
                              if (inserted) {
                                applied++;
                                changeApplied = true;
                              } else {
                                failed++;
                              }
                            }
                          } else {
                            failed++;
                          }
                        } else {
                          failed++;
                        }
                        break;

                      case 3: // delete
                        await deleteCentralSyncRow(
                          db: deviceDb,
                          tableName: tableName,
                          recordId: recordId,
                          values: changeData ?? const <String, dynamic>{},
                        );
                        applied++;
                        changeApplied = true;
                        break;
                    }

                    if (changeApplied && changeLogId != null) {
                      acknowledgedChangeLogIds.add(changeLogId);
                    }
                    if (changeApplied) {
                      appliedChanges.add(normalizedChange);
                    }
                  } catch (e) {
                    failed++;
                    print(
                        '[CentralServerManager] data_sync error for $tableName: $e');
                  }
                }
              }),
          operation: 'data_sync $tableName source apply');

      print(
        '[CentralServerManager] data_sync $tableName: $applied applied, $failed failed',
      );

      if (tableName == 'Sales' && applied > 0) {
        final salesBackfill = SalesPerDayBackfillService(deviceDb);
        await salesBackfill
            .refreshDays(_extractSalesDatesFromChanges(appliedChanges));
      }

      var downstreamIntentRecorded = true;
      if (applied > 0) {
        downstreamIntentRecorded = await _stageDownstreamWorkForDataSync(
          client: client,
          sourceStoreId: dbKey,
          sourceRequestId: sourceRequestId,
          tableName: tableName,
          changes: appliedChanges,
          targetStoreKeys: targetStoreKeys,
        );
        if (!downstreamIntentRecorded) {
          print(
            '[CentralServerManager] Downstream staging failed before '
            'acknowledging data_sync "$tableName" from '
            'device "$deviceId" store "$dbKey"',
          );
        } else {
          unawaited(_drainDownstreamSyncOutbox(limit: 50));
        }
      }

      var terminalReplicasSynchronized = true;
      if (applied > 0 && !isReferenceData(tableName)) {
        terminalReplicasSynchronized = liveCaptureTables.contains(tableName)
            ? await _syncControlReplicasFromAuthoritativeStoreState(
                client: client,
                syncServer: syncServer,
                sourceStoreId: dbKey,
              )
            : await _mirrorDataSyncChangesToControlReplicas(
                client: client,
                syncServer: syncServer,
                sourceStoreId: dbKey,
                tableName: tableName,
                changes: appliedChanges,
              );
        if (!terminalReplicasSynchronized) {
          print(
            '[CentralServerManager] Terminal replica synchronization failed '
            'before acknowledging data_sync "$tableName" from "$dbKey"',
          );
        }
      }

      final ack = buildDataSyncAckDecision(
        tableName: tableName,
        totalChanges: changes.length,
        acknowledgedChangeLogIds: acknowledgedChangeLogIds,
        applied: applied,
        failed: failed,
        downstreamIntentRecorded: downstreamIntentRecorded,
        terminalReplicasSynchronized: terminalReplicasSynchronized,
      );

      if (connectionId != null && requestId != null && requestId.isNotEmpty) {
        if (ack.success) {
          await _storeProcessedSyncRequest(
            clientId: client.clientId,
            storeId: dbKey,
            deviceId: deviceId,
            requestId: requestId,
            tableName: tableName,
            payloadHash: requestFingerprint,
            acknowledgedChangeLogIds: ack.acknowledgedChangeLogIds,
            applied: ack.applied,
            failed: ack.failed,
            error: ack.error,
          );
        }
        syncServer.sendDataSyncAck(
          connectionId,
          requestId: requestId,
          tableName: tableName,
          acknowledgedChangeLogIds: ack.acknowledgedChangeLogIds,
          applied: ack.applied,
          failed: ack.failed,
          deviceId: deviceId,
          error: ack.error,
        );
      }

      if (shouldBroadcastDataSync(
        tableName: tableName,
        applied: applied,
        downstreamIntentRecorded: downstreamIntentRecorded,
        terminalReplicasSynchronized: terminalReplicasSynchronized,
      )) {
        _broadcastDataSyncToControlDevices(
          syncServer: syncServer,
          storeId: dbKey,
          tableName: tableName,
          changes: appliedChanges,
          sourceStoreId: dbKey,
          sourceTermId: deviceId,
          sourceRequestId: sourceRequestId,
          excludeDeviceId: isControlSource ? deviceId : null,
        );
        if (isReferenceData(tableName)) {
          _broadcastDataSyncToStoreServerDevices(
            syncServer: syncServer,
            storeId: dbKey,
            tableName: tableName,
            changes: appliedChanges,
            sourceStoreId: dbKey,
            sourceTermId: deviceId,
            sourceRequestId: sourceRequestId,
            excludeDeviceId: deviceId,
          );
        }
      }

      // Update last sync time
      await _clientRepo.updateLastSync(client.clientId);
    } catch (e) {
      print(
        '[CentralServerManager] Error handling data_sync from "${client.clientId}": $e',
      );
      sendRejectedAck('Central failed to process data_sync: $e');
    }
  }

  Future<Map<String, dynamic>?> _loadProcessedSyncRequest({
    required String clientId,
    required String storeId,
    required String deviceId,
    required String requestId,
    required String tableName,
  }) async {
    final rows = await _centralDb.rawQuery(
      '''
        SELECT
          [PayloadHash],
          [AcknowledgedChangeLogIdsJson],
          [Applied],
          [Failed],
          [Error]
        FROM [dbo].[$_processedSyncRequestTable]
        WHERE [ClientId] = ?
          AND [StoreId] = ?
          AND [DeviceId] = ?
          AND [RequestId] = ?
          AND [TableName] = ?
      ''',
      [clientId, storeId, deviceId, requestId, tableName],
    );

    if (rows.isEmpty) {
      return null;
    }

    final row = rows.first;
    final acknowledgedRaw = row['AcknowledgedChangeLogIdsJson']?.toString();
    List<int> acknowledgedChangeLogIds;
    if (acknowledgedRaw == null || acknowledgedRaw.isEmpty) {
      acknowledgedChangeLogIds = const <int>[];
    } else {
      try {
        acknowledgedChangeLogIds =
            (jsonDecode(acknowledgedRaw) as List<dynamic>)
                .map(
                  (value) => value is num
                      ? value.toInt()
                      : int.tryParse(value.toString()),
                )
                .whereType<int>()
                .toList();
      } catch (_) {
        acknowledgedChangeLogIds = const <int>[];
      }
    }

    return {
      'payloadHash': row['PayloadHash']?.toString(),
      'acknowledgedChangeLogIds': acknowledgedChangeLogIds,
      'applied': row['Applied'] is num
          ? (row['Applied'] as num).toInt()
          : int.tryParse(row['Applied']?.toString() ?? '') ?? 0,
      'failed': row['Failed'] is num
          ? (row['Failed'] as num).toInt()
          : int.tryParse(row['Failed']?.toString() ?? '') ?? 0,
      'error': row['Error']?.toString(),
    };
  }

  Future<void> _storeProcessedSyncRequest({
    required String clientId,
    required String storeId,
    required String deviceId,
    required String requestId,
    required String tableName,
    required String payloadHash,
    required List<int> acknowledgedChangeLogIds,
    required int applied,
    required int failed,
    String? error,
  }) async {
    final existingRows = await _centralDb.rawQuery(
      '''
        SELECT [RequestId]
        FROM [dbo].[$_processedSyncRequestTable]
        WHERE [ClientId] = ?
          AND [StoreId] = ?
          AND [DeviceId] = ?
          AND [RequestId] = ?
          AND [TableName] = ?
      ''',
      [clientId, storeId, deviceId, requestId, tableName],
    );

    final values = {
      'ClientId': clientId,
      'StoreId': storeId,
      'DeviceId': deviceId,
      'RequestId': requestId,
      'TableName': tableName,
      'PayloadHash': payloadHash,
      'AcknowledgedChangeLogIdsJson': jsonEncode(acknowledgedChangeLogIds),
      'Applied': applied,
      'Failed': failed,
      'Error': error,
      'UpdatedAt': DateTime.now().toIso8601String(),
    };

    if (existingRows.isEmpty) {
      await _centralDb.insert(_processedSyncRequestTable, values);
      return;
    }

    await _centralDb.update(
      _processedSyncRequestTable,
      {
        'PayloadHash': values['PayloadHash'],
        'AcknowledgedChangeLogIdsJson': values['AcknowledgedChangeLogIdsJson'],
        'Applied': values['Applied'],
        'Failed': values['Failed'],
        'Error': values['Error'],
        'UpdatedAt': values['UpdatedAt'],
      },
      where:
          'ClientId = ? AND StoreId = ? AND DeviceId = ? AND RequestId = ? AND TableName = ?',
      whereArgs: [clientId, storeId, deviceId, requestId, tableName],
    );
  }

  void _startDownstreamOutboxRetryLoop() {
    _downstreamOutboxRetryTimer?.cancel();
    _downstreamOutboxRetryTimer = Timer.periodic(
      _downstreamOutboxRetryInterval,
      (_) => unawaited(_drainDownstreamSyncOutbox()),
    );
  }

  Future<void> _ensureDownstreamSyncOutboxSchema() async {
    await _centralDb.execute('''
      IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = '$_downstreamSyncOutboxTable')
      CREATE TABLE [dbo].[$_downstreamSyncOutboxTable] (
        [ID] [int] IDENTITY(1,1) NOT NULL PRIMARY KEY,
        [DedupeKey] [nvarchar](128) NOT NULL,
        [ClientId] [nvarchar](100) NOT NULL,
        [Port] [int] NOT NULL,
        [SourceStoreId] [nvarchar](100) NOT NULL,
        [SourceRequestId] [nvarchar](255) NULL,
        [TaskType] [nvarchar](64) NOT NULL,
        [TableName] [nvarchar](255) NOT NULL,
        [TargetStoreId] [nvarchar](100) NULL,
        [TargetStoreKeysJson] [nvarchar](max) NULL,
        [ChangesJson] [nvarchar](max) NOT NULL,
        [Status] [nvarchar](32) NOT NULL DEFAULT 'pending',
        [RetryCount] [int] NOT NULL DEFAULT 0,
        [CreatedAt] [nvarchar](64) NOT NULL,
        [LastAttemptAt] [nvarchar](64) NULL,
        [LastError] [nvarchar](1000) NULL,
        CONSTRAINT [UQ_${_downstreamSyncOutboxTable}_DedupeKey] UNIQUE ([DedupeKey])
      )
    ''');
    await _centralDb.execute('''
      IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_NAME = '$_downstreamSyncOutboxTable'
          AND COLUMN_NAME = 'SourceRequestId'
      )
      ALTER TABLE [dbo].[$_downstreamSyncOutboxTable]
        ADD [SourceRequestId] [nvarchar](255) NULL
    ''');
    await _centralDb.execute('''
      IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = 'IX_${_downstreamSyncOutboxTable}_Pending'
          AND object_id = OBJECT_ID('dbo.$_downstreamSyncOutboxTable')
      )
      CREATE INDEX [IX_${_downstreamSyncOutboxTable}_Pending]
        ON [dbo].[$_downstreamSyncOutboxTable] ([Status], [ID])
    ''');
  }

  Future<bool> _stageDownstreamWorkForDataSync({
    required CentralClient client,
    required String sourceStoreId,
    required String sourceRequestId,
    required String tableName,
    required List<dynamic> changes,
    Set<String>? targetStoreKeys,
  }) async {
    try {
      if (isReferenceData(tableName)) {
        await _stageDownstreamSyncOutboxTask(
          client: client,
          sourceStoreId: sourceStoreId,
          sourceRequestId: sourceRequestId,
          taskType: _downstreamTaskReferencePropagation,
          tableName: tableName,
          changes: changes,
          targetStoreKeys: targetStoreKeys,
        );
      }

      if (shouldReplicateToMaster(tableName) && !isReferenceData(tableName)) {
        await _stageDownstreamSyncOutboxTask(
          client: client,
          sourceStoreId: sourceStoreId,
          sourceRequestId: sourceRequestId,
          taskType: _downstreamTaskTransactionalMaster,
          tableName: tableName,
          changes: changes,
        );
      }

      return true;
    } catch (e) {
      print(
        '[CentralServerManager] Failed to stage downstream intent for '
        '$tableName from "$sourceStoreId": $e',
      );
      return false;
    }
  }

  Future<void> _stageDownstreamSyncOutboxTask({
    required CentralClient client,
    required String sourceStoreId,
    required String sourceRequestId,
    required String taskType,
    required String tableName,
    required List<dynamic> changes,
    Set<String>? targetStoreKeys,
    String? targetStoreId,
  }) async {
    await _ensureDownstreamSyncOutboxSchema();

    List<String>? sortedTargets;
    if (targetStoreKeys != null) {
      sortedTargets = targetStoreKeys.toList()..sort();
    }
    final changesJson = jsonEncode(changes);
    final dedupeKey = _downstreamOutboxDedupeKey(
      client: client,
      sourceStoreId: sourceStoreId,
      sourceRequestId: sourceRequestId,
      taskType: taskType,
      tableName: tableName,
      changesJson: changesJson,
      targetStoreId: targetStoreId,
      targetStoreKeys: sortedTargets,
    );

    await _centralDb.withTransaction(() async {
      final existingRows = await _centralDb.query(
        _downstreamSyncOutboxTable,
        where: 'DedupeKey = ?',
        whereArgs: [dedupeKey],
      );
      if (existingRows.isNotEmpty) {
        return;
      }

      await _centralDb.insert(_downstreamSyncOutboxTable, {
        'DedupeKey': dedupeKey,
        'ClientId': client.clientId,
        'Port': client.port,
        'SourceStoreId': sourceStoreId,
        'SourceRequestId': sourceRequestId,
        'TaskType': taskType,
        'TableName': tableName,
        'TargetStoreId': targetStoreId,
        'TargetStoreKeysJson':
            sortedTargets == null ? null : jsonEncode(sortedTargets),
        'ChangesJson': changesJson,
        'Status': 'pending',
        'RetryCount': 0,
        'CreatedAt': DateTime.now().toIso8601String(),
        'LastAttemptAt': null,
        'LastError': null,
      });
    });
  }

  String _downstreamOutboxDedupeKey({
    required CentralClient client,
    required String sourceStoreId,
    required String sourceRequestId,
    required String taskType,
    required String tableName,
    required String changesJson,
    String? targetStoreId,
    List<String>? targetStoreKeys,
  }) {
    final raw = [
      client.clientId,
      client.port.toString(),
      sourceStoreId,
      sourceRequestId,
      taskType,
      tableName,
      targetStoreId ?? '',
      targetStoreKeys?.join(',') ?? 'all_stores',
      changesJson,
    ].join('|');
    return sha256.convert(utf8.encode(raw)).toString();
  }

  Future<Set<int>> _drainDownstreamSyncOutbox({int limit = 100}) async {
    if (_isDrainingDownstreamOutbox) {
      return const <int>{};
    }

    await _ensureDownstreamSyncOutboxSchema();
    _isDrainingDownstreamOutbox = true;
    final flushedIds = <int>{};
    final safeLimit = limit.clamp(1, 500).toInt();
    final scanLimit = (safeLimit * 5).clamp(1, 500).toInt();
    try {
      final now = DateTime.now();
      final rows = await _centralDb.rawQuery(
        'SELECT TOP $scanLimit * FROM [dbo].[$_downstreamSyncOutboxTable] '
        'WHERE [Status] = ? ORDER BY [ID] ASC',
        ['pending'],
      );

      var processedRows = 0;
      for (final row in rows) {
        if (processedRows >= safeLimit) {
          break;
        }
        if (!_isDownstreamOutboxRowReady(row, now)) {
          continue;
        }

        final outboxId = _coerceInt(row['ID']);
        if (outboxId == null) {
          continue;
        }

        final retryCount = _coerceInt(row['RetryCount']) ?? 0;
        processedRows++;
        try {
          final success = await _applyDownstreamOutboxRow(row);
          if (!success) {
            await _markDownstreamOutboxAttempt(
              outboxId,
              retryCount: retryCount,
              error: 'Downstream replication returned failure',
            );
            continue;
          }

          await _centralDb.delete(
            _downstreamSyncOutboxTable,
            where: 'ID = ?',
            whereArgs: [outboxId],
          );
          flushedIds.add(outboxId);
        } catch (e) {
          await _markDownstreamOutboxAttempt(
            outboxId,
            retryCount: retryCount,
            error: e.toString(),
          );
        }
      }
    } catch (e) {
      print('[CentralServerManager] Error draining downstream sync outbox: $e');
    } finally {
      _isDrainingDownstreamOutbox = false;
    }

    return flushedIds;
  }

  Future<void> _markDownstreamOutboxAttempt(
    int outboxId, {
    required int retryCount,
    required String error,
  }) async {
    await _centralDb.update(
      _downstreamSyncOutboxTable,
      {
        'LastAttemptAt': DateTime.now().toIso8601String(),
        'RetryCount': retryCount + 1,
        'LastError': error.length > 1000 ? error.substring(0, 1000) : error,
      },
      where: 'ID = ?',
      whereArgs: [outboxId],
    );
  }

  Future<bool> _applyDownstreamOutboxRow(Map<String, dynamic> row) async {
    final clientId = row['ClientId']?.toString() ?? '';
    final port = _coerceInt(row['Port']) ?? 0;
    final sourceStoreId = row['SourceStoreId']?.toString() ?? '';
    final sourceRequestId =
        row['SourceRequestId']?.toString().isNotEmpty == true
            ? row['SourceRequestId'].toString()
            : row['DedupeKey']?.toString() ?? const Uuid().v4();
    final taskType = row['TaskType']?.toString() ?? '';
    final tableName = row['TableName']?.toString() ?? '';
    final changesRaw = row['ChangesJson']?.toString() ?? '[]';
    if (clientId.isEmpty ||
        port <= 0 ||
        sourceStoreId.isEmpty ||
        tableName.isEmpty) {
      return false;
    }

    final decodedChanges = jsonDecode(changesRaw);
    if (decodedChanges is! List) {
      return false;
    }
    final changes = decodedChanges
        .whereType<Map>()
        .map((change) => Map<String, dynamic>.from(change))
        .toList(growable: false);

    Set<String>? targetStoreKeys;
    final targetStoreKeysRaw = row['TargetStoreKeysJson']?.toString();
    if (targetStoreKeysRaw != null && targetStoreKeysRaw.isNotEmpty) {
      final decodedTargets = jsonDecode(targetStoreKeysRaw);
      if (decodedTargets is List) {
        targetStoreKeys = decodedTargets
            .map((value) => value?.toString().trim() ?? '')
            .where((value) => value.isNotEmpty)
            .toSet();
      }
    }

    final client = CentralClient(
      clientId: clientId,
      port: port,
      databaseName: _dbManager.buildDatabaseName(clientId, port),
    );

    return _withSqlTransientRetry(() async {
      switch (taskType) {
        case _downstreamTaskReferenceMaster:
          return _replicateChangesToMasterDb(client, tableName, changes);
        case _downstreamTaskTransactionalMaster:
          return _replicateTransactionalChangesToMasterDb(
            client,
            tableName,
            changes,
            sourceStoreId: sourceStoreId,
          );
        case _downstreamTaskReferenceFanout:
          return _fanOutReferenceData(
            client: client,
            syncServer: _syncServers[clientId],
            sourceStoreKey: sourceStoreId,
            sourceRequestId: sourceRequestId,
            tableName: tableName,
            changes: changes,
            targetStoreKeys: targetStoreKeys,
          );
        case _downstreamTaskReferencePropagation:
          final masterSucceeded =
              await _replicateChangesToMasterDb(client, tableName, changes);
          if (!masterSucceeded) {
            return false;
          }
          final fanoutSucceeded = await _fanOutReferenceData(
            client: client,
            syncServer: _syncServers[clientId],
            sourceStoreKey: sourceStoreId,
            sourceRequestId: sourceRequestId,
            tableName: tableName,
            changes: changes,
            targetStoreKeys: targetStoreKeys,
          );
          final sourceMirrorSucceeded =
              await _mirrorDataSyncChangesToControlReplicas(
            client: client,
            syncServer: _syncServers[clientId],
            sourceStoreId: sourceStoreId,
            tableName: tableName,
            changes: changes,
          );
          return fanoutSucceeded && sourceMirrorSucceeded;
        default:
          return false;
      }
    }, operation: 'downstream outbox $taskType $tableName');
  }

  Duration _downstreamOutboxRetryDelay(int retryCount) {
    if (retryCount <= 0) {
      return Duration.zero;
    }

    final exponent = (retryCount - 1).clamp(0, 4);
    final multiplier = 1 << exponent;
    final delay = Duration(
      milliseconds: _downstreamOutboxRetryInterval.inMilliseconds * multiplier,
    );
    const maxDelay = Duration(minutes: 5);
    return delay > maxDelay ? maxDelay : delay;
  }

  bool _isDownstreamOutboxRowReady(
    Map<String, dynamic> row,
    DateTime now,
  ) {
    final retryCount = _coerceInt(row['RetryCount']) ?? 0;
    if (retryCount <= 0) {
      return true;
    }

    final lastAttemptRaw = row['LastAttemptAt']?.toString();
    if (lastAttemptRaw == null || lastAttemptRaw.isEmpty) {
      return true;
    }

    final lastAttemptAt = DateTime.tryParse(lastAttemptRaw);
    if (lastAttemptAt == null) {
      return true;
    }

    final retryDelay = _downstreamOutboxRetryDelay(retryCount);
    return now.difference(lastAttemptAt) >= retryDelay;
  }

  Future<String> _resolveDatabaseName(
    DatabaseProvider db, {
    required String fallbackName,
  }) async {
    try {
      final rows = await db.rawQuery('SELECT DB_NAME() AS DbName');
      final dbName = rows.firstOrNull?['DbName']?.toString().trim();
      if (dbName != null && dbName.isNotEmpty) {
        return dbName;
      }
    } catch (_) {}
    return fallbackName;
  }

  static const Duration _defaultRestoreBatchAckTimeout = Duration(
    seconds: 10,
  );
  static const Duration _controlRestoreBatchAckTimeout = Duration(
    seconds: 30,
  );
  static const Map<String, Set<String>> _controlRestoreExcludedColumns = {
    'Company': {'Logo', 'LogoBase64', 'LogoFilename'},
  };

  static const String _restoreTraceTableName = 'MenuItem';

  bool _shouldTraceRestoreTable(String tableName) {
    return tableName == _restoreTraceTableName;
  }

  String _restoreTraceRowSummary(List<Map<String, dynamic>> rows) {
    if (rows.isEmpty) {
      return 'rows=0 ids=[]';
    }

    final ids = rows
        .map((row) => row['ID'] ?? row['id'])
        .map((value) => int.tryParse(value?.toString() ?? ''))
        .whereType<int>()
        .toList()
      ..sort();

    if (ids.isEmpty) {
      return 'rows=${rows.length} ids=<unavailable>';
    }

    final sample = ids.length <= 30
        ? ids.join(',')
        : '${ids.take(12).join(',')} ... ${ids.skip(ids.length - 12).join(',')}';
    return 'rows=${rows.length} minId=${ids.first} maxId=${ids.last} ids=[$sample]';
  }

  Map<String, dynamic> _sanitizeControlRestoreRow(
    String tableName,
    Map<String, dynamic> row,
  ) {
    final excludedColumns = _controlRestoreExcludedColumns[tableName];
    if (excludedColumns == null || excludedColumns.isEmpty) {
      return row;
    }

    final sanitized = Map<String, dynamic>.from(row);
    for (final column in excludedColumns) {
      sanitized.remove(column);
    }
    return sanitized;
  }

  /// Handles a restore request from a TPV.
  /// Reads ALL tables from the client's Central database and sends them back
  /// as batched `restore_data` messages, followed by `restore_complete`.
  Future<void> _handleRestoreRequest(
    CentralClient client,
    ClientSyncServer syncServer,
    Map<String, dynamic> data,
  ) async {
    final requestStopwatch = Stopwatch()..start();
    final connectionId = data['_connectionId'] as String;
    final deviceId = data['_deviceId'] as String? ?? 'unknown';
    final requestId = data['requestId']?.toString() ??
        'restore_${client.clientId}_${deviceId}_${DateTime.now().millisecondsSinceEpoch}';
    final supportsTransferBatchAck = syncServer.supportsTransferBatchAck(
      deviceId,
    );
    const int maxBatchAttempts = 3;

    // Same table list used for initial sync — ordered by FK dependencies.
    final requestedTables = (data['tables'] as List?)
        ?.map((table) => table.toString().trim())
        .where((table) => table.isNotEmpty)
        .toList();
    final tables = (requestedTables == null || requestedTables.isEmpty)
        ? kCentralSyncTableOrder
        : filterCentralSyncTables(requestedTables);

    final requestedStoreId = data['storeId'] as String?;
    final isControlDevice = syncServer.isControlDevice(deviceId);
    final capabilities = data['capabilities'];
    final supportsRestoreReadCut =
        capabilities is Map && capabilities['restoreReadCut'] == true;
    if (isControlDevice && !supportsRestoreReadCut) {
      syncServer.sendRestoreError(
        connectionId,
        requestId: requestId,
        error: StateError(
          'Control restore requires capabilities.restoreReadCut '
          'to protect the snapshot from older in-flight events',
        ),
        deviceId: deviceId,
      );
      return;
    }
    final sourceStoreId = isControlDevice
        ? (requestedStoreId ?? syncServer.getDeviceStoreId(deviceId))
        : requestedStoreId;

    if (isControlDevice) {
      if (sourceStoreId == null || sourceStoreId.isEmpty) {
        final error = StateError(
          'El terminal de control $deviceId no tiene tienda seleccionada '
          'para restaurar.',
        );
        LoggingUtil.warning(
          '[CentralServerManager] Restore request $requestId rejected: $error',
        );
        syncServer.sendRestoreError(
          connectionId,
          requestId: requestId,
          error: error,
          deviceId: deviceId,
        );
        return;
      }
    }

    final dbKey = isControlDevice ? deviceId : (sourceStoreId ?? deviceId);
    final restoreDbKey = isControlDevice ? sourceStoreId! : dbKey;
    final expectedRestoreDbName = _dbManager.buildDatabaseName(
      client.clientId,
      client.port,
      storeId: restoreDbKey,
    );

    LoggingUtil.info(
      '[CentralServerManager] Restore request from "${client.clientId}" '
      '(device $deviceId, source store "${sourceStoreId ?? dbKey}", '
      'target "$dbKey", restoreDb="$restoreDbKey", '
      'physicalDb="$expectedRestoreDbName")',
    );
    LoggingUtil.info(
      '[CentralServerManager] Restore request $requestId will process '
      '${tables.length} table(s): ${tables.join(', ')}',
    );

    final batchSize = isControlDevice ? 250 : 100;
    final restoreBatchAckTimeout = isControlDevice
        ? _controlRestoreBatchAckTimeout
        : _defaultRestoreBatchAckTimeout;
    LoggingUtil.info(
      '[CentralServerManager] Restore batching for $deviceId: '
      'batchSize=$batchSize controlDevice=$isControlDevice '
      'ackTimeout=${restoreBatchAckTimeout.inSeconds}s',
    );
    syncServer.beginRestoreSession(
      deviceId,
      requestId,
      supportsRestoreReadCut: supportsRestoreReadCut,
    );
    if (isControlDevice) {
      LoggingUtil.info(
        '[CentralServerManager] Buffering control live events for '
        '$deviceId while restore $requestId is in progress',
      );
      syncServer.sendRestoreProgress(
        connectionId,
        requestId: requestId,
        stage: 'snapshotting',
        message: 'Central está preparando el snapshot de la tienda.',
        deviceId: deviceId,
      );
    }

    CentralRestoreSnapshot? pinnedSnapshot;
    try {
      int totalTablesWithData = 0;
      int totalRowsSent = 0;

      bool isSupersededRestoreError(Object error) {
        return error is StateError &&
            error.toString().contains('was superseded by');
      }

      void ensureRestoreSessionIsCurrent() {
        if (!syncServer.isActiveRestoreSession(deviceId, requestId)) {
          final activeRequestId = syncServer.currentRestoreRequestId(deviceId);
          throw StateError(
            'Restore request $requestId was superseded by '
            '${activeRequestId ?? '<none>'} for device $deviceId',
          );
        }
      }

      Future<void> sendRestoreBatch({
        required String tableName,
        required List<Map<String, dynamic>> records,
        required int batchNumber,
        required int totalBatches,
      }) async {
        for (var attempt = 1; attempt <= maxBatchAttempts; attempt++) {
          ensureRestoreSessionIsCurrent();
          syncServer.sendRestoreData(
            connectionId,
            requestId: requestId,
            tableName: tableName,
            records: records,
            batchNumber: batchNumber,
            totalBatches: totalBatches,
            deviceId: deviceId,
          );
          if (!supportsTransferBatchAck) {
            return;
          }

          final ack = await syncServer.waitForRestoreBatchAck(
            deviceId: deviceId,
            requestId: requestId,
            tableName: tableName,
            batchNumber: batchNumber,
            timeout: restoreBatchAckTimeout,
          );
          if (ack != null) {
            return;
          }

          ensureRestoreSessionIsCurrent();

          if (attempt == maxBatchAttempts) {
            throw StateError(
              'Timed out waiting for restore_batch_ack for $tableName '
              'batch $batchNumber/$totalBatches',
            );
          }

          LoggingUtil.warning(
            '[CentralServerManager] Retrying restore_data $tableName '
            'batch $batchNumber/$totalBatches for $deviceId '
            '(attempt ${attempt + 1}/$maxBatchAttempts)',
          );
        }
      }

      Future<void> sendRestoreCompletion() async {
        for (var attempt = 1; attempt <= maxBatchAttempts; attempt++) {
          ensureRestoreSessionIsCurrent();
          syncServer.sendRestoreComplete(
            connectionId,
            requestId: requestId,
            totalTables: totalTablesWithData,
            totalRows: totalRowsSent,
            deviceId: deviceId,
          );
          if (!supportsTransferBatchAck) {
            return;
          }

          final ack = await syncServer.waitForRestoreBatchAck(
            deviceId: deviceId,
            requestId: requestId,
            tableName: '__complete__',
            batchNumber: 1,
            timeout: restoreBatchAckTimeout,
          );
          if (ack != null) {
            return;
          }

          ensureRestoreSessionIsCurrent();

          if (attempt == maxBatchAttempts) {
            throw StateError(
              'Timed out waiting for restore_batch_ack for restore_complete '
              'request $requestId',
            );
          }

          LoggingUtil.warning(
            '[CentralServerManager] Retrying restore_complete for $deviceId '
            '(attempt ${attempt + 1}/$maxBatchAttempts)',
          );
        }
      }

      // Get the per-store database
      final deviceDb = await _dbManager.getClientProvider(
        client.clientId,
        client.port,
        storeId: restoreDbKey,
      );
      final actualRestoreDbName = await _resolveDatabaseName(
        deviceDb,
        fallbackName: expectedRestoreDbName,
      );
      LoggingUtil.info(
        '[CentralServerManager] Restore request $requestId '
        'using Central physical database "$actualRestoreDbName" '
        'for restoreDbKey "$restoreDbKey"',
      );
      ensureRestoreSessionIsCurrent();
      if (isControlDevice) {
        final queueKey = '${client.clientId}-$restoreDbKey-dataSync';
        final predecessor = _syncLocks[queueKey] ?? Future<void>.value();
        final capture = predecessor.then((_) {
          ensureRestoreSessionIsCurrent();
          return captureCentralRestoreSnapshot(
            db: deviceDb,
            tables: tables,
            sanitizeRow: _sanitizeControlRestoreRow,
            onTableCaptured: (table, completedTables, totalTables) {
              syncServer.sendRestoreProgress(
                connectionId,
                requestId: requestId,
                stage: 'snapshotting',
                message:
                  'Preparando snapshot ($completedTables/$totalTables): $table',
                deviceId: deviceId,
              );
            },
            captureReplayCut: () =>
                syncServer.captureRestoreReplayCut(deviceId, requestId),
          );
        });
        _syncLocks[queueKey] = capture.then<void>(
          (_) {},
          onError: (Object _, StackTrace __) {},
        );
        pinnedSnapshot = await capture;
        ensureRestoreSessionIsCurrent();
        syncServer.discardRestoreEventsCoveredBySnapshot(
          deviceId,
          requestId,
          pinnedSnapshot,
        );
        // The client applies its already-received prefix before ACKing this
        // boundary. No restore rows are sent until that FIFO barrier completes.
        final boundaryAck = syncServer.waitForRestoreBatchAck(
          deviceId: deviceId,
          requestId: requestId,
          tableName: '__read_cut__',
          batchNumber: 1,
          timeout: restoreBatchAckTimeout,
        );
        await syncServer.sendRestoreReadCut(
          connectionId,
          deviceId: deviceId,
          requestId: requestId,
          tables: pinnedSnapshot.tables,
        );
        if (await boundaryAck == null) {
          throw StateError('Timed out waiting for restore read-cut ACK');
        }
        ensureRestoreSessionIsCurrent();
      }
      syncServer.sendRestoreProgress(
        connectionId,
        requestId: requestId,
        stage: 'source_ready',
        message: 'Central ha preparado los datos de la tienda.',
        deviceId: deviceId,
      );

      for (var tableIndex = 0; tableIndex < tables.length; tableIndex++) {
        ensureRestoreSessionIsCurrent();
        final tableName = tables[tableIndex];
        final tableStopwatch = Stopwatch()..start();
        LoggingUtil.info(
          '[CentralServerManager] Restore request $requestId '
          'table ${tableIndex + 1}/${tables.length} $tableName: reading rows '
          'from store "$restoreDbKey"',
        );
        try {
          if (liveCaptureTables.contains(tableName)) {
            try {
              final columnMetadata = await deviceDb.rawQuery(
                'SELECT TABLE_SCHEMA, COLUMN_NAME, DATA_TYPE, IS_NULLABLE '
                'FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = ? '
                'ORDER BY TABLE_SCHEMA, ORDINAL_POSITION',
                [tableName],
              );
              LoggingUtil.info(
                '[CentralServerManager] Live table schema: ${jsonEncode({
                  'clientId': client.clientId,
                  'storeId': restoreDbKey,
                  'deviceId': deviceId,
                  'database': actualRestoreDbName,
                  'requestId': requestId,
                  'tableName': tableName,
                  'stagedRowCount': pinnedSnapshot?.rowCountFor(tableName),
                  'columns': columnMetadata,
                })}',
              );
            } catch (error) {
              LoggingUtil.warning(
                '[CentralServerManager] Live table schema diagnostics unavailable '
                'client="${client.clientId}" store="$restoreDbKey" '
                'database="$actualRestoreDbName" table=$tableName request=$requestId '
                'errorType=${error.runtimeType}',
              );
            }
          }
          if (pinnedSnapshot != null) {
            final rowCount = pinnedSnapshot.rowCountFor(tableName);
            final excludedColumns = _controlRestoreExcludedColumns[tableName];
            if (excludedColumns != null &&
                excludedColumns.isNotEmpty &&
                rowCount > 0) {
              LoggingUtil.info(
                '[CentralServerManager] Restore request $requestId '
                'table $tableName stripped control-only columns '
                '${excludedColumns.join(', ')}',
              );
            }
            LoggingUtil.info(
              '[CentralServerManager] Restore request $requestId '
              'table $tableName streaming $rowCount staged row(s)',
            );
            totalTablesWithData++;
            if (rowCount == 0) {
              await sendRestoreBatch(
                tableName: tableName,
                records: const [],
                batchNumber: 1,
                totalBatches: 1,
              );
              continue;
            }

            final totalBatches = (rowCount / batchSize).ceil();
            var batchNumber = 0;
            var streamedRows = 0;
            await for (final batch in pinnedSnapshot.chunksFor(
              tableName,
              chunkSize: batchSize,
            )) {
              ensureRestoreSessionIsCurrent();
              batchNumber++;
              streamedRows += batch.length;
              if (_shouldTraceRestoreTable(tableName)) {
                LoggingUtil.info(
                  '[CentralServerManager][RestoreTrace] request $requestId '
                  'sending $tableName batch $batchNumber/$totalBatches '
                  '${_restoreTraceRowSummary(batch)}',
                );
              }

              await sendRestoreBatch(
                tableName: tableName,
                records: batch,
                batchNumber: batchNumber,
                totalBatches: totalBatches,
              );
              totalRowsSent += batch.length;
              LoggingUtil.info(
                '[CentralServerManager] Restore $tableName batch '
                '$batchNumber/$totalBatches (${batch.length} rows) '
                '→ device $deviceId store $dbKey',
              );
              await Future.delayed(const Duration(milliseconds: 50));
            }
            if (streamedRows != rowCount) {
              throw StateError(
                'Pinned restore snapshot for $tableName contained '
                '$rowCount rows but streamed $streamedRows',
              );
            }
            continue;
          }

          final queriedRows = await OperatorSyncVersions(deviceDb).snapshotRows(tableName, await deviceDb.query(tableName));
          final rows = isControlDevice
              ? queriedRows
                  .map((row) => _sanitizeControlRestoreRow(tableName, row))
                  .toList(growable: false)
              : queriedRows;
          if (_shouldTraceRestoreTable(tableName)) {
            LoggingUtil.info(
              '[CentralServerManager][RestoreTrace] request $requestId '
              'table $tableName source "$restoreDbKey" queried '
              '${_restoreTraceRowSummary(queriedRows)}',
            );
          }
          LoggingUtil.info(
            '[CentralServerManager] Restore request $requestId '
            'table $tableName read ${rows.length} row(s) in '
            '${tableStopwatch.elapsedMilliseconds}ms',
          );
          if (rows.isEmpty) continue;

          totalTablesWithData++;
          final totalBatches = (rows.length / batchSize).ceil();

          for (int i = 0; i < rows.length; i += batchSize) {
            final batch = rows.sublist(
              i,
              i + batchSize > rows.length ? rows.length : i + batchSize,
            );
            final batchNum = (i ~/ batchSize) + 1;

            if (_shouldTraceRestoreTable(tableName)) {
              LoggingUtil.info(
                '[CentralServerManager][RestoreTrace] request $requestId '
                'sending $tableName batch $batchNum/$totalBatches '
                '${_restoreTraceRowSummary(batch)}',
              );
            }

            await sendRestoreBatch(
              tableName: tableName,
              records: batch,
              batchNumber: batchNum,
              totalBatches: totalBatches,
            );

            totalRowsSent += batch.length;

            LoggingUtil.info(
              '[CentralServerManager] Restore $tableName batch $batchNum/$totalBatches '
              '(${batch.length} rows) → device $deviceId store $dbKey',
            );

            // Small delay between batches to avoid flooding WebSocket
            await Future.delayed(const Duration(milliseconds: 50));
          }
        } catch (e) {
          if (isControlDevice || isSupersededRestoreError(e)) {
            rethrow;
          }
          LoggingUtil.warning(
            '[CentralServerManager] Error reading $tableName for restore: $e',
          );
        }
      }

      // Send restore_complete
      await sendRestoreCompletion();

      LoggingUtil.info(
        '[CentralServerManager] Restore complete for "${client.clientId}" '
        '($totalTablesWithData tables, $totalRowsSent rows, '
        'elapsed=${requestStopwatch.elapsedMilliseconds}ms)',
      );
    } on StateError catch (error) {
      if (error.toString().contains('was superseded by')) {
        LoggingUtil.info(
          '[CentralServerManager] Aborting superseded restore request '
          '$requestId for device $deviceId: $error',
        );
      } else {
        LoggingUtil.warning(
          '[CentralServerManager] Restore request $requestId failed for '
          'device $deviceId: $error',
        );
        if (isControlDevice) {
          await syncServer.failRestoreSession(deviceId, requestId, error);
        } else {
          syncServer.sendRestoreError(
            connectionId,
            requestId: requestId,
            error: error,
            deviceId: deviceId,
          );
        }
      }
    } catch (error) {
      LoggingUtil.warning(
        '[CentralServerManager] Restore request $requestId failed for '
        'device $deviceId: $error',
      );
      if (isControlDevice) {
        await syncServer.failRestoreSession(deviceId, requestId, error);
      } else {
        syncServer.sendRestoreError(
          connectionId,
          requestId: requestId,
          error: error,
          deviceId: deviceId,
        );
      }
    } finally {
      try {
        await pinnedSnapshot?.dispose();
      } catch (error) {
        LoggingUtil.warning(
          '[CentralServerManager] Failed to delete restore snapshot for '
          '$requestId: $error',
        );
      }
      await syncServer.endRestoreSession(deviceId, requestId);
      if (isControlDevice) {
        LoggingUtil.info(
          '[CentralServerManager] Resumed control data_sync fan-out to '
          '$deviceId after restore $requestId',
        );
      }
    }
  }

  /// Handles a consistency check request from a TPV.
  /// Compares local (Central) checksums with TPV checksums and responds.
  /// If mismatches are found, Central automatically sends partial resync data.
  Future<void> _handleConsistencyRequest(
    CentralClient client,
    ClientSyncServer syncServer,
    Map<String, dynamic> data,
  ) async {
    final requestStopwatch = Stopwatch()..start();
    final connectionId = data['_connectionId'] as String;
    final deviceId = data['_deviceId'] as String? ?? 'unknown';
    final requestId = data['requestId']?.toString() ??
        'consistency_${client.clientId}_${deviceId}_${DateTime.now().millisecondsSinceEpoch}';
    final supportsTransferBatchAck = syncServer.supportsTransferBatchAck(
      deviceId,
    );
    const int maxBatchAttempts = 3;
    final tpvChecksums = data['checksums'] as Map<String, dynamic>? ?? {};

    // Same table list
    final requestedTables = (data['tables'] as List?)
        ?.map((table) => table.toString().trim())
        .where((table) => table.isNotEmpty)
        .toList();
    final tables = (requestedTables != null && requestedTables.isNotEmpty)
        ? filterCentralSyncTables(requestedTables)
        : (tpvChecksums.isNotEmpty
            ? filterCentralSyncTables(
                tpvChecksums.keys.map((key) => key.toString()),
              )
            : kCentralSyncTableOrder);

    final requestedStoreId =
        data['storeId'] as String? ?? data['sourceSTOREId'] as String?;
    final isControlDevice = syncServer.isControlDevice(deviceId);
    final sourceStoreId = isControlDevice
        ? (requestedStoreId ?? syncServer.getDeviceStoreId(deviceId))
        : requestedStoreId;

    if (isControlDevice) {
      if (sourceStoreId == null || sourceStoreId.isEmpty) {
        throw Exception(
          'El terminal de control $deviceId no tiene tienda seleccionada para comprobar consistencia.',
        );
      }
    }

    // Control consistency should compare directly against the authoritative
    // store DB. Refreshing the entire Central-side control replica first makes
    // broad startup checks scale with both replica sync and checksum work,
    // which keeps the shared consistency service busy for too long.
    final dbKey =
        isControlDevice ? sourceStoreId! : (sourceStoreId ?? deviceId);

    LoggingUtil.info(
      '[CentralServerManager] Consistency request from "${client.clientId}" '
      '(device $deviceId, source store "${sourceStoreId ?? dbKey}", '
      'target "$dbKey", ${tpvChecksums.length} tables)',
    );
    LoggingUtil.info(
      '[CentralServerManager] Consistency request $requestId will process '
      '${tables.length} table(s): ${tables.join(', ')}',
    );
    print(
      '[CentralServerManager] Consistency request client diagnostics: '
      'buildMarker=${data['clientBuildMarker'] ?? '<none>'} '
      'diagnostics=${data['clientChecksumDiagnostics'] == null ? '<none>' : _truncateConsistencyPayloadLog(jsonEncode(data['clientChecksumDiagnostics']))}',
    );
    print(
      '[CentralServerManager] Consistency payload summary: '
      '${_consistencyIncomingPayloadSummary(tpvChecksums)}',
    );
    final payloadSample = _consistencyIncomingPayloadSample(tpvChecksums);
    if (payloadSample != null) {
      print(
        '[CentralServerManager] Consistency payload sample: $payloadSample',
      );
    }

    int matchedCount = 0;
    final mismatched = <Map<String, dynamic>>[];
    final mismatchRowsByTable = <String, List<Map<String, dynamic>>>{};
    final mismatchPlansByTable = <String, ConsistencyTableDeltaPlan>{};

    // Get the per-store database
    final deviceDb = await _dbManager.getClientProvider(
      client.clientId,
      client.port,
      storeId: dbKey,
    );

    for (var tableIndex = 0; tableIndex < tables.length; tableIndex++) {
      final table = tables[tableIndex];
      final tableStopwatch = Stopwatch()..start();
      LoggingUtil.info(
        '[CentralServerManager] Consistency request $requestId '
        'table ${tableIndex + 1}/${tables.length} $table: loading Central rows '
        'from store "$dbKey"',
      );
      final tpvEntry = _consistencyChecksumEntry(tpvChecksums[table]);

      // Compute Central checksum using the same canonical algorithm and
      // request metadata (projection / ignored columns / null defaults)
      // the client used for its local checksum.
      int centralCount = 0;
      int centralChecksum = 0;
      List<Map<String, dynamic>> centralRows = const <Map<String, dynamic>>[];
      try {
        centralRows = await deviceDb.rawQuery(
          'SELECT * FROM [$table]',
        );
        final checksum =
            centralChecksumForConsistencyRows(centralRows, tpvEntry);
        centralCount = checksum.rowCount;
        centralChecksum = checksum.checksum;
      } catch (_) {
        // Table may not exist
      }
      LoggingUtil.info(
        '[CentralServerManager] Consistency request $requestId '
        'table $table loaded $centralCount row(s) in '
        '${tableStopwatch.elapsedMilliseconds}ms',
      );

      // Get TPV checksum
      final tpvCount = (tpvEntry?['rowCount'] as num?)?.toInt() ?? 0;
      final tpvChecksum = (tpvEntry?['checksum'] as num?)?.toInt() ?? 0;
      final requestPrimaryKeyColumns =
          _consistencyPrimaryKeyColumns(tpvEntry?['primaryKeyColumns']);
      final requestRowFingerprints = tpvEntry?['rowFingerprints'];

      if (tpvCount == centralCount && tpvChecksum == centralChecksum) {
        matchedCount++;
      } else {
        if (requestPrimaryKeyColumns.isEmpty) {
          print(
            '[CentralServerManager] Missing client PK metadata for $table: '
            'rawEntryKeys=${_consistencyIncomingEntryKeys(tpvEntry)} '
            'rawEntry=${_truncateConsistencyPayloadLog(jsonEncode(tpvEntry ?? const <String, dynamic>{}))}',
          );
        } else if (tpvCount > 0 &&
            (requestRowFingerprints is! List ||
                requestRowFingerprints.isEmpty)) {
          print(
            '[CentralServerManager] Missing client row fingerprints for $table: '
            'pk=$requestPrimaryKeyColumns '
            'rawEntryKeys=${_consistencyIncomingEntryKeys(tpvEntry)} '
            'rawEntry=${_truncateConsistencyPayloadLog(jsonEncode(tpvEntry ?? const <String, dynamic>{}))}',
          );
        }

        final deltaPlan = planConsistencyTableDelta(
          centralRows: centralRows,
          requestEntry: tpvEntry,
        );
        mismatchRowsByTable[table] = centralRows;
        mismatchPlansByTable[table] = deltaPlan;

        final mismatchEntry = {
          'tableName': table,
          'localRowCount': tpvCount,
          'localChecksum': tpvChecksum,
          'centralRowCount': centralCount,
          'centralChecksum': centralChecksum,
          ...deltaPlan.toMismatchMetadata(),
        };
        mismatched.add(mismatchEntry);

        print(
          '[CentralServerManager] Consistency mismatch $table: '
          'localRows=$tpvCount localChecksum=$tpvChecksum '
          'centralRows=$centralCount centralChecksum=$centralChecksum '
          'mode=${deltaPlan.mode} '
          'upserts=${deltaPlan.upsertRows.length} '
          'deletes=${deltaPlan.deletedKeys.length} '
          'clientFingerprints=${deltaPlan.clientFingerprintCount} '
          'centralFingerprints=${deltaPlan.centralFingerprintCount} '
          'reason=${deltaPlan.reason} '
          'scope={${_consistencyScopeSummary(tpvEntry)}} '
          'sampleUpserts=${deltaPlan.sampleUpsertKeys()} '
          'sampleDeletes=${deltaPlan.sampleDeletedKeys()} '
          'sampleDiffs=${_consistencySampleUpsertDiffs(
            deltaPlan: deltaPlan,
            requestEntry: tpvEntry,
          )}',
        );
      }
    }

    LoggingUtil.info(
      '[CentralServerManager] Consistency result for "${client.clientId}": '
      '$matchedCount/${tables.length} matched, ${mismatched.length} mismatched, '
      'elapsed=${requestStopwatch.elapsedMilliseconds}ms',
    );

    if (mismatched.isNotEmpty) {
      print(
        '[CentralServerManager] Mismatch summary for "${client.clientId}": '
        '${mismatched.map((entry) => '${entry['tableName']}(${entry['resyncMode']},u=${entry['upsertRowCount'] ?? 0},d=${entry['deletedRowCount'] ?? 0})').join(', ')}',
      );
    }

    // Send consistency_response
    syncServer.sendConsistencyResponse(
      connectionId,
      requestId: requestId,
      totalTables: tables.length,
      matchedCount: matchedCount,
      mismatched: mismatched,
      deviceId: deviceId,
    );

    // If there are mismatches, automatically send partial resync data
    if (mismatched.isNotEmpty) {
      print(
        '[CentralServerManager] Sending partial resync for ${mismatched.length} tables',
      );

      const int batchSize = 100;
      int totalRowsSent = 0;
      int tablesWithData = 0;

      Future<void> sendPartialSyncBatch({
        required String tableName,
        required List<Map<String, dynamic>> records,
        List<Map<String, Object?>> deletedKeys = const <Map<String, Object?>>[],
        List<String> primaryKeyColumns = const <String>[],
        required String syncMode,
        required bool clearTableBeforeApply,
        String? resyncReason,
        required int batchNumber,
        required int totalBatches,
      }) async {
        for (var attempt = 1; attempt <= maxBatchAttempts; attempt++) {
          syncServer.sendPartialSyncData(
            connectionId,
            requestId: requestId,
            tableName: tableName,
            records: records,
            deletedKeys: deletedKeys,
            primaryKeyColumns: primaryKeyColumns,
            syncMode: syncMode,
            clearTableBeforeApply: clearTableBeforeApply,
            resyncReason: resyncReason,
            batchNumber: batchNumber,
            totalBatches: totalBatches,
            totalMismatchedTables: mismatched.length,
            deviceId: deviceId,
          );
          if (!supportsTransferBatchAck) {
            return;
          }

          final ack = await syncServer.waitForPartialSyncBatchAck(
            deviceId: deviceId,
            requestId: requestId,
            tableName: tableName,
            batchNumber: batchNumber,
          );
          if (ack != null) {
            return;
          }

          if (attempt == maxBatchAttempts) {
            throw StateError(
              'Timed out waiting for partial_sync_batch_ack for $tableName '
              'batch $batchNumber/$totalBatches',
            );
          }

          print(
            '[CentralServerManager] Retrying partial_sync_data $tableName '
            'batch $batchNumber/$totalBatches for $deviceId '
            '(attempt ${attempt + 1}/$maxBatchAttempts)',
          );
        }
      }

      Future<void> sendPartialSyncCompletion() async {
        for (var attempt = 1; attempt <= maxBatchAttempts; attempt++) {
          syncServer.sendPartialSyncComplete(
            connectionId,
            requestId: requestId,
            totalTables: tablesWithData,
            totalRows: totalRowsSent,
            deviceId: deviceId,
          );
          if (!supportsTransferBatchAck) {
            return;
          }

          final ack = await syncServer.waitForPartialSyncBatchAck(
            deviceId: deviceId,
            requestId: requestId,
            tableName: '__complete__',
            batchNumber: 1,
          );
          if (ack != null) {
            return;
          }

          if (attempt == maxBatchAttempts) {
            throw StateError(
              'Timed out waiting for partial_sync_batch_ack for '
              'partial_sync_complete request $requestId',
            );
          }

          print(
            '[CentralServerManager] Retrying partial_sync_complete for '
            '$deviceId (attempt ${attempt + 1}/$maxBatchAttempts)',
          );
        }
      }

      for (final mismatch in mismatched) {
        final tableName = mismatch['tableName'] as String;
        try {
          final deltaPlan = mismatchPlansByTable[tableName] ??
              const ConsistencyTableDeltaPlan(
                useDelta: false,
                reason: 'missing_delta_plan',
                primaryKeyColumns: <String>[],
                upsertRows: <Map<String, dynamic>>[],
                deletedKeys: <Map<String, Object?>>[],
                clientFingerprintCount: 0,
                centralFingerprintCount: 0,
              );

          if (deltaPlan.useDelta && !operatorSyncTables.contains(tableName)) {
            final rowBatches = _consistencyChunkList(
              deltaPlan.upsertRows,
              batchSize,
            );
            final deleteBatches = _consistencyChunkList(
              deltaPlan.deletedKeys,
              batchSize,
            );
            final totalBatches = [
              rowBatches.length,
              deleteBatches.length,
              1,
            ].reduce((left, right) => left > right ? left : right);

            tablesWithData++;
            for (var batchIndex = 0; batchIndex < totalBatches; batchIndex++) {
              final recordBatch = batchIndex < rowBatches.length
                  ? rowBatches[batchIndex]
                  : const <Map<String, dynamic>>[];
              final deleteBatch = batchIndex < deleteBatches.length
                  ? deleteBatches[batchIndex]
                  : const <Map<String, Object?>>[];
              final batchNumber = batchIndex + 1;

              await sendPartialSyncBatch(
                tableName: tableName,
                records: recordBatch,
                deletedKeys: deleteBatch,
                primaryKeyColumns: deltaPlan.primaryKeyColumns,
                syncMode: 'delta',
                clearTableBeforeApply: false,
                resyncReason: deltaPlan.reason,
                batchNumber: batchNumber,
                totalBatches: totalBatches,
              );

              totalRowsSent += recordBatch.length + deleteBatch.length;
              await Future.delayed(const Duration(milliseconds: 50));
            }

            print(
              '[CentralServerManager] Partial resync $tableName: '
              'mode=delta upserts=${deltaPlan.upsertRows.length} '
              'deletes=${deltaPlan.deletedKeys.length} → device $deviceId',
            );
            continue;
          }

            final rows = await OperatorSyncVersions(deviceDb).snapshotRows(tableName,
              mismatchRowsByTable[tableName] ?? const <Map<String, dynamic>>[]);
          final rowBatches = _consistencyChunkList(rows, batchSize);
          final totalBatches = rowBatches.isEmpty ? 1 : rowBatches.length;

          tablesWithData++;
          for (var batchIndex = 0; batchIndex < totalBatches; batchIndex++) {
            final batch = batchIndex < rowBatches.length
                ? rowBatches[batchIndex]
                : const <Map<String, dynamic>>[];
            final batchNumber = batchIndex + 1;

            await sendPartialSyncBatch(
              tableName: tableName,
              records: batch,
              primaryKeyColumns: deltaPlan.primaryKeyColumns,
              syncMode: 'replace',
              clearTableBeforeApply: batchIndex == 0,
              resyncReason: deltaPlan.reason,
              batchNumber: batchNumber,
              totalBatches: totalBatches,
            );

            totalRowsSent += batch.length;
            await Future.delayed(const Duration(milliseconds: 50));
          }

          print(
            '[CentralServerManager] Partial resync $tableName: '
            'mode=replace rows=${rows.length} reason=${deltaPlan.reason} '
            '→ device $deviceId',
          );
        } catch (e) {
          print(
            '[CentralServerManager] Error reading $tableName for partial resync: $e',
          );
        }
      }

      // Send partial_sync_complete
      await sendPartialSyncCompletion();

      print(
        '[CentralServerManager] Partial resync complete for "${client.clientId}" '
        '($tablesWithData tables, $totalRowsSent rows)',
      );
    }
  }

  /// Inserts a list of records into a table, removing the ID so SQL Server
  /// auto-generates it. Returns (inserted, failed) counts.
  Future<(int, int)> _insertRecordsToDb(
    DatabaseProvider db,
    String tableName,
    List records,
  ) async {
    int inserted = 0;
    int failed = 0;

    // Get valid columns for the table once
    List<String>? validColumns;
    try {
      final colRows = await db.rawQuery(
        "SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = ?",
        [tableName],
      );
      validColumns = colRows.map((r) => r['COLUMN_NAME'] as String).toList();
    } catch (_) {}

    for (final record in records) {
      if (record is! Map<String, dynamic>) continue;
      try {
        final row = Map<String, dynamic>.from(record);
        row.remove('ID'); // Let SQL Server assign new ID

        // Filter to only valid columns
        if (validColumns != null) {
          row.removeWhere((key, _) => !validColumns!.contains(key));
        }

        if (row.isNotEmpty) {
          await db.insert(tableName, row);
          inserted++;
        }
      } catch (e) {
        failed++;
        print('[CentralServerManager] Failed to insert $tableName row: $e');
      }
    }
    return (inserted, failed);
  }

  // ==================== Cross-store fan-out ====================

  /// Replicates Tier 1 (reference) data changes to all other store databases
  /// belonging to the same client. This ensures every store has identical
  /// catalog, tax, operator, and configuration data unless the source request
  /// explicitly narrows the target store set.
  Future<bool> _fanOutReferenceData({
    required CentralClient client,
    required ClientSyncServer? syncServer,
    required String sourceStoreKey,
    required String sourceRequestId,
    required String tableName,
    required List<dynamic> changes,
    Set<String>? targetStoreKeys,
  }) async {
    final sourceDbName = _dbManager.buildDatabaseName(
      client.clientId,
      client.port,
      storeId: sourceStoreKey,
    );
    final candidateStoreKeys = selectReferenceFanoutStoreKeys(
      availableStoreKeys: await _dbManager.getStoreKeysForClient(
        client.clientId,
        client.port,
      ),
      sourceStoreKey: sourceStoreKey,
      targetStoreKeys: targetStoreKeys,
    ).where((key) {
      return _dbManager.buildDatabaseName(
            client.clientId,
            client.port,
            storeId: key,
          ) !=
          sourceDbName;
    }).toList();

    if (candidateStoreKeys.isEmpty) return true;

    print(
      '[CentralServerManager] Fan-out "$tableName" (${changes.length} changes) '
      'from store "$sourceStoreKey" → ${candidateStoreKeys.length} store(s)',
    );

    var allTargetsSucceeded = true;
    for (final targetKey in candidateStoreKeys) {
      try {
        final targetDb = await _dbManager.getClientProvider(
          client.clientId,
          client.port,
          storeId: targetKey,
        );

        // Get valid columns for this table in target DB
        List<String>? validColumns;
        try {
          final colRows = await targetDb.rawQuery(
            "SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = ?",
            [tableName],
          );
          validColumns =
              colRows.map((r) => r['COLUMN_NAME'] as String).toList();
        } catch (_) {}

        int applied = 0;
        int failed = 0;
        final appliedChanges = <Map<String, dynamic>>[];

        if (operatorSyncTables.contains(tableName)) {
          final result = await applyCentralOperatorSyncChanges(db: targetDb, tableName: tableName, changes: changes);
          applied = result.applied;
          appliedChanges.addAll(result.appliedChanges);
        }
        for (final change in operatorSyncTables.contains(tableName) ? const <dynamic>[] : changes) {
          if (change is! Map) {
            failed++;
            continue;
          }
          final normalizedChange = Map<String, dynamic>.from(change);
          try {
            final recordId = _coerceInt(normalizedChange['recordId']);
            final changeType = _coerceInt(normalizedChange['changeType']);
            final changeDataStr = normalizedChange['changeData']?.toString();
            var changeApplied = false;

            if (recordId == null ||
                changeType == null ||
                changeType < 1 ||
                changeType > 3) {
              failed++;
              continue;
            }

            Map<String, dynamic>? changeData;
            if (changeDataStr != null && changeDataStr.isNotEmpty) {
              try {
                changeData = Map<String, dynamic>.from(
                  jsonDecode(changeDataStr) as Map<String, dynamic>,
                );
              } catch (_) {
                failed++;
                continue;
              }
            }

            switch (changeType) {
              case 1: // insert
                if (changeData != null) {
                  changeData['ID'] = recordId;
                  if (validColumns != null) {
                    changeData.removeWhere(
                      (k, _) => !validColumns!.contains(k),
                    );
                  }
                  try {
                    await targetDb.execute(
                      'SET IDENTITY_INSERT [$tableName] ON',
                    );
                  } catch (_) {}
                  try {
                    final columns =
                        changeData.keys.map((c) => '[$c]').join(', ');
                    final placeholders = List.filled(
                      changeData.length,
                      '?',
                    ).join(', ');
                    await targetDb.rawQuery(
                      'INSERT INTO [$tableName] ($columns) VALUES ($placeholders)',
                      changeData.values.toList(),
                    );
                    applied++;
                    changeApplied = true;
                  } catch (_) {
                    // Already exists — try update
                    changeData.remove('ID');
                    if (changeData.isNotEmpty) {
                      try {
                        await targetDb.update(
                          tableName,
                          changeData,
                          where: 'ID = ?',
                          whereArgs: [recordId],
                        );
                        applied++;
                        changeApplied = true;
                      } catch (_) {
                        failed++;
                      }
                    } else {
                      failed++;
                    }
                  } finally {
                    try {
                      await targetDb.execute(
                        'SET IDENTITY_INSERT [$tableName] OFF',
                      );
                    } catch (_) {}
                  }
                } else {
                  failed++;
                }
                break;
              case 2: // update
                if (changeData != null) {
                  changeData.remove('ID');
                  changeData.remove('id');
                  if (validColumns != null) {
                    changeData.removeWhere(
                      (k, _) => !validColumns!.contains(k),
                    );
                  }
                  if (changeData.isNotEmpty) {
                    final updated = await targetDb.update(
                      tableName,
                      changeData,
                      where: 'ID = ?',
                      whereArgs: [recordId],
                    );
                    if (updated > 0) {
                      applied++;
                      changeApplied = true;
                    } else {
                      final inserted = await _insertMissingReferenceDataRow(
                        db: targetDb,
                        tableName: tableName,
                        recordId: recordId,
                        rowData: changeData,
                        validColumns: validColumns,
                      );
                      if (inserted) {
                        applied++;
                        changeApplied = true;
                      } else {
                        failed++;
                      }
                    }
                  } else {
                    failed++;
                  }
                } else {
                  failed++;
                }
                break;
              case 3: // delete
                await targetDb.delete(
                  tableName,
                  where: 'ID = ?',
                  whereArgs: [recordId],
                );
                applied++;
                changeApplied = true;
                break;
            }
            if (changeApplied) {
              appliedChanges.add(normalizedChange);
            }
          } catch (e) {
            failed++;
          }
        }

        if (applied > 0 || failed > 0) {
          print(
            '[CentralServerManager] Fan-out "$tableName" → store "$targetKey": '
            '$applied applied, $failed failed',
          );
        }

        if (failed > 0) {
          allTargetsSucceeded = false;
        }

        if (applied > 0) {
          final mirrorSucceeded = await _mirrorDataSyncChangesToControlReplicas(
            client: client,
            syncServer: syncServer,
            sourceStoreId: targetKey,
            tableName: tableName,
            changes: appliedChanges,
          );
          if (!mirrorSucceeded) {
            allTargetsSucceeded = false;
          }
        }

        if (applied > 0 && syncServer != null) {
          _broadcastDataSyncToControlDevices(
            syncServer: syncServer,
            storeId: targetKey,
            tableName: tableName,
            changes: appliedChanges,
            sourceStoreId: sourceStoreKey,
            sourceTermId: 'central',
            sourceRequestId: sourceRequestId,
          );
          _broadcastDataSyncToStoreServerDevices(
            syncServer: syncServer,
            storeId: targetKey,
            tableName: tableName,
            changes: appliedChanges,
            sourceStoreId: sourceStoreKey,
            sourceTermId: 'central',
            sourceRequestId: sourceRequestId,
          );
        }
      } catch (e) {
        allTargetsSucceeded = false;
        print(
          '[CentralServerManager] Fan-out to store "$targetKey" failed: $e',
        );
      }
    }
    return allTargetsSucceeded;
  }

  void _broadcastDataSyncToControlDevices({
    required ClientSyncServer syncServer,
    required String storeId,
    required String tableName,
    required List<dynamic> changes,
    required String sourceStoreId,
    required String sourceTermId,
    required String sourceRequestId,
    String? excludeDeviceId,
  }) {
    if (!kControlReplicaTables.contains(tableName)) {
      return;
    }

    syncServer.broadcastSystemEventToStore(
        storeId,
        'data_sync',
        {
          'tableName': tableName,
          'changes': changes,
          'requestId': dataSyncDeliveryRequestId(
            sourceStoreId: sourceStoreId,
            targetStoreId: storeId,
            tableName: tableName,
            changes: changes,
            originRequestId: sourceRequestId,
          ),
          'sourceSTOREId': sourceStoreId,
          'sourceTERMId': sourceTermId,
          'timestamp': DateTime.now().toIso8601String(),
        },
        requiredKeyType: 'aplicacion_control',
        excludeDeviceId: excludeDeviceId);
  }

  void _broadcastDataSyncToStoreServerDevices({
    required ClientSyncServer syncServer,
    required String storeId,
    required String tableName,
    required List<dynamic> changes,
    required String sourceStoreId,
    required String sourceTermId,
    required String sourceRequestId,
    String? excludeDeviceId,
  }) {
    syncServer.broadcastSystemEventToStore(
      storeId,
      'data_sync',
      {
        'tableName': tableName,
        'changes': changes,
        'requestId': dataSyncDeliveryRequestId(
          sourceStoreId: sourceStoreId,
          targetStoreId: storeId,
          tableName: tableName,
          changes: changes,
          originRequestId: sourceRequestId,
        ),
        'sourceSTOREId': sourceStoreId,
        'sourceTERMId': sourceTermId,
        'timestamp': DateTime.now().toIso8601String(),
      },
      requiredKeyType: 'servidor_tienda',
      excludeDeviceId: excludeDeviceId,
    );
  }

  Future<bool> _handleRestApiWriteFanout({
    required CentralClient client,
    required String tableName,
    required List<Map<String, dynamic>> changes,
    Set<String>? targetStoreIds,
  }) async {
    final normalizedTargets = targetStoreIds
        ?.map((storeId) => storeId.trim())
        .where((storeId) => storeId.isNotEmpty)
        .toSet();
    final effectiveTargets =
        normalizedTargets == null || normalizedTargets.isEmpty
            ? null
            : normalizedTargets;

    if (!isReferenceData(tableName) && effectiveTargets == null) {
      print(
        '[CentralServerManager] Refusing unscoped REST fan-out for '
        'store-scoped table "$tableName"',
      );
      return false;
    }

    try {
      await _stageDownstreamSyncOutboxTask(
        client: client,
        sourceStoreId: 'central-rest-api',
        sourceRequestId: const Uuid().v4(),
        taskType: _downstreamTaskReferenceFanout,
        tableName: tableName,
        changes: changes,
        targetStoreKeys: effectiveTargets,
      );
      await _drainDownstreamSyncOutbox(limit: 50);
      return true;
    } catch (e) {
      print(
        '[CentralServerManager] Failed to queue REST write fan-out for '
        '$tableName: $e',
      );
      return false;
    }
  }

  Future<void> _ensureReplicaDatabaseExists(
    CentralClient client,
    String dbKey,
  ) async {
    final exists = await _dbManager.clientDatabaseExists(
      client.clientId,
      client.port,
      storeId: dbKey,
    );
    if (exists) {
      return;
    }

    print(
      '[CentralServerManager] Creating replica DB for '
      '"${client.clientId}" key "$dbKey"',
    );
    await _dbManager.createClientDatabase(
      client.clientId,
      client.port,
      storeId: dbKey,
    );
  }

  Future<void> _ensureControlReplicaStateTable(DatabaseProvider db) async {
    await db.execute('''
      IF NOT EXISTS (
        SELECT * FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_NAME = 'ControlReplicaState'
      )
      CREATE TABLE [dbo].[ControlReplicaState] (
        [ID] [int] IDENTITY(1,1) NOT NULL PRIMARY KEY,
        [ControlTERMId] [nvarchar](100) NOT NULL,
        [SourceSTOREId] [nvarchar](100) NOT NULL,
        [LastSourceSyncAt] [datetime] NOT NULL DEFAULT GETDATE()
      )
    ''');
  }

  Future<String?> _getControlReplicaSourceStoreId(DatabaseProvider db) async {
    await _ensureControlReplicaStateTable(db);
    try {
      final rows = await db.rawQuery(
        'SELECT TOP 1 [SourceSTOREId] FROM [dbo].[ControlReplicaState] '
        'ORDER BY [ID] DESC',
      );
      if (rows.isEmpty) {
        return null;
      }
      return rows.first['SourceSTOREId']?.toString();
    } catch (_) {
      return null;
    }
  }

  Future<void> _setControlReplicaSourceStoreId(
    DatabaseProvider db, {
    required String controlTermId,
    required String sourceStoreId,
  }) async {
    await _ensureControlReplicaStateTable(db);
    await db.execute('DELETE FROM [dbo].[ControlReplicaState]');
    await db.execute(
      'INSERT INTO [dbo].[ControlReplicaState] '
      '([ControlTERMId], [SourceSTOREId], [LastSourceSyncAt]) '
      'VALUES (?, ?, GETDATE())',
      [controlTermId, sourceStoreId],
    );
  }

  Future<List<String>> _controlReplicaTermIdsForStore({
    required CentralClient client,
    required ClientSyncServer syncServer,
    required String sourceStoreId,
  }) async {
    final controlTermIds = <String>{
      ...syncServer.getConnectedControlDeviceIdsForStore(sourceStoreId),
    };
    final clientKeys = await _connectionApiKeyRepo.getByClientId(
      client.clientId,
    );
    controlTermIds.addAll(
      collectControlReplicaTermIdsForStore(
        storeId: sourceStoreId,
        connectionKeys: clientKeys,
      ),
    );
    return controlTermIds
        .where((termId) => termId.trim().isNotEmpty)
        .map((termId) => termId.trim())
        .toSet()
        .toList()
      ..sort();
  }

  Future<int> _countTableRows(DatabaseProvider db, String tableName) async {
    try {
      final rows = await db.rawQuery(
        'SELECT COUNT(*) AS cnt FROM [$tableName]',
      );
      if (rows.isEmpty) {
        return 0;
      }
      return _caseInsensitiveIntValue(
            rows.first,
            const ['cnt', 'COUNT', 'RowCount'],
          ) ??
          0;
    } catch (_) {
      return 0;
    }
  }

  Future<int> _clearTablesForCentralOverwrite({
    required DatabaseProvider db,
    required List<String> tables,
    required String label,
  }) async {
    final syncTables = filterCentralSyncTables(tables);
    final disabledConstraintTables = <String>[];
    var deletedRows = 0;

    try {
      for (final tableName in syncTables) {
        try {
          await db.execute('ALTER TABLE [$tableName] NOCHECK CONSTRAINT ALL');
          disabledConstraintTables.add(tableName);
        } catch (e) {
          print(
            '[CentralServerManager] Could not disable constraints for '
            '$label.$tableName: $e',
          );
        }
      }

      for (final tableName in syncTables.reversed) {
        try {
          deletedRows += await _countTableRows(db, tableName);
          await db.execute('DELETE FROM [$tableName]');
        } catch (e) {
          print(
            '[CentralServerManager] Could not clear $label.$tableName: $e',
          );
        }
      }
    } finally {
      for (final tableName in disabledConstraintTables.reversed) {
        try {
          await db.execute(
            'ALTER TABLE [$tableName] WITH CHECK CHECK CONSTRAINT ALL',
          );
        } catch (e) {
          print(
            '[CentralServerManager] Could not re-enable constraints for '
            '$label.$tableName: $e',
          );
        }
      }
    }

    return deletedRows;
  }

  Future<int> _clearMasterRowsForStoreOverwrite({
    required DatabaseProvider masterDb,
    required String sourceStoreId,
    required List<String> tables,
  }) async {
    final transactionalTables = filterCentralSyncTables(tables)
        .where((tableName) =>
            shouldReplicateToMaster(tableName) && !isReferenceData(tableName))
        .toList(growable: false);
    if (transactionalTables.isEmpty) {
      return 0;
    }

    await _ensureMasterRecordMapTable(masterDb);
    final disabledConstraintTables = <String>[];
    var deletedRows = 0;

    try {
      for (final tableName in transactionalTables) {
        try {
          await masterDb.execute(
            'ALTER TABLE [$tableName] NOCHECK CONSTRAINT ALL',
          );
          disabledConstraintTables.add(tableName);
        } catch (e) {
          print(
            '[CentralServerManager] Could not disable master constraints for '
            '$tableName: $e',
          );
        }
      }

      for (final tableName in transactionalTables.reversed) {
        try {
          final mappedRows = await masterDb.rawQuery(
            'SELECT [MasterRecordId] FROM [dbo].[CentralMasterRecordMap] '
            'WHERE [TableName] = ? AND [SourceSTOREId] = ?',
            [tableName, sourceStoreId],
          );
          for (final row in mappedRows) {
            final masterRecordId = _coerceInt(row['MasterRecordId']);
            if (masterRecordId == null) {
              continue;
            }
            deletedRows += await masterDb.delete(
              tableName,
              where: 'ID = ?',
              whereArgs: [masterRecordId],
            );
          }
          await masterDb.rawQuery(
            'DELETE FROM [dbo].[CentralMasterRecordMap] '
            'WHERE [TableName] = ? AND [SourceSTOREId] = ?',
            [tableName, sourceStoreId],
          );

          final validColumns = await _getValidColumns(masterDb, tableName);
          for (final storeColumn in const ['STOREId', 'StoreId']) {
            if (validColumns?.contains(storeColumn) != true) {
              continue;
            }
            deletedRows += await masterDb.delete(
              tableName,
              where: '[$storeColumn] = ?',
              whereArgs: [sourceStoreId],
            );
          }
        } catch (e) {
          print(
            '[CentralServerManager] Could not clear master rows for '
            '$tableName store "$sourceStoreId": $e',
          );
        }
      }
    } finally {
      for (final tableName in disabledConstraintTables.reversed) {
        try {
          await masterDb.execute(
            'ALTER TABLE [$tableName] WITH CHECK CHECK CONSTRAINT ALL',
          );
        } catch (e) {
          print(
            '[CentralServerManager] Could not re-enable master constraints for '
            '$tableName: $e',
          );
        }
      }
    }

    return deletedRows;
  }

  Future<void> _prepareCentralStoreOverwrite({
    required CentralClient client,
    required ClientSyncServer syncServer,
    required String sourceStoreId,
    required List<String> tables,
  }) async {
    await _ensureReplicaDatabaseExists(client, sourceStoreId);
    await _dbManager.ensureMasterDatabase(client.clientId, client.port);

    final storeDb = await _dbManager.getClientProvider(
      client.clientId,
      client.port,
      storeId: sourceStoreId,
    );
    final storeRows = await _clearTablesForCentralOverwrite(
      db: storeDb,
      tables: tables,
      label: 'store:$sourceStoreId',
    );

    final masterDb = await _dbManager.getMasterProvider(
      client.clientId,
      client.port,
    );
    final masterRows = await _clearMasterRowsForStoreOverwrite(
      masterDb: masterDb,
      sourceStoreId: sourceStoreId,
      tables: tables,
    );

    final mirrorTables = filterCentralSyncTables(
      tables.where(kControlReplicaTables.contains),
    );
    final controlTermIds = await _controlReplicaTermIdsForStore(
      client: client,
      syncServer: syncServer,
      sourceStoreId: sourceStoreId,
    );
    var mirrorRows = 0;

    for (final controlTermId in controlTermIds) {
      await _ensureReplicaDatabaseExists(client, controlTermId);
      final replicaDb = await _dbManager.getClientProvider(
        client.clientId,
        client.port,
        storeId: controlTermId,
      );
      mirrorRows += await _clearTablesForCentralOverwrite(
        db: replicaDb,
        tables: mirrorTables,
        label: 'control:$controlTermId',
      );
      try {
        await _ensureControlReplicaStateTable(replicaDb);
        await replicaDb.execute('DELETE FROM [dbo].[ControlReplicaState]');
      } catch (e) {
        print(
          '[CentralServerManager] Could not clear control replica state for '
          '"$controlTermId": $e',
        );
      }
    }

    print(
      '[CentralServerManager] Central overwrite reset for store '
      '"$sourceStoreId": cleared $storeRows store row(s), '
      '$masterRows master row(s), $mirrorRows mirror row(s) '
      'across ${controlTermIds.length} control replica(s)',
    );
  }

  Future<int> _rebuildControlReplicasForStore({
    required CentralClient client,
    required ClientSyncServer syncServer,
    required String sourceStoreId,
    required List<String> tables,
  }) async {
    final mirrorTables = filterCentralSyncTables(
      tables.where(kControlReplicaTables.contains),
    );
    if (mirrorTables.isEmpty) {
      return 0;
    }

    final controlTermIds = await _controlReplicaTermIdsForStore(
      client: client,
      syncServer: syncServer,
      sourceStoreId: sourceStoreId,
    );
    for (final controlTermId in controlTermIds) {
      await _syncControlReplicaFromStore(
        client: client,
        controlTermId: controlTermId,
        sourceStoreId: sourceStoreId,
        tables: mirrorTables,
      );
    }
    return controlTermIds.length;
  }

  int? _coerceInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    if (value == null) {
      return null;
    }
    return int.tryParse(value.toString());
  }

  double? _coerceDouble(dynamic value) {
    if (value is double) {
      return value;
    }
    if (value is num) {
      return value.toDouble();
    }
    if (value == null) {
      return null;
    }
    return double.tryParse(value.toString());
  }

  int? _coerceBoolBit(dynamic value) {
    if (value == null) {
      return null;
    }
    if (value is bool) {
      return value ? 1 : 0;
    }
    if (value is num) {
      return value == 0 ? 0 : 1;
    }
    switch (value.toString().trim().toLowerCase()) {
      case 'true':
      case '1':
      case 'yes':
      case 'y':
      case 'on':
        return 1;
      case 'false':
      case '0':
      case 'no':
      case 'n':
      case 'off':
        return 0;
      default:
        return null;
    }
  }

  dynamic _caseInsensitiveMapValue(
      Map<String, dynamic> row, List<String> keys) {
    for (final key in keys) {
      if (row.containsKey(key)) {
        return row[key];
      }
    }

    final lowerKeys = keys.map((key) => key.toLowerCase()).toSet();
    for (final entry in row.entries) {
      if (lowerKeys.contains(entry.key.toLowerCase())) {
        return entry.value;
      }
    }

    return null;
  }

  String? _coerceTrimmedString(dynamic value) {
    if (value == null) {
      return null;
    }
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  String? _coerceSqlDateTime(dynamic value) {
    if (value == null) {
      return null;
    }
    if (value is DateTime) {
      return value.isUtc
          ? value.toLocal().toIso8601String()
          : value.toIso8601String();
    }

    final text = value.toString().trim();
    if (text.isEmpty) {
      return null;
    }

    final parsed = DateTime.tryParse(text);
    if (parsed != null) {
      return parsed.isUtc
          ? parsed.toLocal().toIso8601String()
          : parsed.toIso8601String();
    }

    return text;
  }

  int? _coerceTableStatus(dynamic value) {
    if (value == null) {
      return null;
    }
    final numeric = _coerceInt(value);
    if (numeric != null) {
      return numeric;
    }
    switch (value.toString().trim().toLowerCase()) {
      case 'available':
        return 0;
      case 'occupied':
        return 1;
      case 'reserved':
        return 2;
      case 'dirty':
        return 3;
      default:
        return null;
    }
  }

  int? _coercePaymentStatus(dynamic value) {
    if (value == null) {
      return null;
    }
    final numeric = _coerceInt(value);
    if (numeric != null) {
      return numeric;
    }
    switch (value.toString().trim().toLowerCase()) {
      case 'pending':
        return 0;
      case 'partial':
        return 1;
      case 'paid':
        return 2;
      case 'cancelled':
        return 3;
      default:
        return null;
    }
  }

  String? _coerceJoinedTableIds(dynamic value) {
    if (value == null) {
      return null;
    }
    if (value is List) {
      final ids = value
          .map(_coerceInt)
          .whereType<int>()
          .map((id) => id.toString())
          .toList(growable: false);
      return ids.isEmpty ? null : ids.join(',');
    }

    final text = value.toString().trim();
    return text.isEmpty || text == '[]' ? null : text;
  }

  Future<bool> _persistRestaurantTableSnapshotToStoreDb({
    required DatabaseProvider db,
    required int tableId,
    required Map<String, dynamic> tableState,
  }) async {
    final validColumns = await _getValidColumns(db, 'RestaurantTable');
    final updateData = <String, dynamic>{
      'Status': _coerceTableStatus(
        _caseInsensitiveMapValue(tableState, const ['Status']),
      ),
      'OccupiedSince': _coerceSqlDateTime(
        _caseInsensitiveMapValue(tableState, const ['OccupiedSince']),
      ),
      'AssignedServer': _coerceTrimmedString(
        _caseInsensitiveMapValue(tableState, const ['AssignedServer']),
      ),
      'BillAmount': _coerceDouble(
        _caseInsensitiveMapValue(tableState, const ['BillAmount']),
      ),
      'PaymentStatus': _coercePaymentStatus(
        _caseInsensitiveMapValue(tableState, const ['PaymentStatus']),
      ),
      'InfoClient': _coerceInt(
        _caseInsensitiveMapValue(tableState, const ['InfoClient']),
      ),
      'CurrentGuests': _coerceInt(
        _caseInsensitiveMapValue(tableState, const ['CurrentGuests']),
      ),
      'ClientId': _coerceInt(
        _caseInsensitiveMapValue(tableState, const ['ClientId']),
      ),
      'ClientName': _coerceTrimmedString(
        _caseInsensitiveMapValue(tableState, const ['ClientName']),
      ),
      'ClientVATNumber': _coerceTrimmedString(
        _caseInsensitiveMapValue(tableState, const ['ClientVATNumber']),
      ),
      'ClientAddress': _coerceTrimmedString(
        _caseInsensitiveMapValue(tableState, const ['ClientAddress']),
      ),
      'ClientPhone': _coerceTrimmedString(
        _caseInsensitiveMapValue(tableState, const ['ClientPhone']),
      ),
      'TotalSubtables': _coerceInt(
        _caseInsensitiveMapValue(tableState, const ['TotalSubtables']),
      ),
      'JoinGroupId': _coerceTrimmedString(
        _caseInsensitiveMapValue(tableState, const ['JoinGroupId']),
      ),
      'IsJoinedTable': _coerceBoolBit(
        _caseInsensitiveMapValue(tableState, const ['IsJoinedTable']),
      ),
      'IsPrimaryJoinedTable': _coerceBoolBit(
        _caseInsensitiveMapValue(tableState, const ['IsPrimaryJoinedTable']),
      ),
      'JoinedToTableId': _coerceInt(
        _caseInsensitiveMapValue(tableState, const ['JoinedToTableId']),
      ),
      'JoinedTableIds': _coerceJoinedTableIds(
        _caseInsensitiveMapValue(tableState, const ['JoinedTableIds']),
      ),
      'JoinedAt': _coerceSqlDateTime(
        _caseInsensitiveMapValue(tableState, const ['JoinedAt']),
      ),
      'IsProforma': _coerceBoolBit(
        _caseInsensitiveMapValue(tableState, const ['IsProforma']),
      ),
      'KitchenNote': _coerceTrimmedString(
        _caseInsensitiveMapValue(tableState, const ['KitchenNote']),
      ),
      'DiscountType': _coerceTrimmedString(
        _caseInsensitiveMapValue(tableState, const ['DiscountType']),
      ),
      'DiscountValue': _coerceDouble(
        _caseInsensitiveMapValue(tableState, const ['DiscountValue']),
      ),
      'DiscountReason': _coerceTrimmedString(
        _caseInsensitiveMapValue(tableState, const ['DiscountReason']),
      ),
      'BlockedByTERMId': _coerceTrimmedString(
        _caseInsensitiveMapValue(tableState, const ['BlockedByTERMId']),
      ),
      'BlockedAt': _coerceSqlDateTime(
        _caseInsensitiveMapValue(tableState, const ['BlockedAt']),
      ),
      'TipPercentage': _coerceDouble(
        _caseInsensitiveMapValue(tableState, const ['TipPercentage']),
      ),
      'ModifiedSince': _coerceSqlDateTime(
            _caseInsensitiveMapValue(tableState, const ['ModifiedSince']),
          ) ??
          DateTime.now().toIso8601String(),
    };

    if (validColumns != null) {
      updateData.removeWhere((key, _) => !validColumns.contains(key));
    }

    if (updateData.isEmpty) {
      return false;
    }

    final updated = await db.update(
      'RestaurantTable',
      updateData,
      where: 'ID = ?',
      whereArgs: [tableId],
    );
    if (updated > 0) {
      return true;
    }

    final insertData = <String, dynamic>{'ID': tableId, ...updateData};
    final tableNumber = _coerceInt(
      _caseInsensitiveMapValue(tableState, const ['TableNumber']),
    );
    if (tableNumber != null) {
      insertData['TableNumber'] = tableNumber;
    }
    final tableName = _coerceTrimmedString(
      _caseInsensitiveMapValue(tableState, const ['TableName']),
    );
    if (tableName != null) {
      insertData['TableName'] = tableName;
    }
    if (insertData['Status'] == null) {
      insertData['Status'] = 0;
    }
    if (validColumns != null) {
      insertData.removeWhere((key, _) => !validColumns.contains(key));
    }

    try {
      await db.execute('SET IDENTITY_INSERT [RestaurantTable] ON');
    } catch (_) {}
    try {
      final columns = insertData.keys.map((column) => '[$column]').join(', ');
      final placeholders = List.filled(insertData.length, '?').join(', ');
      await db.rawQuery(
        'INSERT INTO [RestaurantTable] ($columns) VALUES ($placeholders)',
        insertData.values.toList(),
      );
      return true;
    } finally {
      try {
        await db.execute('SET IDENTITY_INSERT [RestaurantTable] OFF');
      } catch (_) {}
    }
  }

  Future<void> _handleTableStateChanged(
    CentralClient client,
    ClientSyncServer syncServer,
    Map<String, dynamic> data,
  ) async {
    try {
      final deviceId = data['_deviceId'] as String? ?? 'unknown';
      final scope = resolveDataSyncStoreScope(
        deviceId: deviceId,
        boundStoreId: data['_boundStoreId']?.toString() ??
            syncServer.getDeviceStoreId(deviceId),
        claimedStoreId: data['sourceSTOREId']?.toString(),
      );
      if (!scope.isAccepted) {
        throw StateError(scope.error ?? 'Invalid table snapshot store scope');
      }
      final sourceStoreId = scope.storeId!;
      final tableId = _coerceInt(data['tableId']);
      final rawTableState = data['tableState'];
      if (tableId == null || tableId <= 0 || rawTableState is! Map) {
        return;
      }

      final tableState = Map<String, dynamic>.from(rawTableState);
      final rawOrdersIntent =
          data['ordersIntent']?.toString().trim().toLowerCase();
      final ordersIntent = rawOrdersIntent ??
          ((_centralSnapshotValue(tableState, 'Orders') != null ||
                  _centralSnapshotValue(tableState, 'Subtables') != null)
              ? 'replace'
              : 'unchanged');
      _validateCentralSnapshotChildren(tableState, ordersIntent);
      final deviceDb = await _dbManager.getClientProvider(
        client.clientId,
        client.port,
        storeId: sourceStoreId,
      );
      if (await _hasLiveCaptureAuthority(deviceDb, liveCaptureTables)) {
        _sendCaptureRequired(syncServer, data['_connectionId']?.toString(), data);
        return;
      }

      final committer = _snapshotCommitters.putIfAbsent(
        deviceDb,
        () => CentralTableSnapshotCommitter(deviceDb),
      );
      final persisted = await _withSqlTransientRetry(
        () => committer.commit(
          cursor: CentralTableSnapshotCursor.fromMessage(tableId, data),
          persistSnapshot: () async {
          final parentPersisted =
              await _persistRestaurantTableSnapshotToStoreDb(
            db: deviceDb,
            tableId: tableId,
            tableState: tableState,
          );
          if (!parentPersisted) return false;

          await persistCentralAuthoritativeTableSnapshotChildren(
            db: deviceDb,
            tableId: tableId,
            tableState: tableState,
            ordersIntent: ordersIntent,
          );
            return true;
          },
        ),
        operation:
            'table_state_changed RestaurantTable#$tableId store $sourceStoreId',
      );
      if (!persisted) {
        print(
          '[CentralServerManager] Ignored table_state_changed for '
          'RestaurantTable#$tableId from "$sourceStoreId" because '
          'it was stale or no persistable columns were found',
        );
        return;
      }

      final forwarded = Map<String, dynamic>.from(data)
        ..removeWhere((key, _) => key.startsWith('_'))
        ..['ordersIntent'] = ordersIntent;
      await syncServer.broadcastSystemEventToStore(
        sourceStoreId,
        'table_state_changed',
        forwarded,
        requiredKeyType: 'aplicacion_control',
        excludeDeviceId: deviceId,
      );
      await _mirrorAuthoritativeTableSnapshotToControls(
        client: client,
        syncServer: syncServer,
        sourceStoreId: sourceStoreId,
        tableId: tableId,
        tableState: tableState,
        ordersIntent: ordersIntent,
      );
      await _clientRepo.updateLastSync(client.clientId);

      print(
        '[CentralServerManager] Persisted table_state_changed for '
        'RestaurantTable#$tableId from "$sourceStoreId" '
        '(ordersIntent=$ordersIntent)',
      );
    } catch (e) {
      print('[CentralServerManager] Error handling table_state_changed: $e');
    }
  }

  Future<void> _mirrorAuthoritativeTableSnapshotToControls({
    required CentralClient client,
    required ClientSyncServer syncServer,
    required String sourceStoreId,
    required int tableId,
    required Map<String, dynamic> tableState,
    required String ordersIntent,
  }) async {
    final controlTermIds = await _controlReplicaTermIdsForStore(
      client: client,
      syncServer: syncServer,
      sourceStoreId: sourceStoreId,
    );
    for (final controlTermId in controlTermIds) {
      try {
        await _ensureReplicaDatabaseExists(client, controlTermId);
        final targetDb = await _dbManager.getClientProvider(
          client.clientId,
          client.port,
          storeId: controlTermId,
        );
        if (await _getControlReplicaSourceStoreId(targetDb) != sourceStoreId) {
          await _syncControlReplicaFromStore(
            client: client,
            controlTermId: controlTermId,
            sourceStoreId: sourceStoreId,
            tables: const [
              'RestaurantTable',
              'RestaurantSubTable',
              'TableOrder',
              'OrderArticle',
            ],
          );
          continue;
        }
        await _withSqlTransientRetry(
          () => targetDb.withTransaction(() async {
            final updated = await _persistRestaurantTableSnapshotToStoreDb(
              db: targetDb,
              tableId: tableId,
              tableState: tableState,
            );
            if (!updated) throw StateError('No persistable RestaurantTable');
            await persistCentralAuthoritativeTableSnapshotChildren(
              db: targetDb,
              tableId: tableId,
              tableState: tableState,
              ordersIntent: ordersIntent,
            );
          }),
          operation: 'mirror table snapshot $tableId to $controlTermId',
        );
      } catch (error) {
        LoggingUtil.warning(
          '[CentralServerManager] Failed targeted snapshot mirror '
          '$tableId to $controlTermId: $error',
        );
      }
    }
  }

  bool _isTransientSqlWriteError(Object error) {
    final message = error.toString().toLowerCase();
    return message.contains('native error: 1205') ||
        message.contains('[40001]') ||
        message.contains('deadlock') ||
        message.contains('serialization failure') ||
        message.contains('lock request time out') ||
        message.contains('lock timeout');
  }

  Future<T> _withSqlTransientRetry<T>(
    Future<T> Function() action, {
    required String operation,
    int maxAttempts = 3,
  }) async {
    Object? lastError;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        return await action();
      } catch (e) {
        lastError = e;
        if (!_isTransientSqlWriteError(e) || attempt == maxAttempts) {
          rethrow;
        }
        final delayMs = 75 * attempt * attempt;
        print(
          '[CentralServerManager] Transient SQL write failure during '
          '$operation; retrying attempt ${attempt + 1}/$maxAttempts in ${delayMs}ms: $e',
        );
        await Future.delayed(Duration(milliseconds: delayMs));
      }
    }
    throw StateError('Unexpected retry exhaustion for $operation: $lastError');
  }

  Future<void> _ensureMasterRecordMapTable(DatabaseProvider db) async {
    await db.execute('''
      IF NOT EXISTS (
        SELECT * FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_NAME = 'CentralMasterRecordMap'
      )
      CREATE TABLE [dbo].[CentralMasterRecordMap] (
        [ID] [int] IDENTITY(1,1) NOT NULL PRIMARY KEY,
        [TableName] [nvarchar](128) NOT NULL,
        [SourceSTOREId] [nvarchar](100) NOT NULL,
        [SourceRecordId] [int] NOT NULL,
        [MasterRecordId] [int] NOT NULL,
        [UpdatedAt] [datetime] NOT NULL DEFAULT GETDATE()
      )
    ''');

    await db.execute('''
      IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = 'UX_CentralMasterRecordMap_Source'
          AND object_id = OBJECT_ID('[dbo].[CentralMasterRecordMap]')
      )
      CREATE UNIQUE INDEX [UX_CentralMasterRecordMap_Source]
      ON [dbo].[CentralMasterRecordMap] ([TableName], [SourceSTOREId], [SourceRecordId])
    ''');
  }

  Future<int?> _getMappedMasterRecordId(
    DatabaseProvider db, {
    required String tableName,
    required String sourceStoreId,
    required int sourceRecordId,
  }) async {
    await _ensureMasterRecordMapTable(db);

    final rows = await db.rawQuery(
      'SELECT TOP 1 [MasterRecordId] FROM [dbo].[CentralMasterRecordMap] '
      'WHERE [TableName] = ? AND [SourceSTOREId] = ? AND [SourceRecordId] = ?',
      [tableName, sourceStoreId, sourceRecordId],
    );
    if (rows.isEmpty) {
      return null;
    }
    return _coerceInt(rows.first['MasterRecordId']);
  }

  Future<void> _upsertMasterRecordMap(
    DatabaseProvider db, {
    required String tableName,
    required String sourceStoreId,
    required int sourceRecordId,
    required int masterRecordId,
  }) async {
    await _ensureMasterRecordMapTable(db);
    await db.execute(
      'DELETE FROM [dbo].[CentralMasterRecordMap] '
      'WHERE [TableName] = ? AND [SourceSTOREId] = ? AND [SourceRecordId] = ?',
      [tableName, sourceStoreId, sourceRecordId],
    );
    await db.execute(
      'INSERT INTO [dbo].[CentralMasterRecordMap] '
      '([TableName], [SourceSTOREId], [SourceRecordId], [MasterRecordId], [UpdatedAt]) '
      'VALUES (?, ?, ?, ?, GETDATE())',
      [tableName, sourceStoreId, sourceRecordId, masterRecordId],
    );
  }

  Future<void> _deleteMasterRecordMap(
    DatabaseProvider db, {
    required String tableName,
    required String sourceStoreId,
    required int sourceRecordId,
  }) async {
    await _ensureMasterRecordMapTable(db);
    await db.execute(
      'DELETE FROM [dbo].[CentralMasterRecordMap] '
      'WHERE [TableName] = ? AND [SourceSTOREId] = ? AND [SourceRecordId] = ?',
      [tableName, sourceStoreId, sourceRecordId],
    );
  }

  Future<Map<String, dynamic>> _prepareTransactionalMasterRecord(
    DatabaseProvider masterDb,
    String tableName,
    Map<String, dynamic> row,
    List<String>? validColumns, {
    required String sourceStoreId,
  }) async {
    final filtered = validColumns != null
        ? Map<String, dynamic>.fromEntries(
            row.entries.where((entry) => validColumns.contains(entry.key)),
          )
        : Map<String, dynamic>.from(row);

    filtered.remove('ID');
    filtered.remove('id');

    if ((validColumns == null || validColumns.contains('STOREId')) &&
        (!filtered.containsKey('STOREId') ||
            filtered['STOREId'] == null ||
            filtered['STOREId'].toString().isEmpty)) {
      filtered['STOREId'] = sourceStoreId;
    }

    if ((validColumns == null || validColumns.contains('StoreId')) &&
        (!filtered.containsKey('StoreId') ||
            filtered['StoreId'] == null ||
            filtered['StoreId'].toString().isEmpty)) {
      filtered['StoreId'] = sourceStoreId;
    }

    final foreignKeys = kMasterReplicatedForeignKeys[tableName];
    if (foreignKeys != null) {
      for (final entry in foreignKeys.entries) {
        final sourceParentId = _coerceInt(filtered[entry.key]);
        if (sourceParentId == null) {
          continue;
        }

        final masterParentId = await _getMappedMasterRecordId(
          masterDb,
          tableName: entry.value,
          sourceStoreId: sourceStoreId,
          sourceRecordId: sourceParentId,
        );
        if (masterParentId == null) {
          throw StateError(
            'Missing master mapping for $tableName.${entry.key} '
            '=$sourceParentId from store $sourceStoreId',
          );
        }
        filtered[entry.key] = masterParentId;
      }
    }

    return filtered;
  }

  Future<Map<String, dynamic>?> _loadStoreRecordForMasterReplication(
    CentralClient client, {
    required String sourceStoreId,
    required String tableName,
    required int sourceRecordId,
  }) async {
    try {
      final storeDb = await _dbManager.getClientProvider(
        client.clientId,
        client.port,
        storeId: sourceStoreId,
      );
      final rows = await storeDb.query(
        tableName,
        where: 'ID = ?',
        whereArgs: [sourceRecordId],
      );
      if (rows.isEmpty) {
        return null;
      }
      return Map<String, dynamic>.from(rows.first);
    } catch (_) {
      return null;
    }
  }

  Future<bool> _upsertTransactionalRecordToMaster(
    DatabaseProvider masterDb, {
    required String tableName,
    required List<String>? validColumns,
    required String sourceStoreId,
    required int sourceRecordId,
    required Map<String, dynamic> rowData,
  }) async {
    final row = await _prepareTransactionalMasterRecord(
      masterDb,
      tableName,
      rowData,
      validColumns,
      sourceStoreId: sourceStoreId,
    );
    if (row.isEmpty) {
      return false;
    }

    final mappedMasterRecordId = await _getMappedMasterRecordId(
      masterDb,
      tableName: tableName,
      sourceStoreId: sourceStoreId,
      sourceRecordId: sourceRecordId,
    );

    if (mappedMasterRecordId != null) {
      final affected = await masterDb.update(
        tableName,
        row,
        where: 'ID = ?',
        whereArgs: [mappedMasterRecordId],
      );
      if (affected > 0) {
        await _upsertMasterRecordMap(
          masterDb,
          tableName: tableName,
          sourceStoreId: sourceStoreId,
          sourceRecordId: sourceRecordId,
          masterRecordId: mappedMasterRecordId,
        );
        return true;
      }

      await _deleteMasterRecordMap(
        masterDb,
        tableName: tableName,
        sourceStoreId: sourceStoreId,
        sourceRecordId: sourceRecordId,
      );
    }

    final newMasterRecordId = await masterDb.insert(tableName, row);
    await _upsertMasterRecordMap(
      masterDb,
      tableName: tableName,
      sourceStoreId: sourceStoreId,
      sourceRecordId: sourceRecordId,
      masterRecordId: newMasterRecordId,
    );
    return true;
  }

  Future<bool> _replicateTransactionalChangesToMasterDb(
    CentralClient client,
    String tableName,
    List changes, {
    required String sourceStoreId,
  }) async {
    if (!shouldReplicateToMaster(tableName) ||
        isReferenceData(tableName) ||
        sourceStoreId.isEmpty) {
      return true;
    }

    try {
      final masterDb = await _dbManager.getMasterProvider(
        client.clientId,
        client.port,
      );
      final validColumns = await _getValidColumns(masterDb, tableName);
      await _ensureMasterRecordMapTable(masterDb);

      int applied = 0;
      int failed = 0;
      int skipped = 0;

      for (final change in changes) {
        if (change is! Map<String, dynamic>) {
          continue;
        }

        final sourceRecordId = _coerceInt(change['recordId']);
        final changeType = _coerceInt(change['changeType']) ?? 2;
        final changeDataStr = change['changeData'] as String?;

        if (sourceRecordId == null) {
          failed++;
          continue;
        }

        Map<String, dynamic>? changeData;
        if (changeDataStr != null && changeDataStr.isNotEmpty) {
          try {
            changeData = Map<String, dynamic>.from(
              jsonDecode(changeDataStr) as Map<String, dynamic>,
            );
          } catch (_) {
            failed++;
            continue;
          }
        }

        try {
          switch (changeType) {
            case 1:
              final record = changeData ??
                  await _loadStoreRecordForMasterReplication(
                    client,
                    sourceStoreId: sourceStoreId,
                    tableName: tableName,
                    sourceRecordId: sourceRecordId,
                  );
              if (record == null) {
                failed++;
                continue;
              }
              record['ID'] = sourceRecordId;
              final inserted = await _upsertTransactionalRecordToMaster(
                masterDb,
                tableName: tableName,
                validColumns: validColumns,
                sourceStoreId: sourceStoreId,
                sourceRecordId: sourceRecordId,
                rowData: record,
              );
              if (inserted) {
                applied++;
              } else {
                failed++;
              }
              break;
            case 2:
              final mappedMasterRecordId = await _getMappedMasterRecordId(
                masterDb,
                tableName: tableName,
                sourceStoreId: sourceStoreId,
                sourceRecordId: sourceRecordId,
              );

              if (mappedMasterRecordId != null && changeData != null) {
                final updateRow = await _prepareTransactionalMasterRecord(
                  masterDb,
                  tableName,
                  changeData,
                  validColumns,
                  sourceStoreId: sourceStoreId,
                );
                if (updateRow.isNotEmpty) {
                  final affected = await masterDb.update(
                    tableName,
                    updateRow,
                    where: 'ID = ?',
                    whereArgs: [mappedMasterRecordId],
                  );
                  if (affected > 0) {
                    applied++;
                    break;
                  }
                }

                await _deleteMasterRecordMap(
                  masterDb,
                  tableName: tableName,
                  sourceStoreId: sourceStoreId,
                  sourceRecordId: sourceRecordId,
                );
              }

              final fullRecord = await _loadStoreRecordForMasterReplication(
                client,
                sourceStoreId: sourceStoreId,
                tableName: tableName,
                sourceRecordId: sourceRecordId,
              );
              if (fullRecord == null) {
                failed++;
                continue;
              }

              final updated = await _upsertTransactionalRecordToMaster(
                masterDb,
                tableName: tableName,
                validColumns: validColumns,
                sourceStoreId: sourceStoreId,
                sourceRecordId: sourceRecordId,
                rowData: fullRecord,
              );
              if (updated) {
                applied++;
              } else {
                failed++;
              }
              break;
            case 3:
              final mappedMasterRecordId = await _getMappedMasterRecordId(
                masterDb,
                tableName: tableName,
                sourceStoreId: sourceStoreId,
                sourceRecordId: sourceRecordId,
              );
              if (mappedMasterRecordId == null) {
                skipped++;
                continue;
              }

              await masterDb.delete(
                tableName,
                where: 'ID = ?',
                whereArgs: [mappedMasterRecordId],
              );
              await _deleteMasterRecordMap(
                masterDb,
                tableName: tableName,
                sourceStoreId: sourceStoreId,
                sourceRecordId: sourceRecordId,
              );
              applied++;
              break;
            default:
              skipped++;
          }
        } catch (e) {
          failed++;
          print(
            '[CentralServerManager] Master DB transactional sync error '
            'for $tableName#$sourceRecordId: $e',
          );
        }
      }

      if (applied > 0 || failed > 0 || skipped > 0) {
        print(
          '[CentralServerManager] Master DB transactional sync $tableName '
          'from "$sourceStoreId": $applied applied, $failed failed, '
          '$skipped skipped',
        );
      }

      if (tableName == 'Sales' && applied > 0) {
        final salesBackfill = SalesPerDayBackfillService(masterDb);
        await salesBackfill.refreshDays(_extractSalesDatesFromChanges(changes));
      }
      return failed == 0;
    } catch (e) {
      print(
        '[CentralServerManager] Master DB transactional replication error '
        'for $tableName from "$sourceStoreId": $e',
      );
      return false;
    }
  }

  int? _caseInsensitiveIntValue(
    Map<String, dynamic> row,
    List<String> keys,
  ) {
    for (final key in keys) {
      final value = row[key];
      if (value != null) {
        return _coerceInt(value);
      }
    }

    final lowerKeys = keys.map((key) => key.toLowerCase()).toSet();
    for (final entry in row.entries) {
      if (lowerKeys.contains(entry.key.toLowerCase())) {
        return _coerceInt(entry.value);
      }
    }

    return null;
  }

  Future<List<String>?> _getValidColumns(
    DatabaseProvider db,
    String tableName,
  ) async {
    try {
      final rows = await db.rawQuery(
        'SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = ?',
        [tableName],
      );
      return rows.map((row) => row['COLUMN_NAME'] as String).toList();
    } catch (_) {
      return null;
    }
  }

  Future<(int applied, int failed)> _applyDataSyncChangesToReplicaDb({
    required DatabaseProvider db,
    required String tableName,
    required List<dynamic> changes,
  }) {
    return db.withTransaction(() => _applyDataSyncChangesToReplicaDbInTransaction(
      db: db,
      tableName: tableName,
      changes: changes,
    ));
  }

  Future<(int applied, int failed)> _applyDataSyncChangesToReplicaDbInTransaction({
    required DatabaseProvider db,
    required String tableName,
    required List<dynamic> changes,
  }) async {
    if (operatorSyncTables.contains(tableName)) {
      final result = await applyCentralOperatorSyncChanges(db: db, tableName: tableName, changes: changes);
      return (result.applied, 0);
    }
    List<String>? validColumns;
    try {
      final colRows = await db.rawQuery(
        "SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = ?",
        [tableName],
      );
      validColumns = colRows.map((r) => r['COLUMN_NAME'] as String).toList();
    } catch (_) {}

    var applied = 0;
    var failed = 0;

    for (final change in changes) {
      if (change is! Map<String, dynamic>) {
        continue;
      }
      try {
        final recordId = _coerceInt(change['recordId']);
        final changeType = _coerceInt(change['changeType']) ?? 2;
        final changeDataStr = change['changeData'] as String?;

        if (recordId == null) {
          failed++;
          continue;
        }

        Map<String, dynamic>? changeData;
        if (changeDataStr != null && changeDataStr.isNotEmpty) {
          try {
            changeData = Map<String, dynamic>.from(
              jsonDecode(changeDataStr) as Map<String, dynamic>,
            );
          } catch (_) {
            failed++;
            continue;
          }
        }

        switch (changeType) {
          case 1:
            if (changeData != null) {
              if (!_centralSyncNonIdKeyColumns.containsKey(tableName)) {
                changeData['ID'] = recordId;
              }
              if (validColumns != null &&
                  changeData.keys.any((key) => !validColumns!.contains(key))) {
                failed++;
                continue;
              }
              try {
                await db.execute('SET IDENTITY_INSERT [$tableName] ON');
              } catch (_) {}
              try {
                await db.insert(tableName, changeData);
                applied++;
              } catch (_) {
                changeData.remove('ID');
                if (changeData.isNotEmpty) {
                  try {
                    final updated = await updateCentralSyncRow(
                      db: db,
                      tableName: tableName,
                      recordId: recordId,
                      values: changeData,
                    );
                    if (updated > 0) {
                      applied++;
                    } else {
                      failed++;
                    }
                  } catch (_) {
                    failed++;
                  }
                } else {
                  failed++;
                }
              } finally {
                try {
                  await db.execute('SET IDENTITY_INSERT [$tableName] OFF');
                } catch (_) {}
              }
            }
            break;
          case 2:
            if (changeData != null) {
              changeData.remove('ID');
              changeData.remove('id');
              if (validColumns != null &&
                  changeData.keys.any((key) => !validColumns!.contains(key))) {
                failed++;
                continue;
              }
              if (changeData.isNotEmpty) {
                final updated = await updateCentralSyncRow(
                  db: db,
                  tableName: tableName,
                  recordId: recordId,
                  values: changeData,
                );
                if (updated > 0) {
                  applied++;
                } else {
                  final inserted = await _insertMissingReferenceDataRow(
                    db: db,
                    tableName: tableName,
                    recordId: recordId,
                    rowData: changeData,
                    validColumns: validColumns,
                  );
                  if (inserted) {
                    applied++;
                  } else {
                    failed++;
                  }
                }
              }
            }
            break;
          case 3:
            await deleteCentralSyncRow(
              db: db,
              tableName: tableName,
              recordId: recordId,
              values: changeData ?? const <String, dynamic>{},
            );
            applied++;
            break;
        }
      } catch (_) {
        failed++;
      }
    }

    return (applied, failed);
  }

  Future<bool> _mirrorDataSyncChangesToControlReplicas({
    required CentralClient client,
    required ClientSyncServer? syncServer,
    required String sourceStoreId,
    required String tableName,
    required List<dynamic> changes,
  }) async {
    if (!kControlReplicaTables.contains(tableName)) {
      return true;
    }

    final controlTermIds = <String>{
      if (syncServer != null)
        ...syncServer.getConnectedControlDeviceIdsForStore(sourceStoreId),
    };

    final connectionApiKeyRepo = _connectionApiKeyRepo;
    if (connectionApiKeyRepo != null) {
      final clientKeys = await connectionApiKeyRepo.getByClientId(
        client.clientId,
      );
      controlTermIds.addAll(
        collectControlReplicaTermIdsForStore(
          storeId: sourceStoreId,
          connectionKeys: clientKeys,
        ),
      );
    }

    if (controlTermIds.isEmpty) {
      return true;
    }

    var allMirrorsSucceeded = true;
    final sortedTermIds = controlTermIds.toList()..sort();
    for (final controlTermId in sortedTermIds) {
      try {
        await _ensureReplicaDatabaseExists(client, controlTermId);
        final targetDb = await _dbManager.getClientProvider(
          client.clientId,
          client.port,
          storeId: controlTermId,
        );
        await mirrorCentralReplicaChanges(
          changeCount: changes.length,
          applyChanges: () async {
            final (mirrored, failed) = await _applyDataSyncChangesToReplicaDb(
              db: targetDb,
              tableName: tableName,
              changes: changes,
            );
            if (mirrored > 0 || failed > 0) {
              print(
                '[CentralServerManager] Control replica mirror "$tableName" '
                '→ "$controlTermId": $mirrored applied, $failed failed',
              );
            }
            return (mirrored, failed);
          },
          reconcile: () => _syncControlReplicaFromStore(
            client: client,
            controlTermId: controlTermId,
            sourceStoreId: sourceStoreId,
            tables: [tableName],
          ),
        );
      } catch (e) {
        allMirrorsSucceeded = false;
        print(
          '[CentralServerManager] Control replica mirror failed for '
          '"$controlTermId" table "$tableName": $e',
        );
      }
    }
    return allMirrorsSucceeded;
  }

  Future<bool> _insertMissingReferenceDataRow({
    required DatabaseProvider db,
    required String tableName,
    required int recordId,
    required Map<String, dynamic> rowData,
    required List<String>? validColumns,
  }) async {
    if (!isReferenceData(tableName)) {
      return false;
    }

    final insertData = Map<String, dynamic>.from(rowData);
    if (!_centralSyncNonIdKeyColumns.containsKey(tableName)) {
      insertData['ID'] = recordId;
    }
    if (validColumns != null) {
      insertData.removeWhere((key, _) => !validColumns.contains(key));
    }
    if (insertData.length <= 1) {
      return false;
    }

    try {
      await db.execute('SET IDENTITY_INSERT [$tableName] ON');
    } catch (_) {}

    try {
      final columns = insertData.keys.map((column) => '[$column]').join(', ');
      final placeholders = List.filled(insertData.length, '?').join(', ');
      await db.rawQuery(
        'INSERT INTO [$tableName] ($columns) VALUES ($placeholders)',
        insertData.values.toList(),
      );
      return true;
    } catch (_) {
      return false;
    } finally {
      try {
        await db.execute('SET IDENTITY_INSERT [$tableName] OFF');
      } catch (_) {}
    }
  }

  Future<int> _insertReplicaTableData({
    required DatabaseProvider sourceDb,
    required DatabaseProvider targetDb,
    required String tableName,
    Set<String>? setBasedCopiedTables,
  }) async {
    final validColumns = await ensureCentralReplicaTableColumns(
      sourceDb: sourceDb,
      targetDb: targetDb,
      tableName: tableName,
    );

    if (sourceDb.isSqlServer && targetDb.isSqlServer) {
      final databaseSql = 'SELECT DB_NAME() AS DatabaseName, '
          "CONVERT(nvarchar(128), SERVERPROPERTY('ServerName')) AS ServerName";
      Map<String, dynamic>? sourceInfo;
      Map<String, dynamic>? targetInfo;
      try {
        sourceInfo = (await sourceDb.rawQuery(databaseSql)).single;
        targetInfo = (await targetDb.rawQuery(databaseSql)).single;
      } catch (_) {}

      final sourceServer = sourceInfo?['ServerName']?.toString();
      final targetServer = targetInfo?['ServerName']?.toString();
      final sourceDatabase = sourceInfo?['DatabaseName']?.toString();
      if (sourceServer != null &&
          sourceServer.isNotEmpty &&
          sourceServer == targetServer &&
          sourceDatabase != null &&
          sourceDatabase.isNotEmpty) {
        final sourceColumnRows = await sourceDb.rawQuery(
          'SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS '
          "WHERE TABLE_SCHEMA = 'dbo' AND TABLE_NAME = ? "
          'ORDER BY ORDINAL_POSITION',
          [tableName],
        );
        final copySql = buildCentralReplicaBulkCopySql(
          sourceDatabaseName: sourceDatabase,
          tableName: tableName,
          sourceColumns: sourceColumnRows
              .map((row) => row['COLUMN_NAME'].toString())
              .toList(growable: false),
          targetColumns: validColumns,
        );
        if (copySql == null) return 0;

        final escapedTableName = '[${tableName.replaceAll(']', ']]')}]';
        final rowCountRows = await sourceDb.rawQuery(
          'SELECT COUNT_BIG(*) AS ReplicaRowCount '
          'FROM [dbo].$escapedTableName',
        );
        final rowCount =
            _coerceInt(rowCountRows.firstOrNull?['ReplicaRowCount']) ?? 0;
        final identityColumns = await targetDb.rawQuery(
          'SELECT [name] FROM sys.identity_columns '
          'WHERE [object_id] = OBJECT_ID(?)',
          ['[dbo].$escapedTableName'],
        );
        var identityEnabled = false;
        try {
          if (identityColumns.isNotEmpty) {
            await targetDb.execute(
              'SET IDENTITY_INSERT [dbo].$escapedTableName ON',
            );
            identityEnabled = true;
          }
          await targetDb.execute(copySql);
        } finally {
          if (identityEnabled) {
            await targetDb.execute(
              'SET IDENTITY_INSERT [dbo].$escapedTableName OFF',
            );
          }
        }
        setBasedCopiedTables?.add(tableName);
        return rowCount;
      }
    }

    final rows = await sourceDb.query(tableName);
    return insertCentralReplicaRows(
      db: targetDb,
      tableName: tableName,
      rows: rows,
      validColumns: validColumns,
    );
  }

  Future<void> _refreshControlReplicaTables({
    required DatabaseProvider sourceDb,
    required DatabaseProvider targetDb,
    required List<String> tableNames,
    Set<String>? setBasedCopiedTables,
  }) async {
    final disabledConstraintTables = <String>[];

    try {
      for (final tableName in tableNames) {
        try {
          await targetDb.execute(
            'ALTER TABLE [$tableName] NOCHECK CONSTRAINT ALL',
          );
          disabledConstraintTables.add(tableName);
        } catch (e) {
          print(
            '[CentralServerManager] Could not disable replica constraints for '
            '$tableName: $e',
          );
        }
      }

      for (final tableName in tableNames.reversed) {
        await targetDb.execute('DELETE FROM [$tableName]');
      }

      for (final tableName in tableNames) {
        final inserted = await _insertReplicaTableData(
          sourceDb: sourceDb,
          targetDb: targetDb,
          tableName: tableName,
          setBasedCopiedTables: setBasedCopiedTables,
        );
        if (inserted > 0) {
          print(
            '[CentralServerManager] Control replica refreshed $tableName: '
            '$inserted rows',
          );
        }
      }
    } finally {
      for (final tableName in disabledConstraintTables.reversed) {
        try {
          await targetDb.execute(
            'ALTER TABLE [$tableName] WITH CHECK CHECK CONSTRAINT ALL',
          );
        } catch (e) {
          print(
            '[CentralServerManager] Could not re-enable replica constraints for '
            '$tableName: $e',
          );
        }
      }
    }
  }

  Future<void> _verifyControlReplicaTables({
    required DatabaseProvider sourceDb,
    required DatabaseProvider targetDb,
    required List<String> tableNames,
    Set<String> setBasedCopiedTables = const <String>{},
  }) =>
      verifyCentralReplicaTables(
        sourceDb: sourceDb,
        targetDb: targetDb,
        tableNames: tableNames,
        setBasedCopiedTables: setBasedCopiedTables,
      );

  Future<void> _replaceReplicaTableData({
    required DatabaseProvider sourceDb,
    required DatabaseProvider targetDb,
    required String tableName,
  }) async {
    await _refreshControlReplicaTables(
      sourceDb: sourceDb,
      targetDb: targetDb,
      tableNames: <String>[tableName],
    );

    await _verifyControlReplicaTables(
      sourceDb: sourceDb,
      targetDb: targetDb,
      tableNames: <String>[tableName],
    );
  }

  Future<void> _syncControlReplicaFromStore({
    required CentralClient client,
    required String controlTermId,
    required String sourceStoreId,
    List<String>? tables,
  }) async {
    final mirrorTables =
        (tables == null || tables.isEmpty) ? kControlReplicaTables : tables;

    final sourceExists = await _dbManager.clientDatabaseExists(
      client.clientId,
      client.port,
      storeId: sourceStoreId,
    );
    if (!sourceExists) {
      throw Exception(
        'No existe la base de datos de la tienda $sourceStoreId en Central.',
      );
    }

    await _ensureReplicaDatabaseExists(client, controlTermId);

    final sourceDb = await _dbManager.getClientProvider(
      client.clientId,
      client.port,
      storeId: sourceStoreId,
    );
    final targetDb = await _dbManager.getClientProvider(
      client.clientId,
      client.port,
      storeId: controlTermId,
    );

    return withCentralReplicaRefresh<void>(
      sourceDb: sourceDb,
      targetDb: targetDb,
      refresh: () async {
        final previousStoreId = await _getControlReplicaSourceStoreId(targetDb);
        final staleTables = <String>[];
        for (final tableName in mirrorTables) {
          await ensureCentralReplicaTableColumns(
            sourceDb: sourceDb,
            targetDb: targetDb,
            tableName: tableName,
          );
        }

        if (previousStoreId != sourceStoreId) {
          staleTables.addAll(mirrorTables);
        } else {
          for (final tableName in mirrorTables) {
            final matches = await centralReplicaTablesMatch(
              sourceDb: sourceDb,
              targetDb: targetDb,
              tableName: tableName,
            );
            if (!matches) {
              staleTables.add(tableName);
            }
          }
        }

        if (staleTables.isEmpty) {
          return;
        }

        print(
          '[CentralServerManager] Refreshing control replica "$controlTermId" '
          'from store "$sourceStoreId" (${staleTables.length}/${mirrorTables.length} stale tables)',
        );

        final refreshTables = controlReplicaRefreshTables(staleTables);
        for (final tableName in refreshTables) {
          if (staleTables.contains(tableName)) continue;
          await ensureCentralReplicaTableColumns(
            sourceDb: sourceDb,
            targetDb: targetDb,
            tableName: tableName,
          );
        }
        final setBasedCopiedTables = <String>{};
        await _refreshControlReplicaTables(
          sourceDb: sourceDb,
          targetDb: targetDb,
          tableNames: refreshTables,
          setBasedCopiedTables: setBasedCopiedTables,
        );

        await _verifyControlReplicaTables(
          sourceDb: sourceDb,
          targetDb: targetDb,
          tableNames: refreshTables,
          setBasedCopiedTables: setBasedCopiedTables,
        );

        await _setControlReplicaSourceStoreId(
          targetDb,
          controlTermId: controlTermId,
          sourceStoreId: sourceStoreId,
        );
      },
    );
  }

  Future<bool> _syncControlReplicasFromAuthoritativeStoreState({
    required CentralClient client,
    required ClientSyncServer syncServer,
    required String sourceStoreId,
  }) async {
    final controlTermIds = await _controlReplicaTermIdsForStore(
      client: client,
      syncServer: syncServer,
      sourceStoreId: sourceStoreId,
    );
    if (controlTermIds.isEmpty) {
      return true;
    }

    var allMirrorsSucceeded = true;
    for (final controlTermId in controlTermIds) {
      try {
        await _syncControlReplicaFromStore(
          client: client,
          controlTermId: controlTermId,
          sourceStoreId: sourceStoreId,
          tables: liveCaptureTables,
        );
      } catch (e) {
        allMirrorsSucceeded = false;
        print(
          '[CentralServerManager] Failed authoritative store-state replica '
          'refresh for "$controlTermId" from "$sourceStoreId": $e',
        );
      }
    }
    return allMirrorsSucceeded;
  }

  // ==================== Master DB replication ====================

  /// Replicates a batch of records to the master DB (clientId-port, no storeId).
  ///
  /// - **Tier 1 (reference)**: Preserves IDs via IDENTITY_INSERT and updates
  ///   existing rows when an initial upload carries newer values.
  /// - **Tier 2 (transactional)**: Auto-generates new IDs in the master DB.
  ///   The STOREId column already present in each row identifies the source store.
  /// - **Selected Tier 3**: PaymentResult is replicated for REST reporting.
  /// - **Tier 4**: Not replicated (local-only data).
  Future<void> _replicateToMasterDb(
    CentralClient client,
    String tableName,
    List records, {
    String? sourceStoreId,
  }) async {
    if (!shouldReplicateToMaster(tableName) ||
      kTier4LocalOnlyTables.contains(tableName)) {
      return;
    }
    if (records.isEmpty) return;

    try {
      final masterDb = await _dbManager.getMasterProvider(
        client.clientId,
        client.port,
      );

      final validColumns = await _getValidColumns(masterDb, tableName);

      int replicated = 0;
      int skipped = 0;

      if (isReferenceData(tableName)) {
        // ── Tier 1: IDENTITY_INSERT ON — preserve original IDs ──
        try {
          await masterDb.execute('SET IDENTITY_INSERT [$tableName] ON');
        } catch (_) {}

        for (final record in records) {
          if (record is! Map<String, dynamic>) continue;
          final filtered = validColumns != null
              ? Map<String, dynamic>.fromEntries(
                  record.entries.where((e) => validColumns.contains(e.key)),
                )
              : Map<String, dynamic>.from(record);
          try {
            final columns = filtered.keys.map((c) => '[$c]').join(', ');
            final placeholders = List.filled(filtered.length, '?').join(', ');
            await masterDb.rawQuery(
              'INSERT INTO [$tableName] ($columns) VALUES ($placeholders)',
              filtered.values.toList(),
            );
            replicated++;
          } catch (_) {
            final recordId = _centralSyncNonIdKeyColumns.containsKey(tableName)
                ? 0 : _coerceInt(record['ID'] ?? record['id']);
            if (recordId == null) {
              skipped++;
              continue;
            }

            final updateData = Map<String, dynamic>.from(filtered)
              ..remove('ID')
              ..remove('id');
            if (updateData.isEmpty) {
              skipped++;
              continue;
            }

            final updated = await updateCentralSyncRow(
              db: masterDb,
              tableName: tableName,
              recordId: recordId,
              values: updateData,
            );
            if (updated > 0) {
              replicated++;
            } else {
              skipped++;
            }
          }
        }

        try {
          await masterDb.execute('SET IDENTITY_INSERT [$tableName] OFF');
        } catch (_) {}
      } else {
        if (sourceStoreId == null || sourceStoreId.isEmpty) {
          print(
            '[CentralServerManager] Skipping Tier 2 master replication for '
            '$tableName without a source store id',
          );
          return;
        }

        await _ensureMasterRecordMapTable(masterDb);

        for (final record in records) {
          if (record is! Map<String, dynamic>) continue;
          try {
            final sourceRecordId = _coerceInt(record['ID']);
            if (sourceRecordId == null) {
              skipped++;
              continue;
            }

            final replicatedRecord = await _upsertTransactionalRecordToMaster(
              masterDb,
              tableName: tableName,
              validColumns: validColumns,
              sourceStoreId: sourceStoreId,
              sourceRecordId: sourceRecordId,
              rowData: Map<String, dynamic>.from(record),
            );
            if (replicatedRecord) {
              replicated++;
            } else {
              skipped++;
            }
          } catch (_) {
            skipped++;
          }
        }
      }

      if (replicated > 0) {
        print(
          '[CentralServerManager] Master DB ← $tableName: '
          '$replicated replicated, $skipped skipped',
        );
      }

      if (tableName == 'Sales' && replicated > 0) {
        final salesBackfill = SalesPerDayBackfillService(masterDb);
        await salesBackfill.refreshDays(_extractSalesDatesFromRecords(records));
      }
    } catch (e) {
      print(
        '[CentralServerManager] Master DB replication error for $tableName: $e',
      );
    }
  }

  Iterable<DateTime> _extractSalesDatesFromRecords(List records) sync* {
    for (final record in records) {
      if (record is! Map) {
        continue;
      }

      final map = Map<String, dynamic>.from(record);
      final parsed = _parseSalesDate(map['AccountDate'] ?? map['SaleDate']);
      if (parsed != null) {
        yield parsed;
      }
    }
  }

  Iterable<DateTime> _extractSalesDatesFromChanges(List changes) sync* {
    for (final change in changes) {
      if (change is! Map) {
        continue;
      }

      final map = Map<String, dynamic>.from(change);
      final changeDataStr = map['changeData']?.toString();
      if (changeDataStr == null || changeDataStr.isEmpty) {
        continue;
      }

      try {
        final changeData = Map<String, dynamic>.from(
          jsonDecode(changeDataStr) as Map<String, dynamic>,
        );
        final parsed = _parseSalesDate(
          changeData['AccountDate'] ?? changeData['SaleDate'],
        );
        if (parsed != null) {
          yield parsed;
        }
      } catch (_) {}
    }
  }

  DateTime? _parseSalesDate(dynamic value) {
    final raw = value?.toString();
    if (raw == null || raw.isEmpty) {
      return null;
    }

    final parsed = DateTime.tryParse(raw);
    if (parsed == null) {
      return null;
    }

    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  /// Replicates ChangeLog-based changes to the master DB.
  /// Only used for Tier 1 (reference data) since IDs are preserved and
  /// consistent across stores. Tier 2 transactional data flows through
  /// [_replicateToMasterDb] via sale_created events.
  Future<bool> _replicateChangesToMasterDb(
    CentralClient client,
    String tableName,
    List changes,
  ) async {
    if (!isReferenceData(tableName)) return true;

    try {
      final masterDb = await _dbManager.getMasterProvider(
        client.clientId,
        client.port,
      );

      if (_centralSyncNonIdKeyColumns.containsKey(tableName) || operatorSyncTables.contains(tableName)) {
        final (applied, failed) = await _applyDataSyncChangesToReplicaDb(
          db: masterDb,
          tableName: tableName,
          changes: changes,
        );
        print('[CentralServerManager] Master category translations: $applied applied, $failed failed');
        return failed == 0;
      }

      List<String>? validColumns;
      try {
        final colRows = await masterDb.rawQuery(
          "SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = ?",
          [tableName],
        );
        validColumns = colRows.map((r) => r['COLUMN_NAME'] as String).toList();
      } catch (_) {}

      int applied = 0;
      int failed = 0;

      for (final change in changes) {
        if (change is! Map<String, dynamic>) continue;
        try {
          final recordId = _coerceInt(change['recordId']);
          final changeType = _coerceInt(change['changeType']) ?? 2;
          final changeDataStr = change['changeData'] as String?;
          if (recordId == null) {
            failed++;
            continue;
          }

          Map<String, dynamic>? changeData;
          if (changeDataStr != null && changeDataStr.isNotEmpty) {
            try {
              changeData = Map<String, dynamic>.from(
                jsonDecode(changeDataStr) as Map<String, dynamic>,
              );
            } catch (_) {
              failed++;
              continue;
            }
          }

          switch (changeType) {
            case 1: // insert
              if (changeData != null) {
                changeData['ID'] = recordId;
                if (validColumns != null) {
                  changeData.removeWhere((k, _) => !validColumns!.contains(k));
                }
                try {
                  await masterDb.execute('SET IDENTITY_INSERT [$tableName] ON');
                } catch (_) {}
                try {
                  final cols = changeData.keys.map((c) => '[$c]').join(', ');
                  final ph = List.filled(changeData.length, '?').join(', ');
                  await masterDb.rawQuery(
                    'INSERT INTO [$tableName] ($cols) VALUES ($ph)',
                    changeData.values.toList(),
                  );
                  applied++;
                } catch (_) {
                  // Already exists — try update
                  changeData.remove('ID');
                  if (changeData.isNotEmpty) {
                    try {
                      await masterDb.update(
                        tableName,
                        changeData,
                        where: 'ID = ?',
                        whereArgs: [recordId],
                      );
                      applied++;
                    } catch (_) {
                      failed++;
                    }
                  } else {
                    failed++;
                  }
                } finally {
                  try {
                    await masterDb.execute(
                      'SET IDENTITY_INSERT [$tableName] OFF',
                    );
                  } catch (_) {}
                }
              }
              break;

            case 2: // update
              if (changeData != null) {
                changeData.remove('ID');
                changeData.remove('id');
                if (validColumns != null) {
                  changeData.removeWhere((k, _) => !validColumns!.contains(k));
                }
                if (changeData.isNotEmpty) {
                  final updated = await masterDb.update(
                    tableName,
                    changeData,
                    where: 'ID = ?',
                    whereArgs: [recordId],
                  );
                  if (updated > 0) {
                    applied++;
                  } else {
                    final inserted = await _insertMissingReferenceDataRow(
                      db: masterDb,
                      tableName: tableName,
                      recordId: recordId,
                      rowData: changeData,
                      validColumns: validColumns,
                    );
                    if (inserted) {
                      applied++;
                    } else {
                      failed++;
                    }
                  }
                }
              }
              break;

            case 3: // delete
              await masterDb.delete(
                tableName,
                where: 'ID = ?',
                whereArgs: [recordId],
              );
              applied++;
              break;
          }
        } catch (e) {
          failed++;
        }
      }

      if (applied > 0 || failed > 0) {
        print(
          '[CentralServerManager] Master DB changes ← $tableName: '
          '$applied applied, $failed failed',
        );
      }
      return failed == 0;
    } catch (e) {
      print(
        '[CentralServerManager] Master DB change replication error for $tableName: $e',
      );
      return false;
    }
  }

  int _parseMigrationVersion(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _normalizeLegacyMigrationSql(int version, String sql) {
    final normalizedSql = sql.toLowerCase();
    if (version == 62 &&
      normalizedSql.contains('tippercentage') &&
      normalizedSql.contains('restauranttable')) {
      return '''
IF OBJECT_ID('dbo.RestaurantTable', 'U') IS NULL
BEGIN
  THROW 51062, 'v62 requires dbo.RestaurantTable to exist before applying', 1;
END;
IF COL_LENGTH('dbo.RestaurantTable', 'TipPercentage') IS NULL
  ALTER TABLE [dbo].[RestaurantTable] ADD [TipPercentage] [decimal](18,2) NULL;
IF COL_LENGTH('dbo.RestaurantTable', 'TipPercentage') IS NULL
BEGIN
  THROW 51063, 'v62 did not create dbo.RestaurantTable.TipPercentage', 1;
END;
PRINT 'v62: Add TipPercentage to RestaurantTable';
''';
    }

    if (version != 38) {
      return sql;
    }

    final trimmed = sql.trim();
    if (trimmed.isEmpty ||
        trimmed.contains("EXEC(N'") ||
        !trimmed.contains('rt.BlockedByTERMId') ||
        !trimmed.contains('RestaurantSubTable')) {
      return sql;
    }

    return '''
IF OBJECT_ID('dbo.RestaurantSubTable', 'U') IS NOT NULL
   AND OBJECT_ID('dbo.RestaurantTable', 'U') IS NOT NULL
BEGIN
  IF EXISTS (SELECT 1 FROM [dbo].[RestaurantTable] WHERE [ParentTable] IS NOT NULL)
  BEGIN
    SET IDENTITY_INSERT [dbo].[RestaurantSubTable] ON;
    IF COL_LENGTH('dbo.RestaurantTable', 'BlockedByTERMId') IS NOT NULL
       AND COL_LENGTH('dbo.RestaurantTable', 'BlockedAt') IS NOT NULL
    BEGIN
      EXEC(N'
        INSERT INTO [dbo].[RestaurantSubTable]
          (ID, ParentTableId, SubtableNumber, TableNumber, TableName, Status,
           CurrentGuests, AssignedServer, BillAmount, PaymentStatus,
           OccupiedSince, BlockedByTERMId, BlockedAt, ModifiedSince)
        SELECT rt.ID, rt.ParentTable, rt.SubtableNumber,
               (SELECT pt.TableNumber FROM [dbo].[RestaurantTable] pt WHERE pt.ID = rt.ParentTable) * 1000 + rt.SubtableNumber,
               rt.TableName, rt.Status, rt.CurrentGuests, rt.AssignedServer,
               rt.BillAmount, rt.PaymentStatus, rt.OccupiedSince,
               rt.BlockedByTERMId, rt.BlockedAt, rt.ModifiedSince
        FROM [dbo].[RestaurantTable] rt
        WHERE rt.ParentTable IS NOT NULL
          AND rt.ID NOT IN (SELECT ID FROM [dbo].[RestaurantSubTable]);
      ');
    END
    ELSE
    BEGIN
      EXEC(N'
        INSERT INTO [dbo].[RestaurantSubTable]
          (ID, ParentTableId, SubtableNumber, TableNumber, TableName, Status,
           CurrentGuests, AssignedServer, BillAmount, PaymentStatus,
           OccupiedSince, BlockedByTERMId, BlockedAt, ModifiedSince)
        SELECT rt.ID, rt.ParentTable, rt.SubtableNumber,
               (SELECT pt.TableNumber FROM [dbo].[RestaurantTable] pt WHERE pt.ID = rt.ParentTable) * 1000 + rt.SubtableNumber,
               rt.TableName, rt.Status, rt.CurrentGuests, rt.AssignedServer,
               rt.BillAmount, rt.PaymentStatus, rt.OccupiedSince,
               NULL, NULL, rt.ModifiedSince
        FROM [dbo].[RestaurantTable] rt
        WHERE rt.ParentTable IS NOT NULL
          AND rt.ID NOT IN (SELECT ID FROM [dbo].[RestaurantSubTable]);
      ');
    END
    SET IDENTITY_INSERT [dbo].[RestaurantSubTable] OFF;

    IF OBJECT_ID('dbo.TableOrder', 'U') IS NOT NULL
    BEGIN
      UPDATE o SET
        o.SubTableId = o.[Table],
        o.[Table] = rst.ParentTableId
      FROM [dbo].[TableOrder] o
      INNER JOIN [dbo].[RestaurantSubTable] rst ON o.[Table] = rst.ID
      WHERE o.SubTableId IS NULL;
    END

    DELETE FROM [dbo].[RestaurantTable]
    WHERE [ParentTable] IS NOT NULL
      AND ID IN (SELECT ID FROM [dbo].[RestaurantSubTable]);

    UPDATE [dbo].[RestaurantTable] SET [TotalSubtables] = NULL
    WHERE [TotalSubtables] IS NOT NULL AND [TotalSubtables] > 0
      AND ID NOT IN (SELECT DISTINCT ParentTableId FROM [dbo].[RestaurantSubTable]);

    PRINT 'Subtable data migration completed';
  END
END
''';
  }

  List<Map<String, dynamic>> _normalizeMigrations(List<dynamic> migrations) {
    final normalized = <Map<String, dynamic>>[];

    for (final migration in migrations) {
      if (migration is! Map) {
        continue;
      }

      final map = Map<String, dynamic>.from(migration);
      final version = _parseMigrationVersion(map['version']);
      final description = map['description']?.toString() ?? '';
      final sql = _normalizeLegacyMigrationSql(
        version,
        map['sql']?.toString() ?? '',
      );

      if (version <= 0 || sql.trim().isEmpty) {
        continue;
      }

      normalized.add({
        'version': version,
        'description': description,
        'sql': sql,
      });
    }

    normalized.sort(
      (a, b) => (a['version'] as int).compareTo(b['version'] as int),
    );
    return normalized;
  }

  DateTime? _parseDateTime(dynamic value) {
    if (value is DateTime) {
      return value;
    }

    final raw = value?.toString();
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }

    return DateTime.tryParse(raw);
  }

  String _migrationSqlHash(String sql) {
    return sha256.convert(utf8.encode(sql)).toString();
  }

  Future<void> _ensureSchemaVersionTable(DatabaseProvider db) async {
    await db.execute('''
IF NOT EXISTS (
  SELECT 1 FROM INFORMATION_SCHEMA.TABLES
  WHERE TABLE_NAME = '__SchemaVersion'
)
BEGIN
  CREATE TABLE [dbo].[__SchemaVersion] (
    [Version] [int] NOT NULL PRIMARY KEY,
    [Description] [nvarchar](500) NOT NULL,
    [AppliedOn] [datetime2] NOT NULL DEFAULT GETDATE()
  );
END
''');
  }

  Future<(int, int, int)> _applyMigrationsToDatabase(
    DatabaseProvider db,
    List<Map<String, dynamic>> migrations, {
    void Function(Map<String, dynamic>)? onApplied,
    void Function(Map<String, dynamic>, Object error)? onError,
  }) async {
    if (migrations.isEmpty) {
      return (0, 0, 0);
    }

    await _ensureSchemaVersionTable(db);

    final appliedRows = await db.rawQuery(
      'SELECT [Version] FROM [dbo].[__SchemaVersion]',
    );
    final appliedVersions = appliedRows
        .map((row) => _parseMigrationVersion(row['Version']))
        .where((version) => version > 0)
        .toSet();

    var applied = 0;
    var skipped = 0;
    var failed = 0;

    for (final migration in migrations) {
      final version = migration['version'] as int;
      final description = migration['description'] as String? ?? '';
      final sql = migration['sql'] as String? ?? '';

      if (appliedVersions.contains(version)) {
        skipped++;
        continue;
      }

      try {
        final batches = sql.split(RegExp(r'^\s*GO\s*$', multiLine: true));
        for (final batch in batches) {
          final trimmed = batch.trim();
          if (trimmed.isEmpty) {
            continue;
          }
          await db.execute(trimmed);
        }

        await db.execute(
          'INSERT INTO [dbo].[__SchemaVersion] ([Version], [Description], [AppliedOn]) '
          'VALUES (?, ?, GETDATE())',
          [version, description],
        );

        appliedVersions.add(version);
        applied++;
        onApplied?.call(migration);
      } catch (e) {
        failed++;
        onError?.call(migration, e);
      }
    }

    return (applied, skipped, failed);
  }

  Future<void> _persistKnownMigrations(
    String clientId,
    List<Map<String, dynamic>> migrations,
  ) async {
    if (migrations.isEmpty) {
      return;
    }

    for (final migration in migrations) {
      final version = migration['version'] as int;
      final description = migration['description'] as String? ?? '';
      final sql = migration['sql'] as String? ?? '';
      final sqlHash = _migrationSqlHash(sql);

      final existing = await _centralDb.query(
        'KnownClientMigrations',
        where: 'ClientId = ? AND [Version] = ?',
        whereArgs: [clientId, version],
      );

      if (existing.isEmpty) {
        await _centralDb.insert('KnownClientMigrations', {
          'ClientId': clientId,
          'Version': version,
          'Description': description,
          'Sql': sql,
          'SqlHash': sqlHash,
        });
        continue;
      }

      final current = existing.first;
      final currentHash = current['SqlHash']?.toString() ?? '';
      final currentDescription = current['Description']?.toString() ?? '';
      if (currentHash == sqlHash && currentDescription == description) {
        continue;
      }

      await _centralDb.update(
        'KnownClientMigrations',
        {
          'Description': description,
          'Sql': sql,
          'SqlHash': sqlHash,
          'UpdatedAt': DateTime.now().toIso8601String(),
        },
        where: 'ClientId = ? AND [Version] = ?',
        whereArgs: [clientId, version],
      );
    }
  }

  Future<List<Map<String, dynamic>>> _getKnownMigrationsForClient(
    String clientId,
  ) async {
    final rows = await _centralDb.rawQuery(
      'SELECT [Version], [Description], [Sql] '
      'FROM [dbo].[KnownClientMigrations] '
      'WHERE [ClientId] = ? '
      'ORDER BY [Version] ASC',
      [clientId],
    );

    return rows
        .map((row) {
          final version = _parseMigrationVersion(row['Version']);
          return {
            'version': version,
            'description': row['Description']?.toString() ?? '',
            'sql': _normalizeLegacyMigrationSql(
              version,
              row['Sql']?.toString() ?? '',
            ),
          };
        })
        .where(
          (migration) =>
              (migration['version'] as int) > 0 &&
              (migration['sql'] as String).trim().isNotEmpty,
        )
        .toList(growable: false);
  }

  Future<void> _applyCachedMigrationsOnStartup(
    List<CentralClient> clients,
  ) async {
    for (final client in clients) {
      final migrations = await _getKnownMigrationsForClient(client.clientId);
      if (migrations.isEmpty) {
        continue;
      }

      print(
        '[CentralServerManager] Replaying ${migrations.length} cached migration(s) '
        'for client "${client.clientId}" on startup',
      );
      await _applyKnownMigrationsToManagedDatabases(client, migrations);
    }
  }

  Future<void> _applyKnownMigrationsToManagedDatabases(
    CentralClient client,
    List<Map<String, dynamic>> migrations, {
    String? excludeStoreKey,
  }) async {
    if (migrations.isEmpty) {
      return;
    }

    await _dbManager.ensureMasterDatabase(client.clientId, client.port);

    final masterDb = await _dbManager.getMasterProvider(
      client.clientId,
      client.port,
    );
    final masterResult = await _applyMigrationsToDatabase(masterDb, migrations);
    if (masterResult.$1 > 0 || masterResult.$3 > 0) {
      print(
        '[CentralServerManager] Master DB migration replay for "${client.clientId}": '
        '${masterResult.$1} applied, ${masterResult.$2} skipped, ${masterResult.$3} failed',
      );
    }
    await SalesPerDayBackfillService(masterDb).backfillAllIfEmpty();

    final storeKeys = await _dbManager.getStoreKeysForClient(
      client.clientId,
      client.port,
    );

    for (final storeKey in storeKeys) {
      if (excludeStoreKey != null && storeKey == excludeStoreKey) {
        continue;
      }

      try {
        final storeDb = await _dbManager.getClientProvider(
          client.clientId,
          client.port,
          storeId: storeKey,
        );
        final storeResult = await _applyMigrationsToDatabase(
          storeDb,
          migrations,
        );
        if (storeResult.$1 > 0 || storeResult.$3 > 0) {
          print(
            '[CentralServerManager] Store DB migration replay for '
            '"${client.clientId}" / "$storeKey": '
            '${storeResult.$1} applied, ${storeResult.$2} skipped, ${storeResult.$3} failed',
          );
        }
        await SalesPerDayBackfillService(storeDb).backfillAllIfEmpty();
      } catch (e) {
        print(
          '[CentralServerManager] Failed replaying migrations for '
          '"${client.clientId}" / "$storeKey": $e',
        );
      }
    }
  }

  /// Applies migrations to the master DB.
  /// Ensures the master DB schema stays in sync with per-store DBs.
  Future<void> _applyMigrationsToMasterDb(
    CentralClient client,
    List<dynamic> migrations,
  ) async {
    final normalized = _normalizeMigrations(migrations);
    if (normalized.isEmpty) return;

    try {
      final masterDb = await _dbManager.getMasterProvider(
        client.clientId,
        client.port,
      );

      final result = await _applyMigrationsToDatabase(
        masterDb,
        normalized,
        onError: (migration, error) {
          print(
            '[CentralServerManager] Master DB migration v${migration['version']} FAILED: $error',
          );
        },
      );

      if (result.$1 > 0 || result.$3 > 0) {
        print(
          '[CentralServerManager] Master DB migrations applied: ${result.$1}, '
          'skipped: ${result.$2}, failed: ${result.$3}',
        );
      }
    } catch (e) {
      print('[CentralServerManager] Master DB migration error: $e');
    }
  }

  /// Validates client credentials by checking ConnectionApiKeys.
  Future<bool> validateClient(String clientId, String apiKeyValue) async {
    final client = await _clientRepo.getByClientId(clientId);
    if (client == null || !client.isActive) return false;
    final keys = await _connectionApiKeyRepo.getByClientId(clientId);
    return keys.any((k) => k.isActive && k.apiKey == apiKeyValue);
  }

  // ==================== Connection API Key Management ====================

  /// Gets all connection API keys for a client.
  Future<List<ConnectionApiKey>> getConnectionApiKeys(String clientId) =>
      _connectionApiKeyRepo.getByClientId(clientId);

  /// Creates a new connection API key for a client (auto-generates key value).
  /// Throws if a key with the same TERMId and STOREId already exists.
  Future<ConnectionApiKey> createConnectionApiKey({
    required String clientId,
    required String keyType,
    required String termId,
    String storeId = '',
  }) async {
    final existing = await _connectionApiKeyRepo.getByTermIdAndStoreId(
      clientId,
      termId,
      storeId,
    );
    if (existing != null) {
      throw Exception(
        'A connection key with TERMId "$termId" and STOREId "$storeId" already exists.',
      );
    }
    final keyValue =
        _generateRestApiKey(); // reuse same generator for key string
    final key = ConnectionApiKey(
      clientId: clientId,
      apiKey: keyValue,
      keyType: keyType,
      termId: termId,
      storeId: storeId,
    );
    final id = await _connectionApiKeyRepo.create(key);
    key.id = id;
    return key;
  }

  /// Deletes the connection API key for a client.
  Future<void> deleteConnectionApiKey(int id) =>
      _connectionApiKeyRepo.delete(id);

  /// The list of resources exposed by the REST API.
  /// Used to build the permission matrix in the UI.
  static const List<String> availableResources = [
    'Sales',
    'Invoices',
    'Articles',
    'ArticleCategories',
    'TaxTypes',
    'TaxCategories',
    'Clients',
    'Companies',
    'PaymentMethods',
    'PaymentResult',
    'RefundResult',
  ];

  /// Child tables that are automatically included when querying Invoices.
  static const List<String> invoiceChildTables = [
    'InvoiceItems',
    'InvoiceItemModifiers',
    'InvoiceTaxes',
    'InvoicePayments',
    'InvoiceRelations',
  ];

  /// The HTTP methods that can be granted per resource.
  static const List<String> availableMethods = ['GET', 'POST', 'PUT', 'DELETE'];

  /// Returns the REST API key repository for direct use (e.g. by sync servers).
  RestApiKeyRepository get restApiKeyRepo => _restApiKeyRepo;

  /// Returns all REST API keys.
  Future<List<RestApiKey>> getRestApiKeys() => _restApiKeyRepo.getAll();

  /// Returns all REST API keys for a specific client.
  Future<List<RestApiKey>> getRestApiKeysForClient(String clientId) =>
      _restApiKeyRepo.getByClientId(clientId);

  /// Returns a single REST API key by ID.
  Future<RestApiKey?> getRestApiKey(int id) => _restApiKeyRepo.getById(id);

  /// Creates a new REST API key with a generated key string, linked to a client.
  Future<RestApiKey> createRestApiKey({
    required String clientId,
    required String description,
    required Map<String, Set<String>> permissions,
  }) async {
    final key = _generateRestApiKey();
    final apiKey = RestApiKey(
      key: key,
      clientId: clientId,
      description: description,
      permissions: permissions,
    );
    await _restApiKeyRepo.create(apiKey);
    return apiKey;
  }

  /// Updates an existing REST API key.
  Future<void> updateRestApiKey(RestApiKey apiKey) =>
      _restApiKeyRepo.update(apiKey);

  /// Deletes a REST API key.
  Future<void> deleteRestApiKey(int id) => _restApiKeyRepo.delete(id);

  /// Generates a secure REST API key string.
  String _generateRestApiKey() {
    final uuid = const Uuid().v4();
    final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
    final raw = 'rest-$uuid-$timestamp';
    final hash = sha256.convert(utf8.encode(raw)).toString();
    return 'RK-${hash.substring(0, 32).toUpperCase()}';
  }

  /// Generates a secure API key for a client
  String _generateApiKey(String clientId) {
    final uuid = const Uuid().v4();
    final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
    final raw = '$clientId-$uuid-$timestamp';
    final hash = sha256.convert(utf8.encode(raw)).toString();
    // Return a readable format: prefix + hash truncated
    return 'CK-${hash.substring(0, 32).toUpperCase()}';
  }

  /// Stops all sync servers and cleans up
  Future<void> dispose() async {
    _downstreamOutboxRetryTimer?.cancel();
    _downstreamOutboxRetryTimer = null;
    await _relayServer.stop();
    for (final server in _syncServers.values) {
      await server.dispose();
    }
    _syncServers.clear();
    _snapshotCommitters.clear();
    _liveCaptureStores.clear();
    await _dbManager.dispose();
  }

  // ==================== Database migration sync ====================

  /// Handles migration_sync from a TPV device.
  /// The TPV sends all its known MSSQL migrations. Central checks which ones
  /// are already applied in the client's database and applies the missing ones.
  Future<void> _handleMigrationSync(
    CentralClient client,
    ClientSyncServer syncServer,
    Map<String, dynamic> data,
  ) async {
    final connectionId = data['_connectionId'] as String;
    final deviceId = data['_deviceId'] as String? ?? 'unknown';
    final migrations = _normalizeMigrations(
      data['migrations'] as List<dynamic>? ?? const [],
    );
    final requestedStoreId =
        data['storeId'] as String? ?? data['sourceSTOREId'] as String?;
    final isControlDevice = syncServer.isControlDevice(deviceId);
    final sourceStoreId = isControlDevice
        ? (requestedStoreId ?? syncServer.getDeviceStoreId(deviceId))
        : requestedStoreId;
    final dbKey = isControlDevice ? deviceId : (sourceStoreId ?? deviceId);

    if (migrations.isEmpty) {
      print(
        '[CentralServerManager] Migration sync from "$deviceId" store "$dbKey" — no migrations to process',
      );
      return;
    }

    print(
      '[CentralServerManager] Migration sync from "$deviceId" store "$dbKey" — ${migrations.length} migrations received',
    );

    try {
      if (isControlDevice) {
        await _ensureReplicaDatabaseExists(client, deviceId);
      }

      await _persistKnownMigrations(client.clientId, migrations);

      // Get the per-store database
      final clientDb = await _dbManager.getClientProvider(
        client.clientId,
        client.port,
        storeId: dbKey,
      );

      final result = await _applyMigrationsToDatabase(
        clientDb,
        migrations,
        onApplied: (migration) {
          print(
            '[CentralServerManager] Applied migration v${migration['version']}: '
            '${migration['description']} (client "${client.clientId}")',
          );
          syncServer.sendToDevice(connectionId, {
            'type': 'migration_applied',
            'version': migration['version'],
            'description': migration['description'],
          });
        },
        onError: (migration, error) {
          print(
            '[CentralServerManager] Migration v${migration['version']} FAILED '
            'for "${client.clientId}": $error',
          );
          syncServer.sendToDevice(connectionId, {
            'type': 'migration_error',
            'version': migration['version'],
            'description': migration['description'],
            'error': error.toString(),
          });
        },
      );

      // Send summary
      syncServer.sendToDevice(connectionId, {
        'type': 'migration_sync_complete',
        'applied': result.$1,
        'skipped': result.$2,
        'total': migrations.length,
        'failed': result.$3,
      });

      print(
        '[CentralServerManager] Migration sync complete for "${client.clientId}" — '
        'applied: ${result.$1}, already present: ${result.$2}, failed: ${result.$3}',
      );

      await SalesPerDayBackfillService(clientDb).backfillAllIfEmpty();

      // Apply the same migration catalogue to every other managed replica so
      // offline stores and the master DB converge as soon as one store reports
      // a new migration set.
      await _applyKnownMigrationsToManagedDatabases(
        client,
        migrations,
        excludeStoreKey: dbKey,
      );
    } catch (e) {
      print(
        '[CentralServerManager] Migration sync error for "${client.clientId}": $e',
      );
      syncServer.sendToDevice(connectionId, {
        'type': 'migration_error',
        'version': -1,
        'error': 'Migration sync failed: $e',
      });
    }
  }
}
