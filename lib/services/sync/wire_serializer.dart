import 'dart:convert';
import 'dart:typed_data';

import 'package:fixnum/fixnum.dart';

import '../../models/proto/sync_messages.pb.dart';

/// Wire protocol version constants.
abstract class WireProtocol {
  /// JSON-only (legacy, pre-protobuf).
  static const int v1Json = 1;

  /// Protobuf binary with gzip compression.
  static const int v2Protobuf = 2;

  /// Current version advertised during handshake.
  static const int current = v2Protobuf;
}

/// Bidirectional converter between [Map<String, dynamic>] (JSON world) and
/// protobuf wire bytes.
///
/// This lives at the wire boundary: the rest of the application continues to
/// work with Maps; only the final send/receive path touches protobuf bytes.
class WireSerializer {
  const WireSerializer._();

  // ---------------------------------------------------------------------------
  // Encode: Map → bytes (protobuf)
  // ---------------------------------------------------------------------------

  /// Convert a JSON-style message map to protobuf wire bytes.
  static Uint8List encode(Map<String, dynamic> message) {
    final envelope = _mapToEnvelope(message);
    return Uint8List.fromList(envelope.writeToBuffer());
  }

  // ---------------------------------------------------------------------------
  // Decode: bytes (protobuf) → Map
  // ---------------------------------------------------------------------------

  /// Convert protobuf wire bytes back to a JSON-style message map.
  static Map<String, dynamic> decode(Uint8List data) {
    final envelope = SyncEnvelope.fromBuffer(data);
    return _envelopeToMap(envelope);
  }

  // ---------------------------------------------------------------------------
  // Map → SyncEnvelope
  // ---------------------------------------------------------------------------

