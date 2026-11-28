//
//  Generated code. Do not modify.
//  source: sync_messages.proto
//
// @dart = 2.12

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_final_fields
// ignore_for_file: unnecessary_import, unnecessary_this, unused_import

import 'dart:convert' as $convert;
import 'dart:core' as $core;
import 'dart:typed_data' as $typed_data;

@$core.Deprecated('Use syncEnvelopeDescriptor instead')
const SyncEnvelope$json = {
  '1': 'SyncEnvelope',
  '2': [
    {'1': 'protocol_version', '3': 1, '4': 1, '5': 13, '10': 'protocolVersion'},
    {'1': 'type', '3': 2, '4': 1, '5': 9, '10': 'type'},
    {'1': 'message_id', '3': 3, '4': 1, '5': 9, '10': 'messageId'},
    {'1': 'timestamp_ms', '3': 4, '4': 1, '5': 3, '10': 'timestampMs'},
    {'1': 'source_term_id', '3': 5, '4': 1, '5': 9, '10': 'sourceTermId'},
    {'1': 'source_store_id', '3': 6, '4': 1, '5': 9, '10': 'sourceStoreId'},
    {'1': 'ping', '3': 10, '4': 1, '5': 11, '6': '.tpv3.sync.Ping', '9': 0, '10': 'ping'},
    {'1': 'pong', '3': 11, '4': 1, '5': 11, '6': '.tpv3.sync.Pong', '9': 0, '10': 'pong'},
    {'1': 'heartbeat', '3': 12, '4': 1, '5': 11, '6': '.tpv3.sync.Heartbeat', '9': 0, '10': 'heartbeat'},
    {'1': 'heartbeat_ack', '3': 13, '4': 1, '5': 11, '6': '.tpv3.sync.HeartbeatAck', '9': 0, '10': 'heartbeatAck'},
    {'1': 'table_state_changed', '3': 20, '4': 1, '5': 11, '6': '.tpv3.sync.TableStateChanged', '9': 0, '10': 'tableStateChanged'},
    {'1': 'lock_table', '3': 21, '4': 1, '5': 11, '6': '.tpv3.sync.LockTableRequest', '9': 0, '10': 'lockTable'},
    {'1': 'unlock_table', '3': 22, '4': 1, '5': 11, '6': '.tpv3.sync.UnlockTableRequest', '9': 0, '10': 'unlockTable'},
    {'1': 'order_change', '3': 30, '4': 1, '5': 11, '6': '.tpv3.sync.OrderChange', '9': 0, '10': 'orderChange'},
    {'1': 'sale_created', '3': 31, '4': 1, '5': 11, '6': '.tpv3.sync.SaleCreated', '9': 0, '10': 'saleCreated'},
    {'1': 'article_changed', '3': 32, '4': 1, '5': 11, '6': '.tpv3.sync.ArticleChanged', '9': 0, '10': 'articleChanged'},
    {'1': 'data_sync', '3': 40, '4': 1, '5': 11, '6': '.tpv3.sync.DataSync', '9': 0, '10': 'dataSync'},
    {'1': 'data_sync_ack', '3': 41, '4': 1, '5': 11, '6': '.tpv3.sync.DataSyncAck', '9': 0, '10': 'dataSyncAck'},
    {'1': 'initial_sync_upload', '3': 42, '4': 1, '5': 11, '6': '.tpv3.sync.InitialSyncUpload', '9': 0, '10': 'initialSyncUpload'},
    {'1': 'request_initial_sync', '3': 43, '4': 1, '5': 11, '6': '.tpv3.sync.RequestInitialSync', '9': 0, '10': 'requestInitialSync'},
    {'1': 'initial_sync_data', '3': 44, '4': 1, '5': 11, '6': '.tpv3.sync.InitialSyncData', '9': 0, '10': 'initialSyncData'},
    {'1': 'request_changes', '3': 45, '4': 1, '5': 11, '6': '.tpv3.sync.RequestChanges', '9': 0, '10': 'requestChanges'},
    {'1': 'changes_response', '3': 46, '4': 1, '5': 11, '6': '.tpv3.sync.ChangesResponse', '9': 0, '10': 'changesResponse'},
    {'1': 'restore_request', '3': 50, '4': 1, '5': 11, '6': '.tpv3.sync.RestoreRequest', '9': 0, '10': 'restoreRequest'},
    {'1': 'restore_data', '3': 51, '4': 1, '5': 11, '6': '.tpv3.sync.RestoreData', '9': 0, '10': 'restoreData'},
    {'1': 'restore_complete', '3': 52, '4': 1, '5': 11, '6': '.tpv3.sync.RestoreComplete', '9': 0, '10': 'restoreComplete'},
    {'1': 'consistency_request', '3': 60, '4': 1, '5': 11, '6': '.tpv3.sync.ConsistencyRequest', '9': 0, '10': 'consistencyRequest'},
    {'1': 'consistency_response', '3': 61, '4': 1, '5': 11, '6': '.tpv3.sync.ConsistencyResponse', '9': 0, '10': 'consistencyResponse'},
    {'1': 'migration_sync', '3': 62, '4': 1, '5': 11, '6': '.tpv3.sync.MigrationSync', '9': 0, '10': 'migrationSync'},
    {'1': 'kds_status_change', '3': 70, '4': 1, '5': 11, '6': '.tpv3.sync.KdsStatusChange', '9': 0, '10': 'kdsStatusChange'},
    {'1': 'layout_changed', '3': 80, '4': 1, '5': 11, '6': '.tpv3.sync.LayoutChanged', '9': 0, '10': 'layoutChanged'},
    {'1': 'dining_area_changed', '3': 81, '4': 1, '5': 11, '6': '.tpv3.sync.DiningAreaChanged', '9': 0, '10': 'diningAreaChanged'},
    {'1': 'request_all_layouts', '3': 82, '4': 1, '5': 11, '6': '.tpv3.sync.RequestAllLayouts', '9': 0, '10': 'requestAllLayouts'},
    {'1': 'layouts_response', '3': 83, '4': 1, '5': 11, '6': '.tpv3.sync.LayoutsResponse', '9': 0, '10': 'layoutsResponse'},
    {'1': 'request_all_tables', '3': 84, '4': 1, '5': 11, '6': '.tpv3.sync.RequestAllTables', '9': 0, '10': 'requestAllTables'},
    {'1': 'tables_response', '3': 85, '4': 1, '5': 11, '6': '.tpv3.sync.TablesResponse', '9': 0, '10': 'tablesResponse'},
    {'1': 'request_all_dining_areas', '3': 86, '4': 1, '5': 11, '6': '.tpv3.sync.RequestAllDiningAreas', '9': 0, '10': 'requestAllDiningAreas'},
    {'1': 'dining_areas_response', '3': 87, '4': 1, '5': 11, '6': '.tpv3.sync.DiningAreasResponse', '9': 0, '10': 'diningAreasResponse'},
    {'1': 'print_kitchen_ticket', '3': 90, '4': 1, '5': 11, '6': '.tpv3.sync.PrintKitchenTicket', '9': 0, '10': 'printKitchenTicket'},
    {'1': 'reprint_invoice', '3': 91, '4': 1, '5': 11, '6': '.tpv3.sync.ReprintInvoice', '9': 0, '10': 'reprintInvoice'},
    {'1': 'print_proforma', '3': 92, '4': 1, '5': 11, '6': '.tpv3.sync.PrintProforma', '9': 0, '10': 'printProforma'},
    {'1': 'request_invoice_number', '3': 100, '4': 1, '5': 11, '6': '.tpv3.sync.RequestInvoiceNumber', '9': 0, '10': 'requestInvoiceNumber'},
    {'1': 'invoice_number_response', '3': 101, '4': 1, '5': 11, '6': '.tpv3.sync.InvoiceNumberResponse', '9': 0, '10': 'invoiceNumberResponse'},
    {'1': 'request_all_table_states', '3': 110, '4': 1, '5': 11, '6': '.tpv3.sync.RequestAllTableStates', '9': 0, '10': 'requestAllTableStates'},
    {'1': 'table_states_response', '3': 111, '4': 1, '5': 11, '6': '.tpv3.sync.TableStatesResponse', '9': 0, '10': 'tableStatesResponse'},
    {'1': 'payment_state_changed', '3': 120, '4': 1, '5': 11, '6': '.tpv3.sync.PaymentStateChanged', '9': 0, '10': 'paymentStateChanged'},
    {'1': 'system_event', '3': 130, '4': 1, '5': 11, '6': '.tpv3.sync.SystemEvent', '9': 0, '10': 'systemEvent'},
  ],
  '8': [
    {'1': 'payload'},
  ],
};

/// Descriptor for `SyncEnvelope`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List syncEnvelopeDescriptor = $convert.base64Decode(
    'CgxTeW5jRW52ZWxvcGUSKQoQcHJvdG9jb2xfdmVyc2lvbhgBIAEoDVIPcHJvdG9jb2xWZXJzaW'
    '9uEhIKBHR5cGUYAiABKAlSBHR5cGUSHQoKbWVzc2FnZV9pZBgDIAEoCVIJbWVzc2FnZUlkEiEK'
    'DHRpbWVzdGFtcF9tcxgEIAEoA1ILdGltZXN0YW1wTXMSJAoOc291cmNlX3Rlcm1faWQYBSABKA'
    'lSDHNvdXJjZVRlcm1JZBImCg9zb3VyY2Vfc3RvcmVfaWQYBiABKAlSDXNvdXJjZVN0b3JlSWQS'
    'JQoEcGluZxgKIAEoCzIPLnRwdjMuc3luYy5QaW5nSABSBHBpbmcSJQoEcG9uZxgLIAEoCzIPLn'
    'RwdjMuc3luYy5Qb25nSABSBHBvbmcSNAoJaGVhcnRiZWF0GAwgASgLMhQudHB2My5zeW5jLkhl'
    'YXJ0YmVhdEgAUgloZWFydGJlYXQSPgoNaGVhcnRiZWF0X2FjaxgNIAEoCzIXLnRwdjMuc3luYy'
    '5IZWFydGJlYXRBY2tIAFIMaGVhcnRiZWF0QWNrEk4KE3RhYmxlX3N0YXRlX2NoYW5nZWQYFCAB'
    'KAsyHC50cHYzLnN5bmMuVGFibGVTdGF0ZUNoYW5nZWRIAFIRdGFibGVTdGF0ZUNoYW5nZWQSPA'
    'oKbG9ja190YWJsZRgVIAEoCzIbLnRwdjMuc3luYy5Mb2NrVGFibGVSZXF1ZXN0SABSCWxvY2tU'
    'YWJsZRJCCgx1bmxvY2tfdGFibGUYFiABKAsyHS50cHYzLnN5bmMuVW5sb2NrVGFibGVSZXF1ZX'
    'N0SABSC3VubG9ja1RhYmxlEjsKDG9yZGVyX2NoYW5nZRgeIAEoCzIWLnRwdjMuc3luYy5PcmRl'
    'ckNoYW5nZUgAUgtvcmRlckNoYW5nZRI7CgxzYWxlX2NyZWF0ZWQYHyABKAsyFi50cHYzLnN5bm'
    'MuU2FsZUNyZWF0ZWRIAFILc2FsZUNyZWF0ZWQSRAoPYXJ0aWNsZV9jaGFuZ2VkGCAgASgLMhku'
    'dHB2My5zeW5jLkFydGljbGVDaGFuZ2VkSABSDmFydGljbGVDaGFuZ2VkEjIKCWRhdGFfc3luYx'
    'goIAEoCzITLnRwdjMuc3luYy5EYXRhU3luY0gAUghkYXRhU3luYxI8Cg1kYXRhX3N5bmNfYWNr'
    'GCkgASgLMhYudHB2My5zeW5jLkRhdGFTeW5jQWNrSABSC2RhdGFTeW5jQWNrEk4KE2luaXRpYW'
    'xfc3luY191cGxvYWQYKiABKAsyHC50cHYzLnN5bmMuSW5pdGlhbFN5bmNVcGxvYWRIAFIRaW5p'
    'dGlhbFN5bmNVcGxvYWQSUQoUcmVxdWVzdF9pbml0aWFsX3N5bmMYKyABKAsyHS50cHYzLnN5bm'
    'MuUmVxdWVzdEluaXRpYWxTeW5jSABSEnJlcXVlc3RJbml0aWFsU3luYxJIChFpbml0aWFsX3N5'
    'bmNfZGF0YRgsIAEoCzIaLnRwdjMuc3luYy5Jbml0aWFsU3luY0RhdGFIAFIPaW5pdGlhbFN5bm'
    'NEYXRhEkQKD3JlcXVlc3RfY2hhbmdlcxgtIAEoCzIZLnRwdjMuc3luYy5SZXF1ZXN0Q2hhbmdl'
    'c0gAUg5yZXF1ZXN0Q2hhbmdlcxJHChBjaGFuZ2VzX3Jlc3BvbnNlGC4gASgLMhoudHB2My5zeW'
    '5jLkNoYW5nZXNSZXNwb25zZUgAUg9jaGFuZ2VzUmVzcG9uc2USRAoPcmVzdG9yZV9yZXF1ZXN0'
    'GDIgASgLMhkudHB2My5zeW5jLlJlc3RvcmVSZXF1ZXN0SABSDnJlc3RvcmVSZXF1ZXN0EjsKDH'
    'Jlc3RvcmVfZGF0YRgzIAEoCzIWLnRwdjMuc3luYy5SZXN0b3JlRGF0YUgAUgtyZXN0b3JlRGF0'
    'YRJHChByZXN0b3JlX2NvbXBsZXRlGDQgASgLMhoudHB2My5zeW5jLlJlc3RvcmVDb21wbGV0ZU'
    'gAUg9yZXN0b3JlQ29tcGxldGUSUAoTY29uc2lzdGVuY3lfcmVxdWVzdBg8IAEoCzIdLnRwdjMu'
    'c3luYy5Db25zaXN0ZW5jeVJlcXVlc3RIAFISY29uc2lzdGVuY3lSZXF1ZXN0ElMKFGNvbnNpc3'
    'RlbmN5X3Jlc3BvbnNlGD0gASgLMh4udHB2My5zeW5jLkNvbnNpc3RlbmN5UmVzcG9uc2VIAFIT'
    'Y29uc2lzdGVuY3lSZXNwb25zZRJBCg5taWdyYXRpb25fc3luYxg+IAEoCzIYLnRwdjMuc3luYy'
    '5NaWdyYXRpb25TeW5jSABSDW1pZ3JhdGlvblN5bmMSSAoRa2RzX3N0YXR1c19jaGFuZ2UYRiAB'
    'KAsyGi50cHYzLnN5bmMuS2RzU3RhdHVzQ2hhbmdlSABSD2tkc1N0YXR1c0NoYW5nZRJBCg5sYX'
    'lvdXRfY2hhbmdlZBhQIAEoCzIYLnRwdjMuc3luYy5MYXlvdXRDaGFuZ2VkSABSDWxheW91dENo'
    'YW5nZWQSTgoTZGluaW5nX2FyZWFfY2hhbmdlZBhRIAEoCzIcLnRwdjMuc3luYy5EaW5pbmdBcm'
    'VhQ2hhbmdlZEgAUhFkaW5pbmdBcmVhQ2hhbmdlZBJOChNyZXF1ZXN0X2FsbF9sYXlvdXRzGFIg'
    'ASgLMhwudHB2My5zeW5jLlJlcXVlc3RBbGxMYXlvdXRzSABSEXJlcXVlc3RBbGxMYXlvdXRzEk'
    'cKEGxheW91dHNfcmVzcG9uc2UYUyABKAsyGi50cHYzLnN5bmMuTGF5b3V0c1Jlc3BvbnNlSABS'
    'D2xheW91dHNSZXNwb25zZRJLChJyZXF1ZXN0X2FsbF90YWJsZXMYVCABKAsyGy50cHYzLnN5bm'
    'MuUmVxdWVzdEFsbFRhYmxlc0gAUhByZXF1ZXN0QWxsVGFibGVzEkQKD3RhYmxlc19yZXNwb25z'
    'ZRhVIAEoCzIZLnRwdjMuc3luYy5UYWJsZXNSZXNwb25zZUgAUg50YWJsZXNSZXNwb25zZRJbCh'
    'hyZXF1ZXN0X2FsbF9kaW5pbmdfYXJlYXMYViABKAsyIC50cHYzLnN5bmMuUmVxdWVzdEFsbERp'
    'bmluZ0FyZWFzSABSFXJlcXVlc3RBbGxEaW5pbmdBcmVhcxJUChVkaW5pbmdfYXJlYXNfcmVzcG'
    '9uc2UYVyABKAsyHi50cHYzLnN5bmMuRGluaW5nQXJlYXNSZXNwb25zZUgAUhNkaW5pbmdBcmVh'
    'c1Jlc3BvbnNlElEKFHByaW50X2tpdGNoZW5fdGlja2V0GFogASgLMh0udHB2My5zeW5jLlByaW'
    '50S2l0Y2hlblRpY2tldEgAUhJwcmludEtpdGNoZW5UaWNrZXQSRAoPcmVwcmludF9pbnZvaWNl'
    'GFsgASgLMhkudHB2My5zeW5jLlJlcHJpbnRJbnZvaWNlSABSDnJlcHJpbnRJbnZvaWNlEkEKDn'
    'ByaW50X3Byb2Zvcm1hGFwgASgLMhgudHB2My5zeW5jLlByaW50UHJvZm9ybWFIAFINcHJpbnRQ'
    'cm9mb3JtYRJXChZyZXF1ZXN0X2ludm9pY2VfbnVtYmVyGGQgASgLMh8udHB2My5zeW5jLlJlcX'
    'Vlc3RJbnZvaWNlTnVtYmVySABSFHJlcXVlc3RJbnZvaWNlTnVtYmVyEloKF2ludm9pY2VfbnVt'
    'YmVyX3Jlc3BvbnNlGGUgASgLMiAudHB2My5zeW5jLkludm9pY2VOdW1iZXJSZXNwb25zZUgAUh'
    'VpbnZvaWNlTnVtYmVyUmVzcG9uc2USWwoYcmVxdWVzdF9hbGxfdGFibGVfc3RhdGVzGG4gASgL'
    'MiAudHB2My5zeW5jLlJlcXVlc3RBbGxUYWJsZVN0YXRlc0gAUhVyZXF1ZXN0QWxsVGFibGVTdG'
    'F0ZXMSVAoVdGFibGVfc3RhdGVzX3Jlc3BvbnNlGG8gASgLMh4udHB2My5zeW5jLlRhYmxlU3Rh'
    'dGVzUmVzcG9uc2VIAFITdGFibGVTdGF0ZXNSZXNwb25zZRJUChVwYXltZW50X3N0YXRlX2NoYW'
    '5nZWQYeCABKAsyHi50cHYzLnN5bmMuUGF5bWVudFN0YXRlQ2hhbmdlZEgAUhNwYXltZW50U3Rh'
    'dGVDaGFuZ2VkEjwKDHN5c3RlbV9ldmVudBiCASABKAsyFi50cHYzLnN5bmMuU3lzdGVtRXZlbn'
    'RIAFILc3lzdGVtRXZlbnRCCQoHcGF5bG9hZA==');