  static SyncEnvelope _mapToEnvelope(Map<String, dynamic> message) {
    final envelope = SyncEnvelope()
      ..protocolVersion = WireProtocol.current
      ..type = (message['type'] as String?) ?? ''
      ..sourceTermId = (message['sourceTERMId'] ??
          message['sourceTermId'] ??
          message['fromTermId'] ??
          '') as String
      ..sourceStoreId = (message['sourceSTOREId'] ??
          message['sourceStoreId'] ??
          '') as String;

    if (message['messageId'] != null) {
      envelope.messageId = message['messageId'] as String;
    }
    if (message['timestamp'] != null) {
      try {
        final ts = DateTime.parse(message['timestamp'] as String);
        envelope.timestampMs = Int64(ts.millisecondsSinceEpoch);
      } catch (_) {}
    }

    final type = message['type'] as String? ?? '';
    switch (type) {
      case 'ping':
        envelope.ping = Ping();
        break;
      case 'pong':
        envelope.pong = Pong();
        break;
      case 'Heartbeat':
        envelope.heartbeat = Heartbeat();
        break;
      case 'HeartbeatAck':
        envelope.heartbeatAck = HeartbeatAck();
        break;

      case 'data_sync':
        if (_dataSyncRequiresGenericEnvelope(message)) {
          envelope.systemEvent = SystemEvent()
            ..eventType = type
            ..data = _mapToGenericRecord(message);
        } else {
          envelope.dataSync = _buildDataSync(message);
        }
        break;
      case 'data_sync_ack':
        envelope.dataSyncAck = _buildDataSyncAck(message);
        break;

      case 'table_state_changed':
        // The typed payload cannot carry child JSON or snapshot ordering fields.
        envelope.systemEvent = SystemEvent()
          ..eventType = type
          ..data = _mapToGenericRecord(message);
        break;
      case 'lock_table':
        envelope.lockTable = _buildLockTable(message);
        break;
      case 'unlock_table':
        envelope.unlockTable = _buildUnlockTable(message);
        break;

      case 'order_change':
        envelope.orderChange = _buildOrderChange(message);
        break;
      case 'sale_created':
        envelope.saleCreated = _buildSaleCreated(message);
        break;
      case 'article_changed':
        envelope.articleChanged = _buildArticleChanged(message);
        break;

      case 'initial_sync_upload':
        envelope.initialSyncUpload = _buildInitialSyncUpload(message);
        break;
      case 'request_initial_sync':
        envelope.requestInitialSync = RequestInitialSync()
          ..requestId = (message['requestId'] ?? '') as String
          ..sourceTermId = (message['sourceTERMId'] ?? '') as String;
        break;
      case 'request_changes':
        envelope.requestChanges = RequestChanges()
          ..requestId = (message['requestId'] ?? '') as String
          ..since = (message['since'] ?? '') as String
          ..sourceTermId = (message['sourceTERMId'] ?? '') as String;
        break;

      case 'restore_request':
        envelope.systemEvent = SystemEvent()
          ..eventType = type
          ..data = _mapToGenericRecord(message);
        break;
      case 'restore_data':
        // Preserve request-scoped retry metadata via the generic SystemEvent
        // envelope because the generated RestoreData protobuf schema does not
        // carry requestId.
        envelope.systemEvent = SystemEvent()
          ..eventType = type
          ..data = _mapToGenericRecord(message);
        break;
      case 'restore_complete':
        envelope.restoreComplete = _buildRestoreComplete(message);
        break;

      case 'consistency_request':
        envelope.consistencyRequest = _buildConsistencyRequest(message);
        break;
      case 'migration_sync':
        envelope.migrationSync = _buildMigrationSync(message);
        break;

      case 'kds_status_change':
        envelope.kdsStatusChange = _buildKdsStatusChange(message);
        break;

      case 'layout_changed':
        envelope.layoutChanged = _buildLayoutChanged(message);
        break;
      case 'dining_area_changed':
        envelope.diningAreaChanged = _buildDiningAreaChanged(message);
        break;

      case 'print_kitchen_ticket':
        envelope.printKitchenTicket = _buildPrintKitchenTicket(message);
        break;
      case 'reprint_invoice':
        envelope.reprintInvoice = ReprintInvoice()
          ..invoiceNumber = (message['invoiceNumber'] ?? '') as String
          ..sourceTermId = (message['sourceTERMId'] ??
              message['sourceTermId'] ??
              '') as String;
        break;
      case 'print_proforma':
        envelope.printProforma = PrintProforma()
          ..tableId = _toInt(message['tableId'])
          ..sourceTermId = (message['sourceTermId'] ?? '') as String;
        break;

      case 'request_invoice_number':
        envelope.requestInvoiceNumber = RequestInvoiceNumber()
          ..requestId = (message['requestId'] ?? '') as String
          ..invoiceType = (message['invoiceType'] ?? '') as String
          ..series = (message['series'] ?? '') as String
          ..requestingTermId = (message['requestingTermId'] ?? '') as String;
        break;

      case 'request_all_table_states':
        envelope.requestAllTableStates = RequestAllTableStates()
          ..requestId = (message['requestId'] ?? '') as String
          ..requestingTermId = (message['requestingTermId'] ?? '') as String;
        break;

      case 'request_all_layouts':
        envelope.requestAllLayouts = RequestAllLayouts()
          ..requestId = (message['requestId'] ?? '') as String
          ..requestingTermId = (message['requestingTermId'] ?? '') as String;
        break;
      case 'request_all_tables':
        envelope.requestAllTables = RequestAllTables()
          ..requestId = (message['requestId'] ?? '') as String
          ..requestingTermId = (message['requestingTermId'] ?? '') as String;
        break;
      case 'request_all_dining_areas':
        envelope.requestAllDiningAreas = RequestAllDiningAreas()
          ..requestId = (message['requestId'] ?? '') as String
          ..requestingTermId = (message['requestingTermId'] ?? '') as String;
        break;

      case 'SystemEvent':
        envelope.systemEvent = SystemEvent()
          ..eventType = (message['eventType'] ?? '') as String
          ..data = _mapToGenericRecord(
              message['data'] as Map<String, dynamic>? ?? {});
        break;

      default:
        // Unknown type — store as SystemEvent with full JSON in data
        envelope.systemEvent = SystemEvent()
          ..eventType = type
          ..data = _mapToGenericRecord(message);
        break;
    }

    return envelope;
  }

  // ---------------------------------------------------------------------------
  // SyncEnvelope → Map
  // ---------------------------------------------------------------------------