@$core.Deprecated('Use pingDescriptor instead')
const Ping$json = {
  '1': 'Ping',
};

/// Descriptor for `Ping`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List pingDescriptor = $convert.base64Decode(
    'CgRQaW5n');

@$core.Deprecated('Use pongDescriptor instead')
const Pong$json = {
  '1': 'Pong',
};

/// Descriptor for `Pong`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List pongDescriptor = $convert.base64Decode(
    'CgRQb25n');

@$core.Deprecated('Use heartbeatDescriptor instead')
const Heartbeat$json = {
  '1': 'Heartbeat',
};

/// Descriptor for `Heartbeat`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List heartbeatDescriptor = $convert.base64Decode(
    'CglIZWFydGJlYXQ=');

@$core.Deprecated('Use heartbeatAckDescriptor instead')
const HeartbeatAck$json = {
  '1': 'HeartbeatAck',
};

/// Descriptor for `HeartbeatAck`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List heartbeatAckDescriptor = $convert.base64Decode(
    'CgxIZWFydGJlYXRBY2s=');

@$core.Deprecated('Use tableStateChangedDescriptor instead')
const TableStateChanged$json = {
  '1': 'TableStateChanged',
  '2': [
    {'1': 'table_id', '3': 1, '4': 1, '5': 5, '10': 'tableId'},
    {'1': 'table_state', '3': 2, '4': 3, '5': 11, '6': '.tpv3.sync.TableStateChanged.TableStateEntry', '10': 'tableState'},
    {'1': 'from_term_id', '3': 3, '4': 1, '5': 9, '10': 'fromTermId'},
  ],
  '3': [TableStateChanged_TableStateEntry$json],
};

@$core.Deprecated('Use tableStateChangedDescriptor instead')
const TableStateChanged_TableStateEntry$json = {
  '1': 'TableStateEntry',
  '2': [
    {'1': 'key', '3': 1, '4': 1, '5': 9, '10': 'key'},
    {'1': 'value', '3': 2, '4': 1, '5': 9, '10': 'value'},
  ],
  '7': {'7': true},
};

/// Descriptor for `TableStateChanged`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List tableStateChangedDescriptor = $convert.base64Decode(
    'ChFUYWJsZVN0YXRlQ2hhbmdlZBIZCgh0YWJsZV9pZBgBIAEoBVIHdGFibGVJZBJNCgt0YWJsZV'
    '9zdGF0ZRgCIAMoCzIsLnRwdjMuc3luYy5UYWJsZVN0YXRlQ2hhbmdlZC5UYWJsZVN0YXRlRW50'
    'cnlSCnRhYmxlU3RhdGUSIAoMZnJvbV90ZXJtX2lkGAMgASgJUgpmcm9tVGVybUlkGj0KD1RhYm'
    'xlU3RhdGVFbnRyeRIQCgNrZXkYASABKAlSA2tleRIUCgV2YWx1ZRgCIAEoCVIFdmFsdWU6AjgB');

@$core.Deprecated('Use lockTableRequestDescriptor instead')
const LockTableRequest$json = {
  '1': 'LockTableRequest',
  '2': [
    {'1': 'table_id', '3': 1, '4': 1, '5': 5, '10': 'tableId'},
    {'1': 'term_id', '3': 2, '4': 1, '5': 9, '10': 'termId'},
  ],
};

/// Descriptor for `LockTableRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List lockTableRequestDescriptor = $convert.base64Decode(
    'ChBMb2NrVGFibGVSZXF1ZXN0EhkKCHRhYmxlX2lkGAEgASgFUgd0YWJsZUlkEhcKB3Rlcm1faW'
    'QYAiABKAlSBnRlcm1JZA==');

@$core.Deprecated('Use unlockTableRequestDescriptor instead')
const UnlockTableRequest$json = {
  '1': 'UnlockTableRequest',
  '2': [
    {'1': 'table_id', '3': 1, '4': 1, '5': 5, '10': 'tableId'},
    {'1': 'term_id', '3': 2, '4': 1, '5': 9, '10': 'termId'},
  ],
};

/// Descriptor for `UnlockTableRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List unlockTableRequestDescriptor = $convert.base64Decode(
    'ChJVbmxvY2tUYWJsZVJlcXVlc3QSGQoIdGFibGVfaWQYASABKAVSB3RhYmxlSWQSFwoHdGVybV'
    '9pZBgCIAEoCVIGdGVybUlk');

@$core.Deprecated('Use orderChangeDescriptor instead')
const OrderChange$json = {
  '1': 'OrderChange',
  '2': [
    {'1': 'table_number', '3': 1, '4': 1, '5': 5, '10': 'tableNumber'},
    {'1': 'action', '3': 2, '4': 1, '5': 9, '10': 'action'},
    {'1': 'article_data', '3': 3, '4': 1, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'articleData'},
    {'1': 'articles', '3': 4, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'articles'},
    {'1': 'article_index', '3': 5, '4': 1, '5': 5, '10': 'articleIndex'},
    {'1': 'subtable_id', '3': 6, '4': 1, '5': 5, '10': 'subtableId'},
    {'1': 'subtable_number', '3': 7, '4': 1, '5': 5, '10': 'subtableNumber'},
    {'1': 'parent_table_id', '3': 8, '4': 1, '5': 5, '10': 'parentTableId'},
    {'1': 'source_term_id', '3': 9, '4': 1, '5': 9, '10': 'sourceTermId'},
  ],
};

/// Descriptor for `OrderChange`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List orderChangeDescriptor = $convert.base64Decode(
    'CgtPcmRlckNoYW5nZRIhCgx0YWJsZV9udW1iZXIYASABKAVSC3RhYmxlTnVtYmVyEhYKBmFjdG'
    'lvbhgCIAEoCVIGYWN0aW9uEjsKDGFydGljbGVfZGF0YRgDIAEoCzIYLnRwdjMuc3luYy5HZW5l'
    'cmljUmVjb3JkUgthcnRpY2xlRGF0YRI0CghhcnRpY2xlcxgEIAMoCzIYLnRwdjMuc3luYy5HZW'
    '5lcmljUmVjb3JkUghhcnRpY2xlcxIjCg1hcnRpY2xlX2luZGV4GAUgASgFUgxhcnRpY2xlSW5k'
    'ZXgSHwoLc3VidGFibGVfaWQYBiABKAVSCnN1YnRhYmxlSWQSJwoPc3VidGFibGVfbnVtYmVyGA'
    'cgASgFUg5zdWJ0YWJsZU51bWJlchImCg9wYXJlbnRfdGFibGVfaWQYCCABKAVSDXBhcmVudFRh'
    'YmxlSWQSJAoOc291cmNlX3Rlcm1faWQYCSABKAlSDHNvdXJjZVRlcm1JZA==');

@$core.Deprecated('Use saleCreatedDescriptor instead')
const SaleCreated$json = {
  '1': 'SaleCreated',
  '2': [
    {'1': 'sales', '3': 1, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'sales'},
    {'1': 'invoice_id', '3': 2, '4': 1, '5': 5, '10': 'invoiceId'},
    {'1': 'invoice_number', '3': 3, '4': 1, '5': 9, '10': 'invoiceNumber'},
    {'1': 'source_term_id', '3': 4, '4': 1, '5': 9, '10': 'sourceTermId'},
    {'1': 'source_store_id', '3': 5, '4': 1, '5': 9, '10': 'sourceStoreId'},
    {'1': 'print_receipt', '3': 6, '4': 1, '5': 8, '10': 'printReceipt'},
    {'1': 'invoice_records', '3': 7, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'invoiceRecords'},
    {'1': 'invoice_items', '3': 8, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'invoiceItems'},
    {'1': 'invoice_item_modifiers', '3': 9, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'invoiceItemModifiers'},
    {'1': 'invoice_taxes', '3': 10, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'invoiceTaxes'},
    {'1': 'invoice_payments', '3': 11, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'invoicePayments'},
    {'1': 'invoice_relations', '3': 12, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'invoiceRelations'},
    {'1': 'payment_results', '3': 13, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'paymentResults'},
    {'1': 'payment_requests', '3': 14, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'paymentRequests'},
    {'1': 'refund_requests', '3': 15, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'refundRequests'},
    {'1': 'refund_results', '3': 16, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'refundResults'},
  ],
};

/// Descriptor for `SaleCreated`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List saleCreatedDescriptor = $convert.base64Decode(
    'CgtTYWxlQ3JlYXRlZBIuCgVzYWxlcxgBIAMoCzIYLnRwdjMuc3luYy5HZW5lcmljUmVjb3JkUg'
    'VzYWxlcxIdCgppbnZvaWNlX2lkGAIgASgFUglpbnZvaWNlSWQSJQoOaW52b2ljZV9udW1iZXIY'
    'AyABKAlSDWludm9pY2VOdW1iZXISJAoOc291cmNlX3Rlcm1faWQYBCABKAlSDHNvdXJjZVRlcm'
    '1JZBImCg9zb3VyY2Vfc3RvcmVfaWQYBSABKAlSDXNvdXJjZVN0b3JlSWQSIwoNcHJpbnRfcmVj'
    'ZWlwdBgGIAEoCFIMcHJpbnRSZWNlaXB0EkEKD2ludm9pY2VfcmVjb3JkcxgHIAMoCzIYLnRwdj'
    'Muc3luYy5HZW5lcmljUmVjb3JkUg5pbnZvaWNlUmVjb3JkcxI9Cg1pbnZvaWNlX2l0ZW1zGAgg'
    'AygLMhgudHB2My5zeW5jLkdlbmVyaWNSZWNvcmRSDGludm9pY2VJdGVtcxJOChZpbnZvaWNlX2'
    'l0ZW1fbW9kaWZpZXJzGAkgAygLMhgudHB2My5zeW5jLkdlbmVyaWNSZWNvcmRSFGludm9pY2VJ'
    'dGVtTW9kaWZpZXJzEj0KDWludm9pY2VfdGF4ZXMYCiADKAsyGC50cHYzLnN5bmMuR2VuZXJpY1'
    'JlY29yZFIMaW52b2ljZVRheGVzEkMKEGludm9pY2VfcGF5bWVudHMYCyADKAsyGC50cHYzLnN5'
    'bmMuR2VuZXJpY1JlY29yZFIPaW52b2ljZVBheW1lbnRzEkUKEWludm9pY2VfcmVsYXRpb25zGA'
    'wgAygLMhgudHB2My5zeW5jLkdlbmVyaWNSZWNvcmRSEGludm9pY2VSZWxhdGlvbnMSQQoPcGF5'
    'bWVudF9yZXN1bHRzGA0gAygLMhgudHB2My5zeW5jLkdlbmVyaWNSZWNvcmRSDnBheW1lbnRSZX'
    'N1bHRzEkMKEHBheW1lbnRfcmVxdWVzdHMYDiADKAsyGC50cHYzLnN5bmMuR2VuZXJpY1JlY29y'
    'ZFIPcGF5bWVudFJlcXVlc3RzEkEKD3JlZnVuZF9yZXF1ZXN0cxgPIAMoCzIYLnRwdjMuc3luYy'
    '5HZW5lcmljUmVjb3JkUg5yZWZ1bmRSZXF1ZXN0cxI/Cg5yZWZ1bmRfcmVzdWx0cxgQIAMoCzIY'
    'LnRwdjMuc3luYy5HZW5lcmljUmVjb3JkUg1yZWZ1bmRSZXN1bHRz');

@$core.Deprecated('Use articleChangedDescriptor instead')
const ArticleChanged$json = {
  '1': 'ArticleChanged',
  '2': [
    {'1': 'change_type', '3': 1, '4': 1, '5': 9, '10': 'changeType'},
    {'1': 'article_id', '3': 2, '4': 1, '5': 5, '10': 'articleId'},
    {'1': 'product_item_id', '3': 3, '4': 1, '5': 5, '10': 'productItemId'},
    {'1': 'sale_price', '3': 4, '4': 1, '5': 1, '10': 'salePrice'},
    {'1': 'article_data', '3': 5, '4': 1, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'articleData'},
    {'1': 'attribute', '3': 6, '4': 1, '5': 9, '10': 'attribute'},
    {'1': 'value', '3': 7, '4': 1, '5': 9, '10': 'value'},
    {'1': 'source_term_id', '3': 8, '4': 1, '5': 9, '10': 'sourceTermId'},
  ],
};

/// Descriptor for `ArticleChanged`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List articleChangedDescriptor = $convert.base64Decode(
    'Cg5BcnRpY2xlQ2hhbmdlZBIfCgtjaGFuZ2VfdHlwZRgBIAEoCVIKY2hhbmdlVHlwZRIdCgphcn'
    'RpY2xlX2lkGAIgASgFUglhcnRpY2xlSWQSJgoPcHJvZHVjdF9pdGVtX2lkGAMgASgFUg1wcm9k'
    'dWN0SXRlbUlkEh0KCnNhbGVfcHJpY2UYBCABKAFSCXNhbGVQcmljZRI7CgxhcnRpY2xlX2RhdG'
    'EYBSABKAsyGC50cHYzLnN5bmMuR2VuZXJpY1JlY29yZFILYXJ0aWNsZURhdGESHAoJYXR0cmli'
    'dXRlGAYgASgJUglhdHRyaWJ1dGUSFAoFdmFsdWUYByABKAlSBXZhbHVlEiQKDnNvdXJjZV90ZX'
    'JtX2lkGAggASgJUgxzb3VyY2VUZXJtSWQ=');

@$core.Deprecated('Use dataSyncDescriptor instead')
const DataSync$json = {
  '1': 'DataSync',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'table_name', '3': 2, '4': 1, '5': 9, '10': 'tableName'},
    {'1': 'changes', '3': 3, '4': 3, '5': 11, '6': '.tpv3.sync.ChangeLogEntry', '10': 'changes'},
    {'1': 'source_term_id', '3': 4, '4': 1, '5': 9, '10': 'sourceTermId'},
    {'1': 'source_store_id', '3': 5, '4': 1, '5': 9, '10': 'sourceStoreId'},
  ],
};

/// Descriptor for `DataSync`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List dataSyncDescriptor = $convert.base64Decode(
    'CghEYXRhU3luYxIdCgpyZXF1ZXN0X2lkGAEgASgJUglyZXF1ZXN0SWQSHQoKdGFibGVfbmFtZR'
    'gCIAEoCVIJdGFibGVOYW1lEjMKB2NoYW5nZXMYAyADKAsyGS50cHYzLnN5bmMuQ2hhbmdlTG9n'
    'RW50cnlSB2NoYW5nZXMSJAoOc291cmNlX3Rlcm1faWQYBCABKAlSDHNvdXJjZVRlcm1JZBImCg'
    '9zb3VyY2Vfc3RvcmVfaWQYBSABKAlSDXNvdXJjZVN0b3JlSWQ=');

@$core.Deprecated('Use changeLogEntryDescriptor instead')
const ChangeLogEntry$json = {
  '1': 'ChangeLogEntry',
  '2': [
    {'1': 'change_log_id', '3': 1, '4': 1, '5': 5, '10': 'changeLogId'},
    {'1': 'record_id', '3': 2, '4': 1, '5': 5, '10': 'recordId'},
    {'1': 'change_type', '3': 3, '4': 1, '5': 5, '10': 'changeType'},
    {'1': 'change_data', '3': 4, '4': 1, '5': 9, '10': 'changeData'},
  ],
};

/// Descriptor for `ChangeLogEntry`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List changeLogEntryDescriptor = $convert.base64Decode(
    'Cg5DaGFuZ2VMb2dFbnRyeRIiCg1jaGFuZ2VfbG9nX2lkGAEgASgFUgtjaGFuZ2VMb2dJZBIbCg'
    'lyZWNvcmRfaWQYAiABKAVSCHJlY29yZElkEh8KC2NoYW5nZV90eXBlGAMgASgFUgpjaGFuZ2VU'
    'eXBlEh8KC2NoYW5nZV9kYXRhGAQgASgJUgpjaGFuZ2VEYXRh');

@$core.Deprecated('Use dataSyncAckDescriptor instead')
const DataSyncAck$json = {
  '1': 'DataSyncAck',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'table_name', '3': 2, '4': 1, '5': 9, '10': 'tableName'},
    {'1': 'acknowledged_change_log_ids', '3': 3, '4': 3, '5': 5, '10': 'acknowledgedChangeLogIds'},
    {'1': 'success', '3': 4, '4': 1, '5': 8, '10': 'success'},
    {'1': 'error', '3': 5, '4': 1, '5': 9, '10': 'error'},
  ],
};