  static Map<String, dynamic> _envelopeToMap(SyncEnvelope envelope) {
    final base = <String, dynamic>{
      'type': envelope.type,
      if (envelope.messageId.isNotEmpty) 'messageId': envelope.messageId,
      if (envelope.sourceTermId.isNotEmpty)
        'sourceTERMId': envelope.sourceTermId,
      if (envelope.sourceStoreId.isNotEmpty)
        'sourceSTOREId': envelope.sourceStoreId,
      if (envelope.timestampMs != Int64.ZERO)
        'timestamp': DateTime.fromMillisecondsSinceEpoch(
          envelope.timestampMs.toInt(),
        ).toIso8601String(),
    };

    switch (envelope.whichPayload()) {
      case SyncEnvelope_Payload.ping:
      case SyncEnvelope_Payload.pong:
      case SyncEnvelope_Payload.heartbeat:
      case SyncEnvelope_Payload.heartbeatAck:
        break;

      case SyncEnvelope_Payload.dataSync:
        final ds = envelope.dataSync;
        base['requestId'] = ds.requestId;
        base['tableName'] = ds.tableName;
        base['sourceTERMId'] = ds.sourceTermId;
        base['sourceSTOREId'] = ds.sourceStoreId;
        base['changes'] = ds.changes
            .map((c) => <String, dynamic>{
                  'changeLogId': c.changeLogId,
                  'recordId': c.recordId,
                  'changeType': c.changeType,
                  'changeData': c.changeData,
                })
            .toList();
        break;

      case SyncEnvelope_Payload.dataSyncAck:
        final a = envelope.dataSyncAck;
        base['requestId'] = a.requestId;
        base['tableName'] = a.tableName;
        base['acknowledgedChangeLogIds'] = a.acknowledgedChangeLogIds;
        base['success'] = a.success;
        if (a.error.isNotEmpty) base['error'] = a.error;
        break;

      case SyncEnvelope_Payload.tableStateChanged:
        final t = envelope.tableStateChanged;
        base['tableId'] = t.tableId;
        base['tableState'] = _stringMapToTyped(t.tableState);
        base['fromTermId'] = t.fromTermId;
        break;

      case SyncEnvelope_Payload.lockTable:
        base['tableId'] = envelope.lockTable.tableId;
        base['termId'] = envelope.lockTable.termId;
        break;

      case SyncEnvelope_Payload.unlockTable:
        base['tableId'] = envelope.unlockTable.tableId;
        base['termId'] = envelope.unlockTable.termId;
        break;

      case SyncEnvelope_Payload.orderChange:
        final o = envelope.orderChange;
        base['tableNumber'] = o.tableNumber;
        base['action'] = o.action;
        if (o.hasArticleData())
          base['articleData'] = _genericRecordToMap(o.articleData);
        if (o.articles.isNotEmpty)
          base['articles'] = o.articles.map(_genericRecordToMap).toList();
        base['articleIndex'] = o.articleIndex;
        if (o.subtableId != 0) base['subtableId'] = o.subtableId;
        if (o.subtableNumber != 0) base['subtableNumber'] = o.subtableNumber;
        if (o.parentTableId != 0) base['parentTableId'] = o.parentTableId;
        base['sourceTermId'] = o.sourceTermId;
        break;

      case SyncEnvelope_Payload.saleCreated:
        final s = envelope.saleCreated;
        base['sales'] = s.sales.map(_genericRecordToMap).toList();
        base['invoiceId'] = s.invoiceId;
        base['invoiceNumber'] = s.invoiceNumber;
        base['sourceTERMId'] = s.sourceTermId;
        base['sourceSTOREId'] = s.sourceStoreId;
        if (s.printReceipt) base['printReceipt'] = true;
        base['invoiceRecords'] =
            s.invoiceRecords.map(_genericRecordToMap).toList();
        base['invoiceItems'] = s.invoiceItems.map(_genericRecordToMap).toList();
        base['invoiceItemModifiers'] =
            s.invoiceItemModifiers.map(_genericRecordToMap).toList();
        base['invoiceTaxes'] = s.invoiceTaxes.map(_genericRecordToMap).toList();
        base['invoicePayments'] =
            s.invoicePayments.map(_genericRecordToMap).toList();
        base['invoiceRelations'] =
            s.invoiceRelations.map(_genericRecordToMap).toList();
        base['paymentResults'] =
            s.paymentResults.map(_genericRecordToMap).toList();
        base['paymentRequests'] =
            s.paymentRequests.map(_genericRecordToMap).toList();
        base['refundRequests'] =
            s.refundRequests.map(_genericRecordToMap).toList();
        base['refundResults'] =
            s.refundResults.map(_genericRecordToMap).toList();
        break;

      case SyncEnvelope_Payload.articleChanged:
        final a = envelope.articleChanged;
        base['changeType'] = a.changeType;
        base['articleId'] = a.articleId;
        base['productItemId'] = a.productItemId;
        base['salePrice'] = a.salePrice;
        if (a.hasArticleData())
          base['articleData'] = _genericRecordToMap(a.articleData);
        base['attribute'] = a.attribute;
        base['value'] = a.value;
        base['sourceTERMId'] = a.sourceTermId;
        base['fromTermId'] = a.sourceTermId;
        break;

      case SyncEnvelope_Payload.initialSyncUpload:
        final u = envelope.initialSyncUpload;
        base['tableName'] = u.tableName;
        base['records'] = u.records.map(_genericRecordToMap).toList();
        base['batchNumber'] = u.batchNumber;
        base['totalBatches'] = u.totalBatches;
        base['sourceTERMId'] = u.sourceTermId;
        break;

      case SyncEnvelope_Payload.requestInitialSync:
        base['requestId'] = envelope.requestInitialSync.requestId;
        base['sourceTERMId'] = envelope.requestInitialSync.sourceTermId;
        break;

      case SyncEnvelope_Payload.requestChanges:
        base['requestId'] = envelope.requestChanges.requestId;
        base['since'] = envelope.requestChanges.since;
        base['sourceTERMId'] = envelope.requestChanges.sourceTermId;
        break;

      case SyncEnvelope_Payload.restoreRequest:
        final r = envelope.restoreRequest;
        base['requestId'] = r.requestId;
        base['tables'] = r.tables;
        base['rebuildMirror'] = r.rebuildMirror;
        base['termId'] = r.termId;
        base['storeId'] = r.storeId;
        break;

      case SyncEnvelope_Payload.restoreData:
        final r = envelope.restoreData;
        base['tableName'] = r.tableName;
        base['records'] = r.records.map(_genericRecordToMap).toList();
        base['batchNumber'] = r.batchNumber;
        base['totalBatches'] = r.totalBatches;
        break;

      case SyncEnvelope_Payload.restoreComplete:
        final r = envelope.restoreComplete;
        base['requestId'] = r.requestId;
        base['totalTables'] = r.totalTables;
        base['totalRecords'] = r.totalRecords;
        break;

      case SyncEnvelope_Payload.consistencyRequest:
        final c = envelope.consistencyRequest;
        base['requestId'] = c.requestId;
        base['tables'] = c.tables;
        base['sourceTERMId'] = c.sourceTermId;
        base['sourceSTOREId'] = c.sourceStoreId;
        base['checksums'] = Map<String, Map<String, dynamic>>.fromEntries(
          c.checksums.entries.map((e) => MapEntry(e.key, {
                'rowCount': e.value.count,
                'checksum': int.tryParse(e.value.checksum) ?? 0,
                'maxId': e.value.maxId,
              })),
        );
        break;

      case SyncEnvelope_Payload.consistencyResponse:
        final c = envelope.consistencyResponse;
        base['requestId'] = c.requestId;
        base['mismatchedTables'] = c.mismatchedTables;
        base['serverChecksums'] = Map<String, Map<String, dynamic>>.fromEntries(
          c.serverChecksums.entries.map((e) => MapEntry(e.key, {
                'count': e.value.count,
                'checksum': e.value.checksum,
                'maxId': e.value.maxId,
              })),
        );
        break;

      case SyncEnvelope_Payload.migrationSync:
        final m = envelope.migrationSync;
        base['termId'] = m.termId;
        base['storeId'] = m.storeId;
        base['migrations'] = m.migrations
            .map((e) => <String, dynamic>{
                  'version': e.version,
                  'description': e.description,
                  'sql': e.sql,
                })
            .toList();
        break;

      case SyncEnvelope_Payload.kdsStatusChange:
        final k = envelope.kdsStatusChange;
        base['tableId'] = k.tableId;
        base['articleIds'] = k.articleIds;
        base['newStatusId'] = k.newStatusId;
        base['sourceTermId'] = k.sourceTermId;
        if (k.menuPlateUpdates.isNotEmpty) {
          base['menuPlateUpdates'] = k.menuPlateUpdates
              .map((encoded) {
                try {
                  final decoded = jsonDecode(encoded);
                  return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
                } catch (_) {
                  return null;
                }
              })
              .whereType<Map<String, dynamic>>()
              .toList();
        }
        break;

      case SyncEnvelope_Payload.layoutChanged:
        final l = envelope.layoutChanged;
        base['layoutId'] = l.layoutId;
        if (l.hasLayout()) base['layout'] = _genericRecordToMap(l.layout);
        base['action'] = l.action;
        base['fromTermId'] = l.fromTermId;
        if (l.newTables.isNotEmpty)
          base['newTables'] = l.newTables.map(_genericRecordToMap).toList();
        if (l.deletedTableIds.isNotEmpty)
          base['deletedTableIds'] = l.deletedTableIds;
        break;

      case SyncEnvelope_Payload.diningAreaChanged:
        final d = envelope.diningAreaChanged;
        base['areaId'] = d.areaId;
        if (d.hasArea()) base['area'] = _genericRecordToMap(d.area);
        base['action'] = d.action;
        base['fromTermId'] = d.fromTermId;
        break;

      case SyncEnvelope_Payload.requestAllLayouts:
        base['requestId'] = envelope.requestAllLayouts.requestId;
        base['requestingTermId'] = envelope.requestAllLayouts.requestingTermId;
        break;

      case SyncEnvelope_Payload.layoutsResponse:
        base['requestId'] = envelope.layoutsResponse.requestId;
        base['layouts'] =
            envelope.layoutsResponse.layouts.map(_genericRecordToMap).toList();
        break;

      case SyncEnvelope_Payload.requestAllTables:
        base['requestId'] = envelope.requestAllTables.requestId;
        base['requestingTermId'] = envelope.requestAllTables.requestingTermId;
        break;

      case SyncEnvelope_Payload.tablesResponse:
        base['requestId'] = envelope.tablesResponse.requestId;
        base['tables'] =
            envelope.tablesResponse.tables.map(_genericRecordToMap).toList();
        break;

      case SyncEnvelope_Payload.requestAllDiningAreas:
        base['requestId'] = envelope.requestAllDiningAreas.requestId;
        base['requestingTermId'] =
            envelope.requestAllDiningAreas.requestingTermId;
        break;

      case SyncEnvelope_Payload.diningAreasResponse:
        base['requestId'] = envelope.diningAreasResponse.requestId;
        base['dining_areas'] = envelope.diningAreasResponse.diningAreas
            .map(_genericRecordToMap)
            .toList();
        break;

      case SyncEnvelope_Payload.printKitchenTicket:
        final p = envelope.printKitchenTicket;
        base['tableNumber'] = p.tableNumber;
        base['tableName'] = p.tableName;
        base['operatorName'] = p.operatorName;
        base['parentTableId'] = p.parentTableId;
        base['subtableNumber'] = p.subtableNumber;
        base['articles'] = p.articles.map(_genericRecordToMap).toList();
        base['isCancellation'] = p.isCancellation;
        base['sourceTermId'] = p.sourceTermId;
        break;

      case SyncEnvelope_Payload.reprintInvoice:
        base['invoiceNumber'] = envelope.reprintInvoice.invoiceNumber;
        base['sourceTERMId'] = envelope.reprintInvoice.sourceTermId;
        break;

      case SyncEnvelope_Payload.printProforma:
        base['tableId'] = envelope.printProforma.tableId;
        base['sourceTermId'] = envelope.printProforma.sourceTermId;
        break;

      case SyncEnvelope_Payload.requestInvoiceNumber:
        final r = envelope.requestInvoiceNumber;
        base['requestId'] = r.requestId;
        base['invoiceType'] = r.invoiceType;
        base['series'] = r.series;
        base['requestingTermId'] = r.requestingTermId;
        break;

      case SyncEnvelope_Payload.invoiceNumberResponse:
        base['requestId'] = envelope.invoiceNumberResponse.requestId;
        base['invoiceNumber'] = envelope.invoiceNumberResponse.invoiceNumber;
        base['nextNumber'] = envelope.invoiceNumberResponse.nextNumber;
        break;

      case SyncEnvelope_Payload.requestAllTableStates:
        base['requestId'] = envelope.requestAllTableStates.requestId;
        base['requestingTermId'] =
            envelope.requestAllTableStates.requestingTermId;
        break;

      case SyncEnvelope_Payload.tableStatesResponse:
        base['requestId'] = envelope.tableStatesResponse.requestId;
        base['tableStates'] = envelope.tableStatesResponse.tableStates
            .map(_genericRecordToMap)
            .toList();
        if (envelope.tableStatesResponse.subtables.isNotEmpty) {
          base['subtables'] = envelope.tableStatesResponse.subtables
              .map(_genericRecordToMap)
              .toList();
        }
        break;

      case SyncEnvelope_Payload.paymentStateChanged:
        final p = envelope.paymentStateChanged;
        base['tableNumber'] = p.tableNumber;
        if (p.hasPaymentState())
          base['paymentState'] = _genericRecordToMap(p.paymentState);
        base['sourceTermId'] = p.sourceTermId;
        break;

      case SyncEnvelope_Payload.systemEvent:
        base['type'] = 'SystemEvent';
        base['eventType'] = envelope.systemEvent.eventType;
        final eventData = _genericRecordToMap(envelope.systemEvent.data);
        if (envelope.systemEvent.eventType.startsWith('live_state_capture_') ||
            envelope.systemEvent.eventType == 'live_state_capture_ack') {
          for (final key in const [
            'requestId', 'sourceDatabaseId', 'captureRevision', 'previousRevision',
            'committedRevision', 'recordsJson', 'payloadHash', 'sha256',
            'sourceSTOREId', 'sourceStoreId', 'storeId',
          ]) {
            if (envelope.systemEvent.data.fields.containsKey(key)) {
              eventData[key] = envelope.systemEvent.data.fields[key];
            }
          }
        }
        if (const {
          'table_state_changed',
          'restore_request',
          'restore_read_cut',
          'restore_batch_ack',
        }.contains(envelope.systemEvent.eventType)) {
          // Store/terminal identifiers may be numeric-looking strings.
          for (final key in const [
            'sourceSTOREId',
            'sourceStoreId',
            'storeId',
            'sourceTERMId',
            'sourceTermId',
            'fromTermId',
            'sourceRuntimeId',
            'requestId',
            'termId',
          ]) {
            if (envelope.systemEvent.data.fields.containsKey(key)) {
              eventData[key] = envelope.systemEvent.data.fields[key];
            }
          }
        }
        base['data'] = eventData;
        break;

      case SyncEnvelope_Payload.initialSyncData:
        final d = envelope.initialSyncData;
        base['tableName'] = d.tableName;
        base['records'] = d.records.map(_genericRecordToMap).toList();
        base['batchNumber'] = d.batchNumber;
        base['totalBatches'] = d.totalBatches;
        break;

      case SyncEnvelope_Payload.changesResponse:
        base['requestId'] = envelope.changesResponse.requestId;
        base['changes'] = envelope.changesResponse.changes
            .map((c) => <String, dynamic>{
                  'changeLogId': c.changeLogId,
                  'recordId': c.recordId,
                  'changeType': c.changeType,
                  'changeData': c.changeData,
                })
            .toList();
        break;

      case SyncEnvelope_Payload.notSet:
        break;
    }

    return base;
  }