/// Descriptor for `DataSyncAck`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List dataSyncAckDescriptor = $convert.base64Decode(
    'CgtEYXRhU3luY0FjaxIdCgpyZXF1ZXN0X2lkGAEgASgJUglyZXF1ZXN0SWQSHQoKdGFibGVfbm'
    'FtZRgCIAEoCVIJdGFibGVOYW1lEj0KG2Fja25vd2xlZGdlZF9jaGFuZ2VfbG9nX2lkcxgDIAMo'
    'BVIYYWNrbm93bGVkZ2VkQ2hhbmdlTG9nSWRzEhgKB3N1Y2Nlc3MYBCABKAhSB3N1Y2Nlc3MSFA'
    'oFZXJyb3IYBSABKAlSBWVycm9y');

@$core.Deprecated('Use initialSyncUploadDescriptor instead')
const InitialSyncUpload$json = {
  '1': 'InitialSyncUpload',
  '2': [
    {'1': 'table_name', '3': 1, '4': 1, '5': 9, '10': 'tableName'},
    {'1': 'records', '3': 2, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'records'},
    {'1': 'batch_number', '3': 3, '4': 1, '5': 5, '10': 'batchNumber'},
    {'1': 'total_batches', '3': 4, '4': 1, '5': 5, '10': 'totalBatches'},
    {'1': 'source_term_id', '3': 5, '4': 1, '5': 9, '10': 'sourceTermId'},
  ],
};

/// Descriptor for `InitialSyncUpload`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List initialSyncUploadDescriptor = $convert.base64Decode(
    'ChFJbml0aWFsU3luY1VwbG9hZBIdCgp0YWJsZV9uYW1lGAEgASgJUgl0YWJsZU5hbWUSMgoHcm'
    'Vjb3JkcxgCIAMoCzIYLnRwdjMuc3luYy5HZW5lcmljUmVjb3JkUgdyZWNvcmRzEiEKDGJhdGNo'
    'X251bWJlchgDIAEoBVILYmF0Y2hOdW1iZXISIwoNdG90YWxfYmF0Y2hlcxgEIAEoBVIMdG90YW'
    'xCYXRjaGVzEiQKDnNvdXJjZV90ZXJtX2lkGAUgASgJUgxzb3VyY2VUZXJtSWQ=');

@$core.Deprecated('Use requestInitialSyncDescriptor instead')
const RequestInitialSync$json = {
  '1': 'RequestInitialSync',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'source_term_id', '3': 2, '4': 1, '5': 9, '10': 'sourceTermId'},
  ],
};

/// Descriptor for `RequestInitialSync`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List requestInitialSyncDescriptor = $convert.base64Decode(
    'ChJSZXF1ZXN0SW5pdGlhbFN5bmMSHQoKcmVxdWVzdF9pZBgBIAEoCVIJcmVxdWVzdElkEiQKDn'
    'NvdXJjZV90ZXJtX2lkGAIgASgJUgxzb3VyY2VUZXJtSWQ=');

@$core.Deprecated('Use initialSyncDataDescriptor instead')
const InitialSyncData$json = {
  '1': 'InitialSyncData',
  '2': [
    {'1': 'table_name', '3': 1, '4': 1, '5': 9, '10': 'tableName'},
    {'1': 'records', '3': 2, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'records'},
    {'1': 'batch_number', '3': 3, '4': 1, '5': 5, '10': 'batchNumber'},
    {'1': 'total_batches', '3': 4, '4': 1, '5': 5, '10': 'totalBatches'},
  ],
};

/// Descriptor for `InitialSyncData`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List initialSyncDataDescriptor = $convert.base64Decode(
    'Cg9Jbml0aWFsU3luY0RhdGESHQoKdGFibGVfbmFtZRgBIAEoCVIJdGFibGVOYW1lEjIKB3JlY2'
    '9yZHMYAiADKAsyGC50cHYzLnN5bmMuR2VuZXJpY1JlY29yZFIHcmVjb3JkcxIhCgxiYXRjaF9u'
    'dW1iZXIYAyABKAVSC2JhdGNoTnVtYmVyEiMKDXRvdGFsX2JhdGNoZXMYBCABKAVSDHRvdGFsQm'
    'F0Y2hlcw==');

@$core.Deprecated('Use requestChangesDescriptor instead')
const RequestChanges$json = {
  '1': 'RequestChanges',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'since', '3': 2, '4': 1, '5': 9, '10': 'since'},
    {'1': 'source_term_id', '3': 3, '4': 1, '5': 9, '10': 'sourceTermId'},
  ],
};

/// Descriptor for `RequestChanges`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List requestChangesDescriptor = $convert.base64Decode(
    'Cg5SZXF1ZXN0Q2hhbmdlcxIdCgpyZXF1ZXN0X2lkGAEgASgJUglyZXF1ZXN0SWQSFAoFc2luY2'
    'UYAiABKAlSBXNpbmNlEiQKDnNvdXJjZV90ZXJtX2lkGAMgASgJUgxzb3VyY2VUZXJtSWQ=');

@$core.Deprecated('Use changesResponseDescriptor instead')
const ChangesResponse$json = {
  '1': 'ChangesResponse',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'changes', '3': 2, '4': 3, '5': 11, '6': '.tpv3.sync.ChangeLogEntry', '10': 'changes'},
  ],
};

/// Descriptor for `ChangesResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List changesResponseDescriptor = $convert.base64Decode(
    'Cg9DaGFuZ2VzUmVzcG9uc2USHQoKcmVxdWVzdF9pZBgBIAEoCVIJcmVxdWVzdElkEjMKB2NoYW'
    '5nZXMYAiADKAsyGS50cHYzLnN5bmMuQ2hhbmdlTG9nRW50cnlSB2NoYW5nZXM=');

@$core.Deprecated('Use restoreRequestDescriptor instead')
const RestoreRequest$json = {
  '1': 'RestoreRequest',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'tables', '3': 2, '4': 3, '5': 9, '10': 'tables'},
    {'1': 'rebuild_mirror', '3': 3, '4': 1, '5': 8, '10': 'rebuildMirror'},
    {'1': 'term_id', '3': 4, '4': 1, '5': 9, '10': 'termId'},
    {'1': 'store_id', '3': 5, '4': 1, '5': 9, '10': 'storeId'},
  ],
};

/// Descriptor for `RestoreRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List restoreRequestDescriptor = $convert.base64Decode(
    'Cg5SZXN0b3JlUmVxdWVzdBIdCgpyZXF1ZXN0X2lkGAEgASgJUglyZXF1ZXN0SWQSFgoGdGFibG'
    'VzGAIgAygJUgZ0YWJsZXMSJQoOcmVidWlsZF9taXJyb3IYAyABKAhSDXJlYnVpbGRNaXJyb3IS'
    'FwoHdGVybV9pZBgEIAEoCVIGdGVybUlkEhkKCHN0b3JlX2lkGAUgASgJUgdzdG9yZUlk');

@$core.Deprecated('Use restoreDataDescriptor instead')
const RestoreData$json = {
  '1': 'RestoreData',
  '2': [
    {'1': 'table_name', '3': 1, '4': 1, '5': 9, '10': 'tableName'},
    {'1': 'records', '3': 2, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'records'},
    {'1': 'batch_number', '3': 3, '4': 1, '5': 5, '10': 'batchNumber'},
    {'1': 'total_batches', '3': 4, '4': 1, '5': 5, '10': 'totalBatches'},
  ],
};

/// Descriptor for `RestoreData`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List restoreDataDescriptor = $convert.base64Decode(
    'CgtSZXN0b3JlRGF0YRIdCgp0YWJsZV9uYW1lGAEgASgJUgl0YWJsZU5hbWUSMgoHcmVjb3Jkcx'
    'gCIAMoCzIYLnRwdjMuc3luYy5HZW5lcmljUmVjb3JkUgdyZWNvcmRzEiEKDGJhdGNoX251bWJl'
    'chgDIAEoBVILYmF0Y2hOdW1iZXISIwoNdG90YWxfYmF0Y2hlcxgEIAEoBVIMdG90YWxCYXRjaG'
    'Vz');

@$core.Deprecated('Use restoreCompleteDescriptor instead')
const RestoreComplete$json = {
  '1': 'RestoreComplete',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'total_tables', '3': 2, '4': 1, '5': 5, '10': 'totalTables'},
    {'1': 'total_records', '3': 3, '4': 1, '5': 5, '10': 'totalRecords'},
  ],
};

/// Descriptor for `RestoreComplete`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List restoreCompleteDescriptor = $convert.base64Decode(
    'Cg9SZXN0b3JlQ29tcGxldGUSHQoKcmVxdWVzdF9pZBgBIAEoCVIJcmVxdWVzdElkEiEKDHRvdG'
    'FsX3RhYmxlcxgCIAEoBVILdG90YWxUYWJsZXMSIwoNdG90YWxfcmVjb3JkcxgDIAEoBVIMdG90'
    'YWxSZWNvcmRz');

@$core.Deprecated('Use consistencyRequestDescriptor instead')
const ConsistencyRequest$json = {
  '1': 'ConsistencyRequest',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'tables', '3': 2, '4': 3, '5': 9, '10': 'tables'},
    {'1': 'checksums', '3': 3, '4': 3, '5': 11, '6': '.tpv3.sync.ConsistencyRequest.ChecksumsEntry', '10': 'checksums'},
    {'1': 'source_term_id', '3': 4, '4': 1, '5': 9, '10': 'sourceTermId'},
    {'1': 'source_store_id', '3': 5, '4': 1, '5': 9, '10': 'sourceStoreId'},
  ],
  '3': [ConsistencyRequest_ChecksumsEntry$json],
};

@$core.Deprecated('Use consistencyRequestDescriptor instead')
const ConsistencyRequest_ChecksumsEntry$json = {
  '1': 'ChecksumsEntry',
  '2': [
    {'1': 'key', '3': 1, '4': 1, '5': 9, '10': 'key'},
    {'1': 'value', '3': 2, '4': 1, '5': 11, '6': '.tpv3.sync.TableChecksum', '10': 'value'},
  ],
  '7': {'7': true},
};

/// Descriptor for `ConsistencyRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List consistencyRequestDescriptor = $convert.base64Decode(
    'ChJDb25zaXN0ZW5jeVJlcXVlc3QSHQoKcmVxdWVzdF9pZBgBIAEoCVIJcmVxdWVzdElkEhYKBn'
    'RhYmxlcxgCIAMoCVIGdGFibGVzEkoKCWNoZWNrc3VtcxgDIAMoCzIsLnRwdjMuc3luYy5Db25z'
    'aXN0ZW5jeVJlcXVlc3QuQ2hlY2tzdW1zRW50cnlSCWNoZWNrc3VtcxIkCg5zb3VyY2VfdGVybV'
    '9pZBgEIAEoCVIMc291cmNlVGVybUlkEiYKD3NvdXJjZV9zdG9yZV9pZBgFIAEoCVINc291cmNl'
    'U3RvcmVJZBpWCg5DaGVja3N1bXNFbnRyeRIQCgNrZXkYASABKAlSA2tleRIuCgV2YWx1ZRgCIA'
    'EoCzIYLnRwdjMuc3luYy5UYWJsZUNoZWNrc3VtUgV2YWx1ZToCOAE=');

@$core.Deprecated('Use tableChecksumDescriptor instead')
const TableChecksum$json = {
  '1': 'TableChecksum',
  '2': [
    {'1': 'count', '3': 1, '4': 1, '5': 5, '10': 'count'},
    {'1': 'checksum', '3': 2, '4': 1, '5': 9, '10': 'checksum'},
    {'1': 'max_id', '3': 3, '4': 1, '5': 5, '10': 'maxId'},
  ],
};

/// Descriptor for `TableChecksum`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List tableChecksumDescriptor = $convert.base64Decode(
    'Cg1UYWJsZUNoZWNrc3VtEhQKBWNvdW50GAEgASgFUgVjb3VudBIaCghjaGVja3N1bRgCIAEoCV'
    'IIY2hlY2tzdW0SFQoGbWF4X2lkGAMgASgFUgVtYXhJZA==');

@$core.Deprecated('Use consistencyResponseDescriptor instead')
const ConsistencyResponse$json = {
  '1': 'ConsistencyResponse',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'mismatched_tables', '3': 2, '4': 3, '5': 9, '10': 'mismatchedTables'},
    {'1': 'server_checksums', '3': 3, '4': 3, '5': 11, '6': '.tpv3.sync.ConsistencyResponse.ServerChecksumsEntry', '10': 'serverChecksums'},
  ],
  '3': [ConsistencyResponse_ServerChecksumsEntry$json],
};

@$core.Deprecated('Use consistencyResponseDescriptor instead')
const ConsistencyResponse_ServerChecksumsEntry$json = {
  '1': 'ServerChecksumsEntry',
  '2': [
    {'1': 'key', '3': 1, '4': 1, '5': 9, '10': 'key'},
    {'1': 'value', '3': 2, '4': 1, '5': 11, '6': '.tpv3.sync.TableChecksum', '10': 'value'},
  ],
  '7': {'7': true},
};

/// Descriptor for `ConsistencyResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List consistencyResponseDescriptor = $convert.base64Decode(
    'ChNDb25zaXN0ZW5jeVJlc3BvbnNlEh0KCnJlcXVlc3RfaWQYASABKAlSCXJlcXVlc3RJZBIrCh'
    'FtaXNtYXRjaGVkX3RhYmxlcxgCIAMoCVIQbWlzbWF0Y2hlZFRhYmxlcxJeChBzZXJ2ZXJfY2hl'
    'Y2tzdW1zGAMgAygLMjMudHB2My5zeW5jLkNvbnNpc3RlbmN5UmVzcG9uc2UuU2VydmVyQ2hlY2'
    'tzdW1zRW50cnlSD3NlcnZlckNoZWNrc3VtcxpcChRTZXJ2ZXJDaGVja3N1bXNFbnRyeRIQCgNr'
    'ZXkYASABKAlSA2tleRIuCgV2YWx1ZRgCIAEoCzIYLnRwdjMuc3luYy5UYWJsZUNoZWNrc3VtUg'
    'V2YWx1ZToCOAE=');

@$core.Deprecated('Use migrationSyncDescriptor instead')
const MigrationSync$json = {
  '1': 'MigrationSync',
  '2': [
    {'1': 'migrations', '3': 1, '4': 3, '5': 11, '6': '.tpv3.sync.MigrationEntry', '10': 'migrations'},
    {'1': 'term_id', '3': 2, '4': 1, '5': 9, '10': 'termId'},
    {'1': 'store_id', '3': 3, '4': 1, '5': 9, '10': 'storeId'},
  ],
};

/// Descriptor for `MigrationSync`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List migrationSyncDescriptor = $convert.base64Decode(
    'Cg1NaWdyYXRpb25TeW5jEjkKCm1pZ3JhdGlvbnMYASADKAsyGS50cHYzLnN5bmMuTWlncmF0aW'
    '9uRW50cnlSCm1pZ3JhdGlvbnMSFwoHdGVybV9pZBgCIAEoCVIGdGVybUlkEhkKCHN0b3JlX2lk'
    'GAMgASgJUgdzdG9yZUlk');

@$core.Deprecated('Use migrationEntryDescriptor instead')
const MigrationEntry$json = {
  '1': 'MigrationEntry',
  '2': [
    {'1': 'version', '3': 1, '4': 1, '5': 5, '10': 'version'},
    {'1': 'description', '3': 2, '4': 1, '5': 9, '10': 'description'},
    {'1': 'sql', '3': 3, '4': 1, '5': 9, '10': 'sql'},
  ],
};

/// Descriptor for `MigrationEntry`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List migrationEntryDescriptor = $convert.base64Decode(
    'Cg5NaWdyYXRpb25FbnRyeRIYCgd2ZXJzaW9uGAEgASgFUgd2ZXJzaW9uEiAKC2Rlc2NyaXB0aW'
    '9uGAIgASgJUgtkZXNjcmlwdGlvbhIQCgNzcWwYAyABKAlSA3NxbA==');

@$core.Deprecated('Use kdsStatusChangeDescriptor instead')
const KdsStatusChange$json = {
  '1': 'KdsStatusChange',
  '2': [
    {'1': 'table_id', '3': 1, '4': 1, '5': 5, '10': 'tableId'},
    {'1': 'article_ids', '3': 2, '4': 3, '5': 5, '10': 'articleIds'},
    {'1': 'new_status_id', '3': 3, '4': 1, '5': 5, '10': 'newStatusId'},
    {'1': 'source_term_id', '3': 4, '4': 1, '5': 9, '10': 'sourceTermId'},
    {'1': 'menu_plate_updates', '3': 5, '4': 3, '5': 9, '10': 'menuPlateUpdates'},
  ],
};

/// Descriptor for `KdsStatusChange`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List kdsStatusChangeDescriptor = $convert.base64Decode(
    'Cg9LZHNTdGF0dXNDaGFuZ2USGQoIdGFibGVfaWQYASABKAVSB3RhYmxlSWQSHwoLYXJ0aWNsZV'
    '9pZHMYAiADKAVSCmFydGljbGVJZHMSIgoNbmV3X3N0YXR1c19pZBgDIAEoBVILbmV3U3RhdHVz'
    'SWQSJAoOc291cmNlX3Rlcm1faWQYBCABKAlSDHNvdXJjZVRlcm1JZBIsChJtZW51X3BsYXRl'
    'X3VwZGF0ZXMQBSADKAlSEG1lbnVQbGF0ZVVwZGF0ZXM=');