  // ---------------------------------------------------------------------------
  // Primitive converters
  // ---------------------------------------------------------------------------

  static int _toInt(dynamic v) {
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? 0;
    return 0;
  }

  static GenericRecord _mapToGenericRecord(Map<String, dynamic> map) {
    final record = GenericRecord();
    for (final e in map.entries) {
      final v = e.value;
      if (v == null) continue;
      if (v is Map || v is List) {
        record.fields[e.key] = jsonEncode(v);
      } else {
        record.fields[e.key] = v.toString();
      }
    }
    return record;
  }

  static Map<String, dynamic> _genericRecordToMap(GenericRecord record) {
    final map = <String, dynamic>{};
    for (final e in record.fields.entries) {
      map[e.key] = _tryParsePrimitive(e.value);
    }
    return map;
  }

  static dynamic _tryParsePrimitive(String value) {
    final asInt = int.tryParse(value);
    if (asInt != null) return asInt;

    final asDouble = double.tryParse(value);
    if (asDouble != null && value.contains('.')) return asDouble;

    if (value == 'true') return true;
    if (value == 'false') return false;

    if ((value.startsWith('{') && value.endsWith('}')) ||
        (value.startsWith('[') && value.endsWith(']'))) {
      try {
        return jsonDecode(value);
      } catch (_) {}
    }

    return value;
  }