@$core.Deprecated('Use layoutChangedDescriptor instead')
const LayoutChanged$json = {
  '1': 'LayoutChanged',
  '2': [
    {'1': 'layout_id', '3': 1, '4': 1, '5': 5, '10': 'layoutId'},
    {'1': 'layout', '3': 2, '4': 1, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'layout'},
    {'1': 'action', '3': 3, '4': 1, '5': 9, '10': 'action'},
    {'1': 'from_term_id', '3': 4, '4': 1, '5': 9, '10': 'fromTermId'},
    {'1': 'new_tables', '3': 5, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'newTables'},
    {'1': 'deleted_table_ids', '3': 6, '4': 3, '5': 5, '10': 'deletedTableIds'},
  ],
};

/// Descriptor for `LayoutChanged`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List layoutChangedDescriptor = $convert.base64Decode(
    'Cg1MYXlvdXRDaGFuZ2VkEhsKCWxheW91dF9pZBgBIAEoBVIIbGF5b3V0SWQSMAoGbGF5b3V0GA'
    'IgASgLMhgudHB2My5zeW5jLkdlbmVyaWNSZWNvcmRSBmxheW91dBIWCgZhY3Rpb24YAyABKAlS'
    'BmFjdGlvbhIgCgxmcm9tX3Rlcm1faWQYBCABKAlSCmZyb21UZXJtSWQSNwoKbmV3X3RhYmxlcx'
    'gFIAMoCzIYLnRwdjMuc3luYy5HZW5lcmljUmVjb3JkUgluZXdUYWJsZXMSKgoRZGVsZXRlZF90'
    'YWJsZV9pZHMYBiADKAVSD2RlbGV0ZWRUYWJsZUlkcw==');

@$core.Deprecated('Use diningAreaChangedDescriptor instead')
const DiningAreaChanged$json = {
  '1': 'DiningAreaChanged',
  '2': [
    {'1': 'area_id', '3': 1, '4': 1, '5': 5, '10': 'areaId'},
    {'1': 'area', '3': 2, '4': 1, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'area'},
    {'1': 'action', '3': 3, '4': 1, '5': 9, '10': 'action'},
    {'1': 'from_term_id', '3': 4, '4': 1, '5': 9, '10': 'fromTermId'},
  ],
};

/// Descriptor for `DiningAreaChanged`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List diningAreaChangedDescriptor = $convert.base64Decode(
    'ChFEaW5pbmdBcmVhQ2hhbmdlZBIXCgdhcmVhX2lkGAEgASgFUgZhcmVhSWQSLAoEYXJlYRgCIA'
    'EoCzIYLnRwdjMuc3luYy5HZW5lcmljUmVjb3JkUgRhcmVhEhYKBmFjdGlvbhgDIAEoCVIGYWN0'
    'aW9uEiAKDGZyb21fdGVybV9pZBgEIAEoCVIKZnJvbVRlcm1JZA==');

@$core.Deprecated('Use requestAllLayoutsDescriptor instead')
const RequestAllLayouts$json = {
  '1': 'RequestAllLayouts',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'requesting_term_id', '3': 2, '4': 1, '5': 9, '10': 'requestingTermId'},
  ],
};

/// Descriptor for `RequestAllLayouts`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List requestAllLayoutsDescriptor = $convert.base64Decode(
    'ChFSZXF1ZXN0QWxsTGF5b3V0cxIdCgpyZXF1ZXN0X2lkGAEgASgJUglyZXF1ZXN0SWQSLAoScm'
    'VxdWVzdGluZ190ZXJtX2lkGAIgASgJUhByZXF1ZXN0aW5nVGVybUlk');

@$core.Deprecated('Use layoutsResponseDescriptor instead')
const LayoutsResponse$json = {
  '1': 'LayoutsResponse',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'layouts', '3': 2, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'layouts'},
  ],
};

/// Descriptor for `LayoutsResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List layoutsResponseDescriptor = $convert.base64Decode(
    'Cg9MYXlvdXRzUmVzcG9uc2USHQoKcmVxdWVzdF9pZBgBIAEoCVIJcmVxdWVzdElkEjIKB2xheW'
    '91dHMYAiADKAsyGC50cHYzLnN5bmMuR2VuZXJpY1JlY29yZFIHbGF5b3V0cw==');

@$core.Deprecated('Use requestAllTablesDescriptor instead')
const RequestAllTables$json = {
  '1': 'RequestAllTables',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'requesting_term_id', '3': 2, '4': 1, '5': 9, '10': 'requestingTermId'},
  ],
};

/// Descriptor for `RequestAllTables`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List requestAllTablesDescriptor = $convert.base64Decode(
    'ChBSZXF1ZXN0QWxsVGFibGVzEh0KCnJlcXVlc3RfaWQYASABKAlSCXJlcXVlc3RJZBIsChJyZX'
    'F1ZXN0aW5nX3Rlcm1faWQYAiABKAlSEHJlcXVlc3RpbmdUZXJtSWQ=');

@$core.Deprecated('Use tablesResponseDescriptor instead')
const TablesResponse$json = {
  '1': 'TablesResponse',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'tables', '3': 2, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'tables'},
  ],
};

/// Descriptor for `TablesResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List tablesResponseDescriptor = $convert.base64Decode(
    'Cg5UYWJsZXNSZXNwb25zZRIdCgpyZXF1ZXN0X2lkGAEgASgJUglyZXF1ZXN0SWQSMAoGdGFibG'
    'VzGAIgAygLMhgudHB2My5zeW5jLkdlbmVyaWNSZWNvcmRSBnRhYmxlcw==');

@$core.Deprecated('Use requestAllDiningAreasDescriptor instead')
const RequestAllDiningAreas$json = {
  '1': 'RequestAllDiningAreas',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'requesting_term_id', '3': 2, '4': 1, '5': 9, '10': 'requestingTermId'},
  ],
};

/// Descriptor for `RequestAllDiningAreas`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List requestAllDiningAreasDescriptor = $convert.base64Decode(
    'ChVSZXF1ZXN0QWxsRGluaW5nQXJlYXMSHQoKcmVxdWVzdF9pZBgBIAEoCVIJcmVxdWVzdElkEi'
    'wKEnJlcXVlc3RpbmdfdGVybV9pZBgCIAEoCVIQcmVxdWVzdGluZ1Rlcm1JZA==');

@$core.Deprecated('Use diningAreasResponseDescriptor instead')
const DiningAreasResponse$json = {
  '1': 'DiningAreasResponse',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'dining_areas', '3': 2, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'diningAreas'},
  ],
};

/// Descriptor for `DiningAreasResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List diningAreasResponseDescriptor = $convert.base64Decode(
    'ChNEaW5pbmdBcmVhc1Jlc3BvbnNlEh0KCnJlcXVlc3RfaWQYASABKAlSCXJlcXVlc3RJZBI7Cg'
    'xkaW5pbmdfYXJlYXMYAiADKAsyGC50cHYzLnN5bmMuR2VuZXJpY1JlY29yZFILZGluaW5nQXJl'
    'YXM=');

@$core.Deprecated('Use printKitchenTicketDescriptor instead')
const PrintKitchenTicket$json = {
  '1': 'PrintKitchenTicket',
  '2': [
    {'1': 'table_number', '3': 1, '4': 1, '5': 5, '10': 'tableNumber'},
    {'1': 'table_name', '3': 2, '4': 1, '5': 9, '10': 'tableName'},
    {'1': 'operator_name', '3': 3, '4': 1, '5': 9, '10': 'operatorName'},
    {'1': 'parent_table_id', '3': 4, '4': 1, '5': 5, '10': 'parentTableId'},
    {'1': 'subtable_number', '3': 5, '4': 1, '5': 5, '10': 'subtableNumber'},
    {'1': 'articles', '3': 6, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'articles'},
    {'1': 'is_cancellation', '3': 7, '4': 1, '5': 8, '10': 'isCancellation'},
    {'1': 'source_term_id', '3': 8, '4': 1, '5': 9, '10': 'sourceTermId'},
  ],
};

/// Descriptor for `PrintKitchenTicket`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List printKitchenTicketDescriptor = $convert.base64Decode(
    'ChJQcmludEtpdGNoZW5UaWNrZXQSIQoMdGFibGVfbnVtYmVyGAEgASgFUgt0YWJsZU51bWJlch'
    'IdCgp0YWJsZV9uYW1lGAIgASgJUgl0YWJsZU5hbWUSIwoNb3BlcmF0b3JfbmFtZRgDIAEoCVIM'
    'b3BlcmF0b3JOYW1lEiYKD3BhcmVudF90YWJsZV9pZBgEIAEoBVINcGFyZW50VGFibGVJZBInCg'
    '9zdWJ0YWJsZV9udW1iZXIYBSABKAVSDnN1YnRhYmxlTnVtYmVyEjQKCGFydGljbGVzGAYgAygL'
    'MhgudHB2My5zeW5jLkdlbmVyaWNSZWNvcmRSCGFydGljbGVzEicKD2lzX2NhbmNlbGxhdGlvbh'
    'gHIAEoCFIOaXNDYW5jZWxsYXRpb24SJAoOc291cmNlX3Rlcm1faWQYCCABKAlSDHNvdXJjZVRl'
    'cm1JZA==');

@$core.Deprecated('Use reprintInvoiceDescriptor instead')
const ReprintInvoice$json = {
  '1': 'ReprintInvoice',
  '2': [
    {'1': 'invoice_number', '3': 1, '4': 1, '5': 9, '10': 'invoiceNumber'},
    {'1': 'source_term_id', '3': 2, '4': 1, '5': 9, '10': 'sourceTermId'},
  ],
};

/// Descriptor for `ReprintInvoice`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List reprintInvoiceDescriptor = $convert.base64Decode(
    'Cg5SZXByaW50SW52b2ljZRIlCg5pbnZvaWNlX251bWJlchgBIAEoCVINaW52b2ljZU51bWJlch'
    'IkCg5zb3VyY2VfdGVybV9pZBgCIAEoCVIMc291cmNlVGVybUlk');

@$core.Deprecated('Use printProformaDescriptor instead')
const PrintProforma$json = {
  '1': 'PrintProforma',
  '2': [
    {'1': 'table_id', '3': 1, '4': 1, '5': 5, '10': 'tableId'},
    {'1': 'source_term_id', '3': 2, '4': 1, '5': 9, '10': 'sourceTermId'},
  ],
};

/// Descriptor for `PrintProforma`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List printProformaDescriptor = $convert.base64Decode(
    'Cg1QcmludFByb2Zvcm1hEhkKCHRhYmxlX2lkGAEgASgFUgd0YWJsZUlkEiQKDnNvdXJjZV90ZX'
    'JtX2lkGAIgASgJUgxzb3VyY2VUZXJtSWQ=');

@$core.Deprecated('Use requestInvoiceNumberDescriptor instead')
const RequestInvoiceNumber$json = {
  '1': 'RequestInvoiceNumber',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'invoice_type', '3': 2, '4': 1, '5': 9, '10': 'invoiceType'},
    {'1': 'series', '3': 3, '4': 1, '5': 9, '10': 'series'},
    {'1': 'requesting_term_id', '3': 4, '4': 1, '5': 9, '10': 'requestingTermId'},
  ],
};

/// Descriptor for `RequestInvoiceNumber`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List requestInvoiceNumberDescriptor = $convert.base64Decode(
    'ChRSZXF1ZXN0SW52b2ljZU51bWJlchIdCgpyZXF1ZXN0X2lkGAEgASgJUglyZXF1ZXN0SWQSIQ'
    'oMaW52b2ljZV90eXBlGAIgASgJUgtpbnZvaWNlVHlwZRIWCgZzZXJpZXMYAyABKAlSBnNlcmll'
    'cxIsChJyZXF1ZXN0aW5nX3Rlcm1faWQYBCABKAlSEHJlcXVlc3RpbmdUZXJtSWQ=');

@$core.Deprecated('Use invoiceNumberResponseDescriptor instead')
const InvoiceNumberResponse$json = {
  '1': 'InvoiceNumberResponse',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'invoice_number', '3': 2, '4': 1, '5': 9, '10': 'invoiceNumber'},
    {'1': 'next_number', '3': 3, '4': 1, '5': 5, '10': 'nextNumber'},
  ],
};

/// Descriptor for `InvoiceNumberResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List invoiceNumberResponseDescriptor = $convert.base64Decode(
    'ChVJbnZvaWNlTnVtYmVyUmVzcG9uc2USHQoKcmVxdWVzdF9pZBgBIAEoCVIJcmVxdWVzdElkEi'
    'UKDmludm9pY2VfbnVtYmVyGAIgASgJUg1pbnZvaWNlTnVtYmVyEh8KC25leHRfbnVtYmVyGAMg'
    'ASgFUgpuZXh0TnVtYmVy');

@$core.Deprecated('Use requestAllTableStatesDescriptor instead')
const RequestAllTableStates$json = {
  '1': 'RequestAllTableStates',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'requesting_term_id', '3': 2, '4': 1, '5': 9, '10': 'requestingTermId'},
  ],
};

/// Descriptor for `RequestAllTableStates`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List requestAllTableStatesDescriptor = $convert.base64Decode(
    'ChVSZXF1ZXN0QWxsVGFibGVTdGF0ZXMSHQoKcmVxdWVzdF9pZBgBIAEoCVIJcmVxdWVzdElkEi'
    'wKEnJlcXVlc3RpbmdfdGVybV9pZBgCIAEoCVIQcmVxdWVzdGluZ1Rlcm1JZA==');

@$core.Deprecated('Use tableStatesResponseDescriptor instead')
const TableStatesResponse$json = {
  '1': 'TableStatesResponse',
  '2': [
    {'1': 'request_id', '3': 1, '4': 1, '5': 9, '10': 'requestId'},
    {'1': 'table_states', '3': 2, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'tableStates'},
    {'1': 'subtables', '3': 3, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'subtables'},
  ],
};

/// Descriptor for `TableStatesResponse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List tableStatesResponseDescriptor = $convert.base64Decode(
    'ChNUYWJsZVN0YXRlc1Jlc3BvbnNlEh0KCnJlcXVlc3RfaWQYASABKAlSCXJlcXVlc3RJZBI7Cg'
    'x0YWJsZV9zdGF0ZXMYAiADKAsyGC50cHYzLnN5bmMuR2VuZXJpY1JlY29yZFILdGFibGVTdGF0'
    'ZXMSNgoJc3VidGFibGVzGAMgAygLMhgudHB2My5zeW5jLkdlbmVyaWNSZWNvcmRSCXN1YnRhYm'
    'xlcw==');

@$core.Deprecated('Use paymentStateChangedDescriptor instead')
const PaymentStateChanged$json = {
  '1': 'PaymentStateChanged',
  '2': [
    {'1': 'table_number', '3': 1, '4': 1, '5': 5, '10': 'tableNumber'},
    {'1': 'payment_state', '3': 2, '4': 1, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'paymentState'},
    {'1': 'source_term_id', '3': 3, '4': 1, '5': 9, '10': 'sourceTermId'},
  ],
};

/// Descriptor for `PaymentStateChanged`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List paymentStateChangedDescriptor = $convert.base64Decode(
    'ChNQYXltZW50U3RhdGVDaGFuZ2VkEiEKDHRhYmxlX251bWJlchgBIAEoBVILdGFibGVOdW1iZX'
    'ISPQoNcGF5bWVudF9zdGF0ZRgCIAEoCzIYLnRwdjMuc3luYy5HZW5lcmljUmVjb3JkUgxwYXlt'
    'ZW50U3RhdGUSJAoOc291cmNlX3Rlcm1faWQYAyABKAlSDHNvdXJjZVRlcm1JZA==');

@$core.Deprecated('Use systemEventDescriptor instead')
const SystemEvent$json = {
  '1': 'SystemEvent',
  '2': [
    {'1': 'event_type', '3': 1, '4': 1, '5': 9, '10': 'eventType'},
    {'1': 'data', '3': 2, '4': 1, '5': 11, '6': '.tpv3.sync.GenericRecord', '10': 'data'},
  ],
};

/// Descriptor for `SystemEvent`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List systemEventDescriptor = $convert.base64Decode(
    'CgtTeXN0ZW1FdmVudBIdCgpldmVudF90eXBlGAEgASgJUglldmVudFR5cGUSLAoEZGF0YRgCIA'
    'EoCzIYLnRwdjMuc3luYy5HZW5lcmljUmVjb3JkUgRkYXRh');

@$core.Deprecated('Use genericRecordDescriptor instead')
const GenericRecord$json = {
  '1': 'GenericRecord',
  '2': [
    {'1': 'fields', '3': 1, '4': 3, '5': 11, '6': '.tpv3.sync.GenericRecord.FieldsEntry', '10': 'fields'},
  ],
  '3': [GenericRecord_FieldsEntry$json],
};

@$core.Deprecated('Use genericRecordDescriptor instead')
const GenericRecord_FieldsEntry$json = {
  '1': 'FieldsEntry',
  '2': [
    {'1': 'key', '3': 1, '4': 1, '5': 9, '10': 'key'},
    {'1': 'value', '3': 2, '4': 1, '5': 9, '10': 'value'},
  ],
  '7': {'7': true},
};

/// Descriptor for `GenericRecord`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List genericRecordDescriptor = $convert.base64Decode(
    'Cg1HZW5lcmljUmVjb3JkEjwKBmZpZWxkcxgBIAMoCzIkLnRwdjMuc3luYy5HZW5lcmljUmVjb3'
    'JkLkZpZWxkc0VudHJ5UgZmaWVsZHMaOQoLRmllbGRzRW50cnkSEAoDa2V5GAEgASgJUgNrZXkS'
    'FAoFdmFsdWUYAiABKAlSBXZhbHVlOgI4AQ==');