  static Map<String, dynamic> _stringMapToTyped(Map<String, String> map) {
    return map.map((k, v) => MapEntry(k, _tryParsePrimitive(v)));
  }

  // ---------------------------------------------------------------------------
  // Message builders: Map → specific protobuf message
  // ---------------------------------------------------------------------------

  static DataSync _buildDataSync(Map<String, dynamic> m) {
    return DataSync()
      ..requestId = (m['requestId'] ?? '') as String
      ..tableName = (m['tableName'] ?? '') as String
      ..sourceTermId = (m['sourceTERMId'] ?? '') as String
      ..sourceStoreId = (m['sourceSTOREId'] ?? '') as String
      ..changes.addAll(
        ((m['changes'] as List?) ?? []).map((c) {
          final cm = c as Map<String, dynamic>;
          return ChangeLogEntry()
            ..changeLogId = _toInt(cm['changeLogId'])
            ..recordId = _toInt(cm['recordId'])
            ..changeType = _toInt(cm['changeType'])
            ..changeData = (cm['changeData'] ?? '') as String;
        }),
      );
  }

  static bool _dataSyncRequiresGenericEnvelope(Map<String, dynamic> message) {
    return message.containsKey('referenceFanoutScope') ||
        message.containsKey('targetSTOREIds') ||
        message.containsKey('targetStoreIds');
  }

  static DataSyncAck _buildDataSyncAck(Map<String, dynamic> m) {
    final ack = DataSyncAck()
      ..requestId = (m['requestId'] ?? '') as String
      ..tableName = (m['tableName'] ?? '') as String
      ..success = m['success'] == true;
    if (m['error'] != null) ack.error = m['error'] as String;
    final ids = (m['acknowledgedChangeLogIds'] as List?) ?? [];
    ack.acknowledgedChangeLogIds.addAll(ids.map(_toInt));
    return ack;
  }

  static LockTableRequest _buildLockTable(Map<String, dynamic> m) {
    return LockTableRequest()
      ..tableId = _toInt(m['tableId'])
      ..termId = (m['termId'] ?? '') as String;
  }

  static UnlockTableRequest _buildUnlockTable(Map<String, dynamic> m) {
    return UnlockTableRequest()
      ..tableId = _toInt(m['tableId'])
      ..termId = (m['termId'] ?? '') as String;
  }

  static OrderChange _buildOrderChange(Map<String, dynamic> m) {
    final o = OrderChange()
      ..tableNumber = _toInt(m['tableNumber'])
      ..action = (m['action'] ?? '') as String
      ..articleIndex = _toInt(m['articleIndex'])
      ..sourceTermId = (m['sourceTermId'] ?? '') as String;
    if (m['subtableId'] != null) o.subtableId = _toInt(m['subtableId']);
    if (m['subtableNumber'] != null)
      o.subtableNumber = _toInt(m['subtableNumber']);
    if (m['parentTableId'] != null)
      o.parentTableId = _toInt(m['parentTableId']);
    if (m['articleData'] is Map) {
      o.articleData = _mapToGenericRecord(
          Map<String, dynamic>.from(m['articleData'] as Map));
    }
    if (m['articles'] is List) {
      o.articles.addAll(
        (m['articles'] as List).whereType<Map>().map(
              (a) => _mapToGenericRecord(Map<String, dynamic>.from(a)),
            ),
      );
    }
    return o;
  }

  static SaleCreated _buildSaleCreated(Map<String, dynamic> m) {
    final s = SaleCreated()
      ..invoiceId = _toInt(m['invoiceId'])
      ..invoiceNumber = (m['invoiceNumber'] ?? '') as String
      ..sourceTermId = (m['sourceTERMId'] ?? '') as String
      ..sourceStoreId = (m['sourceSTOREId'] ?? '') as String
      ..printReceipt = m['printReceipt'] == true;

    void addRecords(String key, List<GenericRecord> target) {
      final list = m[key];
      if (list is List) {
        target.addAll(list.whereType<Map>().map(
              (r) => _mapToGenericRecord(Map<String, dynamic>.from(r)),
            ));
      }
    }

    addRecords('sales', s.sales);
    addRecords('invoiceRecords', s.invoiceRecords);
    addRecords('invoiceItems', s.invoiceItems);
    addRecords('invoiceItemModifiers', s.invoiceItemModifiers);
    addRecords('invoiceTaxes', s.invoiceTaxes);
    addRecords('invoicePayments', s.invoicePayments);
    addRecords('invoiceRelations', s.invoiceRelations);
    addRecords('paymentResults', s.paymentResults);
    addRecords('paymentRequests', s.paymentRequests);
    addRecords('refundRequests', s.refundRequests);
    addRecords('refundResults', s.refundResults);
    return s;
  }

  static ArticleChanged _buildArticleChanged(Map<String, dynamic> m) {
    final a = ArticleChanged()
      ..changeType = (m['changeType'] ?? '') as String
      ..articleId = _toInt(m['articleId'])
      ..productItemId = _toInt(m['productItemId'])
      ..salePrice =
          (m['salePrice'] is num) ? (m['salePrice'] as num).toDouble() : 0.0
      ..attribute = (m['attribute'] ?? '') as String
      ..value = (m['value'] ?? '') as String
      ..sourceTermId = (m['sourceTERMId'] ?? m['sourceTermId'] ?? '') as String;
    if (m['articleData'] is Map) {
      a.articleData = _mapToGenericRecord(
          Map<String, dynamic>.from(m['articleData'] as Map));
    }
    return a;
  }

  static InitialSyncUpload _buildInitialSyncUpload(Map<String, dynamic> m) {
    final u = InitialSyncUpload()
      ..tableName = (m['tableName'] ?? '') as String
      ..batchNumber = _toInt(m['batchNumber'])
      ..totalBatches = _toInt(m['totalBatches'])
      ..sourceTermId = (m['sourceTERMId'] ?? '') as String;
    if (m['records'] is List) {
      u.records.addAll(
        (m['records'] as List).whereType<Map>().map(
              (r) => _mapToGenericRecord(Map<String, dynamic>.from(r)),
            ),
      );
    }
    return u;
  }

  static RestoreComplete _buildRestoreComplete(Map<String, dynamic> m) {
    return RestoreComplete()
      ..requestId = (m['requestId'] ?? '') as String
      ..totalTables = _toInt(m['totalTables'])
      ..totalRecords = _toInt(m['totalRecords']);
  }

  static ConsistencyRequest _buildConsistencyRequest(Map<String, dynamic> m) {
    final c = ConsistencyRequest()
      ..requestId = (m['requestId'] ?? '') as String
      ..sourceTermId = (m['sourceTERMId'] ?? m['termId'] ?? '') as String
      ..sourceStoreId = (m['sourceSTOREId'] ?? m['storeId'] ?? '') as String;
    if (m['tables'] is List) {
      c.tables.addAll((m['tables'] as List).cast<String>());
    }
    if (m['checksums'] is Map) {
      for (final e in (m['checksums'] as Map).entries) {
        final v = e.value as Map<String, dynamic>;
        c.checksums[e.key.toString()] = TableChecksum()
          ..count = _toInt(v['count'] ?? v['rowCount'])
          ..checksum = (v['checksum'] ?? 0).toString()
          ..maxId = _toInt(v['maxId']);
      }
    }
    return c;
  }

  static MigrationSync _buildMigrationSync(Map<String, dynamic> m) {
    final ms = MigrationSync()
      ..termId = (m['termId'] ?? '') as String
      ..storeId = (m['storeId'] ?? '') as String;
    if (m['migrations'] is List) {
      ms.migrations.addAll(
        (m['migrations'] as List).map((e) {
          final me = e as Map<String, dynamic>;
          return MigrationEntry()
            ..version = _toInt(me['version'])
            ..description = (me['description'] ?? '') as String
            ..sql = (me['sql'] ?? '') as String;
        }),
      );
    }
    return ms;
  }

  static KdsStatusChange _buildKdsStatusChange(Map<String, dynamic> m) {
    final k = KdsStatusChange()
      ..tableId = _toInt(m['tableId'])
      ..newStatusId = _toInt(m['newStatusId'])
      ..sourceTermId = (m['sourceTermId'] ?? '') as String;
    if (m['articleIds'] is List) {
      k.articleIds.addAll((m['articleIds'] as List).map(_toInt));
    }
    if (m['menuPlateUpdates'] is List) {
      k.menuPlateUpdates.addAll(
        (m['menuPlateUpdates'] as List)
            .whereType<Map>()
            .map((update) => jsonEncode(Map<String, dynamic>.from(update))),
      );
    }
    return k;
  }

  static LayoutChanged _buildLayoutChanged(Map<String, dynamic> m) {
    final l = LayoutChanged()
      ..layoutId = _toInt(m['layoutId'])
      ..action = (m['action'] ?? '') as String
      ..fromTermId = (m['fromTermId'] ?? '') as String;
    if (m['layout'] is Map) {
      l.layout =
          _mapToGenericRecord(Map<String, dynamic>.from(m['layout'] as Map));
    }
    if (m['newTables'] is List) {
      l.newTables.addAll(
        (m['newTables'] as List).whereType<Map>().map(
              (r) => _mapToGenericRecord(Map<String, dynamic>.from(r)),
            ),
      );
    }
    if (m['deletedTableIds'] is List) {
      l.deletedTableIds.addAll((m['deletedTableIds'] as List).map(_toInt));
    }
    return l;
  }

  static DiningAreaChanged _buildDiningAreaChanged(Map<String, dynamic> m) {
    final d = DiningAreaChanged()
      ..areaId = _toInt(m['areaId'])
      ..action = (m['action'] ?? '') as String
      ..fromTermId = (m['fromTermId'] ?? '') as String;
    if (m['area'] is Map) {
      d.area = _mapToGenericRecord(Map<String, dynamic>.from(m['area'] as Map));
    }
    return d;
  }

  static PrintKitchenTicket _buildPrintKitchenTicket(Map<String, dynamic> m) {
    final p = PrintKitchenTicket()
      ..tableNumber = _toInt(m['tableNumber'])
      ..tableName = (m['tableName'] ?? '') as String
      ..operatorName = (m['operatorName'] ?? '') as String
      ..parentTableId = _toInt(m['parentTableId'])
      ..subtableNumber = _toInt(m['subtableNumber'])
      ..isCancellation = m['isCancellation'] == true
      ..sourceTermId = (m['sourceTermId'] ?? '') as String;
    if (m['articles'] is List) {
      p.articles.addAll(
        (m['articles'] as List).whereType<Map>().map(
              (r) => _mapToGenericRecord(Map<String, dynamic>.from(r)),
            ),
      );
    }
    return p;
  }
}
