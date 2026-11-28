//
//  Generated code. Do not modify.
//  source: sync_messages.proto
//
// @dart = 2.12

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_final_fields
// ignore_for_file: unnecessary_import, unnecessary_this, unused_import

import 'dart:core' as $core;

import 'package:fixnum/fixnum.dart' as $fixnum;
import 'package:protobuf/protobuf.dart' as $pb;

enum SyncEnvelope_Payload {
  ping, 
  pong, 
  heartbeat, 
  heartbeatAck, 
  tableStateChanged, 
  lockTable, 
  unlockTable, 
  orderChange, 
  saleCreated, 
  articleChanged, 
  dataSync, 
  dataSyncAck, 
  initialSyncUpload, 
  requestInitialSync, 
  initialSyncData, 
  requestChanges, 
  changesResponse, 
  restoreRequest, 
  restoreData, 
  restoreComplete, 
  consistencyRequest, 
  consistencyResponse, 
  migrationSync, 
  kdsStatusChange, 
  layoutChanged, 
  diningAreaChanged, 
  requestAllLayouts, 
  layoutsResponse, 
  requestAllTables, 
  tablesResponse, 
  requestAllDiningAreas, 
  diningAreasResponse, 
  printKitchenTicket, 
  reprintInvoice, 
  printProforma, 
  requestInvoiceNumber, 
  invoiceNumberResponse, 
  requestAllTableStates, 
  tableStatesResponse, 
  paymentStateChanged, 
  systemEvent, 
  notSet
}

/// / Top-level wire format for all sync messages.
/// / The receiver inspects `type` and then reads the appropriate `oneof` field.
class SyncEnvelope extends $pb.GeneratedMessage {
  factory SyncEnvelope({
    $core.int? protocolVersion,
    $core.String? type,
    $core.String? messageId,
    $fixnum.Int64? timestampMs,
    $core.String? sourceTermId,
    $core.String? sourceStoreId,
    Ping? ping,
    Pong? pong,
    Heartbeat? heartbeat,
    HeartbeatAck? heartbeatAck,
    TableStateChanged? tableStateChanged,
    LockTableRequest? lockTable,
    UnlockTableRequest? unlockTable,
    OrderChange? orderChange,
    SaleCreated? saleCreated,
    ArticleChanged? articleChanged,
    DataSync? dataSync,
    DataSyncAck? dataSyncAck,
    InitialSyncUpload? initialSyncUpload,
    RequestInitialSync? requestInitialSync,
    InitialSyncData? initialSyncData,
    RequestChanges? requestChanges,
    ChangesResponse? changesResponse,
    RestoreRequest? restoreRequest,
    RestoreData? restoreData,
    RestoreComplete? restoreComplete,
    ConsistencyRequest? consistencyRequest,
    ConsistencyResponse? consistencyResponse,
    MigrationSync? migrationSync,
    KdsStatusChange? kdsStatusChange,
    LayoutChanged? layoutChanged,
    DiningAreaChanged? diningAreaChanged,
    RequestAllLayouts? requestAllLayouts,
    LayoutsResponse? layoutsResponse,
    RequestAllTables? requestAllTables,
    TablesResponse? tablesResponse,
    RequestAllDiningAreas? requestAllDiningAreas,
    DiningAreasResponse? diningAreasResponse,
    PrintKitchenTicket? printKitchenTicket,
    ReprintInvoice? reprintInvoice,
    PrintProforma? printProforma,
    RequestInvoiceNumber? requestInvoiceNumber,
    InvoiceNumberResponse? invoiceNumberResponse,
    RequestAllTableStates? requestAllTableStates,
    TableStatesResponse? tableStatesResponse,
    PaymentStateChanged? paymentStateChanged,
    SystemEvent? systemEvent,
  }) {
    final $result = create();
    if (protocolVersion != null) {
      $result.protocolVersion = protocolVersion;
    }
    if (type != null) {
      $result.type = type;
    }
    if (messageId != null) {
      $result.messageId = messageId;
    }
    if (timestampMs != null) {
      $result.timestampMs = timestampMs;
    }
    if (sourceTermId != null) {
      $result.sourceTermId = sourceTermId;
    }
    if (sourceStoreId != null) {
      $result.sourceStoreId = sourceStoreId;
    }
    if (ping != null) {
      $result.ping = ping;
    }
    if (pong != null) {
      $result.pong = pong;
    }
    if (heartbeat != null) {
      $result.heartbeat = heartbeat;
    }
    if (heartbeatAck != null) {
      $result.heartbeatAck = heartbeatAck;
    }
    if (tableStateChanged != null) {
      $result.tableStateChanged = tableStateChanged;
    }
    if (lockTable != null) {
      $result.lockTable = lockTable;
    }
    if (unlockTable != null) {
      $result.unlockTable = unlockTable;
    }
    if (orderChange != null) {
      $result.orderChange = orderChange;
    }
    if (saleCreated != null) {
      $result.saleCreated = saleCreated;
    }
    if (articleChanged != null) {
      $result.articleChanged = articleChanged;
    }
    if (dataSync != null) {
      $result.dataSync = dataSync;
    }
    if (dataSyncAck != null) {
      $result.dataSyncAck = dataSyncAck;
    }
    if (initialSyncUpload != null) {
      $result.initialSyncUpload = initialSyncUpload;
    }
    if (requestInitialSync != null) {
      $result.requestInitialSync = requestInitialSync;
    }
    if (initialSyncData != null) {
      $result.initialSyncData = initialSyncData;
    }
    if (requestChanges != null) {
      $result.requestChanges = requestChanges;
    }
    if (changesResponse != null) {
      $result.changesResponse = changesResponse;
    }
    if (restoreRequest != null) {
      $result.restoreRequest = restoreRequest;
    }
    if (restoreData != null) {
      $result.restoreData = restoreData;
    }
    if (restoreComplete != null) {
      $result.restoreComplete = restoreComplete;
    }
    if (consistencyRequest != null) {
      $result.consistencyRequest = consistencyRequest;
    }
    if (consistencyResponse != null) {
      $result.consistencyResponse = consistencyResponse;
    }
    if (migrationSync != null) {
      $result.migrationSync = migrationSync;
    }
    if (kdsStatusChange != null) {
      $result.kdsStatusChange = kdsStatusChange;
    }
    if (layoutChanged != null) {
      $result.layoutChanged = layoutChanged;
    }
    if (diningAreaChanged != null) {
      $result.diningAreaChanged = diningAreaChanged;
    }
    if (requestAllLayouts != null) {
      $result.requestAllLayouts = requestAllLayouts;
    }
    if (layoutsResponse != null) {
      $result.layoutsResponse = layoutsResponse;
    }
    if (requestAllTables != null) {
      $result.requestAllTables = requestAllTables;
    }
    if (tablesResponse != null) {
      $result.tablesResponse = tablesResponse;
    }
    if (requestAllDiningAreas != null) {
      $result.requestAllDiningAreas = requestAllDiningAreas;
    }
    if (diningAreasResponse != null) {
      $result.diningAreasResponse = diningAreasResponse;
    }
    if (printKitchenTicket != null) {
      $result.printKitchenTicket = printKitchenTicket;
    }
    if (reprintInvoice != null) {
      $result.reprintInvoice = reprintInvoice;
    }
    if (printProforma != null) {
      $result.printProforma = printProforma;
    }
    if (requestInvoiceNumber != null) {
      $result.requestInvoiceNumber = requestInvoiceNumber;
    }
    if (invoiceNumberResponse != null) {
      $result.invoiceNumberResponse = invoiceNumberResponse;
    }
    if (requestAllTableStates != null) {
      $result.requestAllTableStates = requestAllTableStates;
    }
    if (tableStatesResponse != null) {
      $result.tableStatesResponse = tableStatesResponse;
    }
    if (paymentStateChanged != null) {
      $result.paymentStateChanged = paymentStateChanged;
    }
    if (systemEvent != null) {
      $result.systemEvent = systemEvent;
    }
    return $result;
  }
  SyncEnvelope._() : super();
  factory SyncEnvelope.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory SyncEnvelope.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static const $core.Map<$core.int, SyncEnvelope_Payload> _SyncEnvelope_PayloadByTag = {
    10 : SyncEnvelope_Payload.ping,
    11 : SyncEnvelope_Payload.pong,
    12 : SyncEnvelope_Payload.heartbeat,
    13 : SyncEnvelope_Payload.heartbeatAck,
    20 : SyncEnvelope_Payload.tableStateChanged,
    21 : SyncEnvelope_Payload.lockTable,
    22 : SyncEnvelope_Payload.unlockTable,
    30 : SyncEnvelope_Payload.orderChange,
    31 : SyncEnvelope_Payload.saleCreated,
    32 : SyncEnvelope_Payload.articleChanged,
    40 : SyncEnvelope_Payload.dataSync,
    41 : SyncEnvelope_Payload.dataSyncAck,
    42 : SyncEnvelope_Payload.initialSyncUpload,
    43 : SyncEnvelope_Payload.requestInitialSync,
    44 : SyncEnvelope_Payload.initialSyncData,
    45 : SyncEnvelope_Payload.requestChanges,
    46 : SyncEnvelope_Payload.changesResponse,
    50 : SyncEnvelope_Payload.restoreRequest,
    51 : SyncEnvelope_Payload.restoreData,
    52 : SyncEnvelope_Payload.restoreComplete,
    60 : SyncEnvelope_Payload.consistencyRequest,
    61 : SyncEnvelope_Payload.consistencyResponse,
    62 : SyncEnvelope_Payload.migrationSync,
    70 : SyncEnvelope_Payload.kdsStatusChange,
    80 : SyncEnvelope_Payload.layoutChanged,
    81 : SyncEnvelope_Payload.diningAreaChanged,
    82 : SyncEnvelope_Payload.requestAllLayouts,
    83 : SyncEnvelope_Payload.layoutsResponse,
    84 : SyncEnvelope_Payload.requestAllTables,
    85 : SyncEnvelope_Payload.tablesResponse,
    86 : SyncEnvelope_Payload.requestAllDiningAreas,
    87 : SyncEnvelope_Payload.diningAreasResponse,
    90 : SyncEnvelope_Payload.printKitchenTicket,
    91 : SyncEnvelope_Payload.reprintInvoice,
    92 : SyncEnvelope_Payload.printProforma,
    100 : SyncEnvelope_Payload.requestInvoiceNumber,
    101 : SyncEnvelope_Payload.invoiceNumberResponse,
    110 : SyncEnvelope_Payload.requestAllTableStates,
    111 : SyncEnvelope_Payload.tableStatesResponse,
    120 : SyncEnvelope_Payload.paymentStateChanged,
    130 : SyncEnvelope_Payload.systemEvent,
    0 : SyncEnvelope_Payload.notSet
  };
  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'SyncEnvelope', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..oo(0, [10, 11, 12, 13, 20, 21, 22, 30, 31, 32, 40, 41, 42, 43, 44, 45, 46, 50, 51, 52, 60, 61, 62, 70, 80, 81, 82, 83, 84, 85, 86, 87, 90, 91, 92, 100, 101, 110, 111, 120, 130])
    ..a<$core.int>(1, _omitFieldNames ? '' : 'protocolVersion', $pb.PbFieldType.OU3)
    ..aOS(2, _omitFieldNames ? '' : 'type')
    ..aOS(3, _omitFieldNames ? '' : 'messageId')
    ..aInt64(4, _omitFieldNames ? '' : 'timestampMs')
    ..aOS(5, _omitFieldNames ? '' : 'sourceTermId')
    ..aOS(6, _omitFieldNames ? '' : 'sourceStoreId')
    ..aOM<Ping>(10, _omitFieldNames ? '' : 'ping', subBuilder: Ping.create)
    ..aOM<Pong>(11, _omitFieldNames ? '' : 'pong', subBuilder: Pong.create)
    ..aOM<Heartbeat>(12, _omitFieldNames ? '' : 'heartbeat', subBuilder: Heartbeat.create)
    ..aOM<HeartbeatAck>(13, _omitFieldNames ? '' : 'heartbeatAck', subBuilder: HeartbeatAck.create)
    ..aOM<TableStateChanged>(20, _omitFieldNames ? '' : 'tableStateChanged', subBuilder: TableStateChanged.create)
    ..aOM<LockTableRequest>(21, _omitFieldNames ? '' : 'lockTable', subBuilder: LockTableRequest.create)
    ..aOM<UnlockTableRequest>(22, _omitFieldNames ? '' : 'unlockTable', subBuilder: UnlockTableRequest.create)
    ..aOM<OrderChange>(30, _omitFieldNames ? '' : 'orderChange', subBuilder: OrderChange.create)
    ..aOM<SaleCreated>(31, _omitFieldNames ? '' : 'saleCreated', subBuilder: SaleCreated.create)
    ..aOM<ArticleChanged>(32, _omitFieldNames ? '' : 'articleChanged', subBuilder: ArticleChanged.create)
    ..aOM<DataSync>(40, _omitFieldNames ? '' : 'dataSync', subBuilder: DataSync.create)
    ..aOM<DataSyncAck>(41, _omitFieldNames ? '' : 'dataSyncAck', subBuilder: DataSyncAck.create)
    ..aOM<InitialSyncUpload>(42, _omitFieldNames ? '' : 'initialSyncUpload', subBuilder: InitialSyncUpload.create)
    ..aOM<RequestInitialSync>(43, _omitFieldNames ? '' : 'requestInitialSync', subBuilder: RequestInitialSync.create)
    ..aOM<InitialSyncData>(44, _omitFieldNames ? '' : 'initialSyncData', subBuilder: InitialSyncData.create)
    ..aOM<RequestChanges>(45, _omitFieldNames ? '' : 'requestChanges', subBuilder: RequestChanges.create)
    ..aOM<ChangesResponse>(46, _omitFieldNames ? '' : 'changesResponse', subBuilder: ChangesResponse.create)
    ..aOM<RestoreRequest>(50, _omitFieldNames ? '' : 'restoreRequest', subBuilder: RestoreRequest.create)
    ..aOM<RestoreData>(51, _omitFieldNames ? '' : 'restoreData', subBuilder: RestoreData.create)
    ..aOM<RestoreComplete>(52, _omitFieldNames ? '' : 'restoreComplete', subBuilder: RestoreComplete.create)
    ..aOM<ConsistencyRequest>(60, _omitFieldNames ? '' : 'consistencyRequest', subBuilder: ConsistencyRequest.create)
    ..aOM<ConsistencyResponse>(61, _omitFieldNames ? '' : 'consistencyResponse', subBuilder: ConsistencyResponse.create)
    ..aOM<MigrationSync>(62, _omitFieldNames ? '' : 'migrationSync', subBuilder: MigrationSync.create)
    ..aOM<KdsStatusChange>(70, _omitFieldNames ? '' : 'kdsStatusChange', subBuilder: KdsStatusChange.create)
    ..aOM<LayoutChanged>(80, _omitFieldNames ? '' : 'layoutChanged', subBuilder: LayoutChanged.create)
    ..aOM<DiningAreaChanged>(81, _omitFieldNames ? '' : 'diningAreaChanged', subBuilder: DiningAreaChanged.create)
    ..aOM<RequestAllLayouts>(82, _omitFieldNames ? '' : 'requestAllLayouts', subBuilder: RequestAllLayouts.create)
    ..aOM<LayoutsResponse>(83, _omitFieldNames ? '' : 'layoutsResponse', subBuilder: LayoutsResponse.create)
    ..aOM<RequestAllTables>(84, _omitFieldNames ? '' : 'requestAllTables', subBuilder: RequestAllTables.create)
    ..aOM<TablesResponse>(85, _omitFieldNames ? '' : 'tablesResponse', subBuilder: TablesResponse.create)
    ..aOM<RequestAllDiningAreas>(86, _omitFieldNames ? '' : 'requestAllDiningAreas', subBuilder: RequestAllDiningAreas.create)
    ..aOM<DiningAreasResponse>(87, _omitFieldNames ? '' : 'diningAreasResponse', subBuilder: DiningAreasResponse.create)
    ..aOM<PrintKitchenTicket>(90, _omitFieldNames ? '' : 'printKitchenTicket', subBuilder: PrintKitchenTicket.create)
    ..aOM<ReprintInvoice>(91, _omitFieldNames ? '' : 'reprintInvoice', subBuilder: ReprintInvoice.create)
    ..aOM<PrintProforma>(92, _omitFieldNames ? '' : 'printProforma', subBuilder: PrintProforma.create)
    ..aOM<RequestInvoiceNumber>(100, _omitFieldNames ? '' : 'requestInvoiceNumber', subBuilder: RequestInvoiceNumber.create)
    ..aOM<InvoiceNumberResponse>(101, _omitFieldNames ? '' : 'invoiceNumberResponse', subBuilder: InvoiceNumberResponse.create)
    ..aOM<RequestAllTableStates>(110, _omitFieldNames ? '' : 'requestAllTableStates', subBuilder: RequestAllTableStates.create)
    ..aOM<TableStatesResponse>(111, _omitFieldNames ? '' : 'tableStatesResponse', subBuilder: TableStatesResponse.create)
    ..aOM<PaymentStateChanged>(120, _omitFieldNames ? '' : 'paymentStateChanged', subBuilder: PaymentStateChanged.create)
    ..aOM<SystemEvent>(130, _omitFieldNames ? '' : 'systemEvent', subBuilder: SystemEvent.create)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  SyncEnvelope clone() => SyncEnvelope()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  SyncEnvelope copyWith(void Function(SyncEnvelope) updates) => super.copyWith((message) => updates(message as SyncEnvelope)) as SyncEnvelope;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SyncEnvelope create() => SyncEnvelope._();
  SyncEnvelope createEmptyInstance() => create();
  static $pb.PbList<SyncEnvelope> createRepeated() => $pb.PbList<SyncEnvelope>();
  @$core.pragma('dart2js:noInline')
  static SyncEnvelope getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<SyncEnvelope>(create);
  static SyncEnvelope? _defaultInstance;

  SyncEnvelope_Payload whichPayload() => _SyncEnvelope_PayloadByTag[$_whichOneof(0)]!;
  void clearPayload() => clearField($_whichOneof(0));

  /// / Wire protocol version — allows receiver to reject incompatible messages.
  @$pb.TagNumber(1)
  $core.int get protocolVersion => $_getIZ(0);
  @$pb.TagNumber(1)
  set protocolVersion($core.int v) { $_setUnsignedInt32(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasProtocolVersion() => $_has(0);
  @$pb.TagNumber(1)
  void clearProtocolVersion() => clearField(1);

  /// / Message type discriminator (matches the JSON `type` field).
  @$pb.TagNumber(2)
  $core.String get type => $_getSZ(1);
  @$pb.TagNumber(2)
  set type($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasType() => $_has(1);
  @$pb.TagNumber(2)
  void clearType() => clearField(2);

  /// / Unique message ID for deduplication (UUID).
  @$pb.TagNumber(3)
  $core.String get messageId => $_getSZ(2);
  @$pb.TagNumber(3)
  set messageId($core.String v) { $_setString(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasMessageId() => $_has(2);
  @$pb.TagNumber(3)
  void clearMessageId() => clearField(3);

  /// / Timestamp when the message was created (milliseconds since epoch).
  @$pb.TagNumber(4)
  $fixnum.Int64 get timestampMs => $_getI64(3);
  @$pb.TagNumber(4)
  set timestampMs($fixnum.Int64 v) { $_setInt64(3, v); }
  @$pb.TagNumber(4)
  $core.bool hasTimestampMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearTimestampMs() => clearField(4);

  /// / Origin terminal ID.
  @$pb.TagNumber(5)
  $core.String get sourceTermId => $_getSZ(4);
  @$pb.TagNumber(5)
  set sourceTermId($core.String v) { $_setString(4, v); }
  @$pb.TagNumber(5)
  $core.bool hasSourceTermId() => $_has(4);
  @$pb.TagNumber(5)
  void clearSourceTermId() => clearField(5);

  /// / Origin store ID.
  @$pb.TagNumber(6)
  $core.String get sourceStoreId => $_getSZ(5);
  @$pb.TagNumber(6)
  set sourceStoreId($core.String v) { $_setString(5, v); }
  @$pb.TagNumber(6)
  $core.bool hasSourceStoreId() => $_has(5);
  @$pb.TagNumber(6)
  void clearSourceStoreId() => clearField(6);

  @$pb.TagNumber(10)
  Ping get ping => $_getN(6);
  @$pb.TagNumber(10)
  set ping(Ping v) { setField(10, v); }
  @$pb.TagNumber(10)
  $core.bool hasPing() => $_has(6);
  @$pb.TagNumber(10)
  void clearPing() => clearField(10);
  @$pb.TagNumber(10)
  Ping ensurePing() => $_ensure(6);

  @$pb.TagNumber(11)
  Pong get pong => $_getN(7);
  @$pb.TagNumber(11)
  set pong(Pong v) { setField(11, v); }
  @$pb.TagNumber(11)
  $core.bool hasPong() => $_has(7);
  @$pb.TagNumber(11)
  void clearPong() => clearField(11);
  @$pb.TagNumber(11)
  Pong ensurePong() => $_ensure(7);

  @$pb.TagNumber(12)
  Heartbeat get heartbeat => $_getN(8);
  @$pb.TagNumber(12)
  set heartbeat(Heartbeat v) { setField(12, v); }
  @$pb.TagNumber(12)
  $core.bool hasHeartbeat() => $_has(8);
  @$pb.TagNumber(12)
  void clearHeartbeat() => clearField(12);
  @$pb.TagNumber(12)
  Heartbeat ensureHeartbeat() => $_ensure(8);

  @$pb.TagNumber(13)
  HeartbeatAck get heartbeatAck => $_getN(9);
  @$pb.TagNumber(13)
  set heartbeatAck(HeartbeatAck v) { setField(13, v); }
  @$pb.TagNumber(13)
  $core.bool hasHeartbeatAck() => $_has(9);
  @$pb.TagNumber(13)
  void clearHeartbeatAck() => clearField(13);
  @$pb.TagNumber(13)
  HeartbeatAck ensureHeartbeatAck() => $_ensure(9);

  @$pb.TagNumber(20)
  TableStateChanged get tableStateChanged => $_getN(10);
  @$pb.TagNumber(20)
  set tableStateChanged(TableStateChanged v) { setField(20, v); }
  @$pb.TagNumber(20)
  $core.bool hasTableStateChanged() => $_has(10);
  @$pb.TagNumber(20)
  void clearTableStateChanged() => clearField(20);
  @$pb.TagNumber(20)
  TableStateChanged ensureTableStateChanged() => $_ensure(10);

  @$pb.TagNumber(21)
  LockTableRequest get lockTable => $_getN(11);
  @$pb.TagNumber(21)
  set lockTable(LockTableRequest v) { setField(21, v); }
  @$pb.TagNumber(21)
  $core.bool hasLockTable() => $_has(11);
  @$pb.TagNumber(21)
  void clearLockTable() => clearField(21);
  @$pb.TagNumber(21)
  LockTableRequest ensureLockTable() => $_ensure(11);

  @$pb.TagNumber(22)
  UnlockTableRequest get unlockTable => $_getN(12);
  @$pb.TagNumber(22)
  set unlockTable(UnlockTableRequest v) { setField(22, v); }
  @$pb.TagNumber(22)
  $core.bool hasUnlockTable() => $_has(12);
  @$pb.TagNumber(22)
  void clearUnlockTable() => clearField(22);
  @$pb.TagNumber(22)
  UnlockTableRequest ensureUnlockTable() => $_ensure(12);

  @$pb.TagNumber(30)
  OrderChange get orderChange => $_getN(13);
  @$pb.TagNumber(30)
  set orderChange(OrderChange v) { setField(30, v); }
  @$pb.TagNumber(30)
  $core.bool hasOrderChange() => $_has(13);
  @$pb.TagNumber(30)
  void clearOrderChange() => clearField(30);
  @$pb.TagNumber(30)
  OrderChange ensureOrderChange() => $_ensure(13);

  @$pb.TagNumber(31)
  SaleCreated get saleCreated => $_getN(14);
  @$pb.TagNumber(31)
  set saleCreated(SaleCreated v) { setField(31, v); }
  @$pb.TagNumber(31)
  $core.bool hasSaleCreated() => $_has(14);
  @$pb.TagNumber(31)
  void clearSaleCreated() => clearField(31);
  @$pb.TagNumber(31)
  SaleCreated ensureSaleCreated() => $_ensure(14);

  @$pb.TagNumber(32)
  ArticleChanged get articleChanged => $_getN(15);
  @$pb.TagNumber(32)
  set articleChanged(ArticleChanged v) { setField(32, v); }
  @$pb.TagNumber(32)
  $core.bool hasArticleChanged() => $_has(15);
  @$pb.TagNumber(32)
  void clearArticleChanged() => clearField(32);
  @$pb.TagNumber(32)
  ArticleChanged ensureArticleChanged() => $_ensure(15);

  @$pb.TagNumber(40)
  DataSync get dataSync => $_getN(16);
  @$pb.TagNumber(40)
  set dataSync(DataSync v) { setField(40, v); }
  @$pb.TagNumber(40)
  $core.bool hasDataSync() => $_has(16);
  @$pb.TagNumber(40)
  void clearDataSync() => clearField(40);
  @$pb.TagNumber(40)
  DataSync ensureDataSync() => $_ensure(16);

  @$pb.TagNumber(41)
  DataSyncAck get dataSyncAck => $_getN(17);
  @$pb.TagNumber(41)
  set dataSyncAck(DataSyncAck v) { setField(41, v); }
  @$pb.TagNumber(41)
  $core.bool hasDataSyncAck() => $_has(17);
  @$pb.TagNumber(41)
  void clearDataSyncAck() => clearField(41);
  @$pb.TagNumber(41)
  DataSyncAck ensureDataSyncAck() => $_ensure(17);

  @$pb.TagNumber(42)
  InitialSyncUpload get initialSyncUpload => $_getN(18);
  @$pb.TagNumber(42)
  set initialSyncUpload(InitialSyncUpload v) { setField(42, v); }
  @$pb.TagNumber(42)
  $core.bool hasInitialSyncUpload() => $_has(18);
  @$pb.TagNumber(42)
  void clearInitialSyncUpload() => clearField(42);
  @$pb.TagNumber(42)
  InitialSyncUpload ensureInitialSyncUpload() => $_ensure(18);

  @$pb.TagNumber(43)
  RequestInitialSync get requestInitialSync => $_getN(19);
  @$pb.TagNumber(43)
  set requestInitialSync(RequestInitialSync v) { setField(43, v); }
  @$pb.TagNumber(43)
  $core.bool hasRequestInitialSync() => $_has(19);
  @$pb.TagNumber(43)
  void clearRequestInitialSync() => clearField(43);
  @$pb.TagNumber(43)
  RequestInitialSync ensureRequestInitialSync() => $_ensure(19);

  @$pb.TagNumber(44)
  InitialSyncData get initialSyncData => $_getN(20);
  @$pb.TagNumber(44)
  set initialSyncData(InitialSyncData v) { setField(44, v); }
  @$pb.TagNumber(44)
  $core.bool hasInitialSyncData() => $_has(20);
  @$pb.TagNumber(44)
  void clearInitialSyncData() => clearField(44);
  @$pb.TagNumber(44)
  InitialSyncData ensureInitialSyncData() => $_ensure(20);

  @$pb.TagNumber(45)
  RequestChanges get requestChanges => $_getN(21);
  @$pb.TagNumber(45)
  set requestChanges(RequestChanges v) { setField(45, v); }
  @$pb.TagNumber(45)
  $core.bool hasRequestChanges() => $_has(21);
  @$pb.TagNumber(45)
  void clearRequestChanges() => clearField(45);
  @$pb.TagNumber(45)
  RequestChanges ensureRequestChanges() => $_ensure(21);

  @$pb.TagNumber(46)
  ChangesResponse get changesResponse => $_getN(22);
  @$pb.TagNumber(46)
  set changesResponse(ChangesResponse v) { setField(46, v); }
  @$pb.TagNumber(46)
  $core.bool hasChangesResponse() => $_has(22);
  @$pb.TagNumber(46)
  void clearChangesResponse() => clearField(46);
  @$pb.TagNumber(46)
  ChangesResponse ensureChangesResponse() => $_ensure(22);

  @$pb.TagNumber(50)
  RestoreRequest get restoreRequest => $_getN(23);
  @$pb.TagNumber(50)
  set restoreRequest(RestoreRequest v) { setField(50, v); }
  @$pb.TagNumber(50)
  $core.bool hasRestoreRequest() => $_has(23);
  @$pb.TagNumber(50)
  void clearRestoreRequest() => clearField(50);
  @$pb.TagNumber(50)
  RestoreRequest ensureRestoreRequest() => $_ensure(23);

  @$pb.TagNumber(51)
  RestoreData get restoreData => $_getN(24);
  @$pb.TagNumber(51)
  set restoreData(RestoreData v) { setField(51, v); }
  @$pb.TagNumber(51)
  $core.bool hasRestoreData() => $_has(24);
  @$pb.TagNumber(51)
  void clearRestoreData() => clearField(51);
  @$pb.TagNumber(51)
  RestoreData ensureRestoreData() => $_ensure(24);

  @$pb.TagNumber(52)
  RestoreComplete get restoreComplete => $_getN(25);
  @$pb.TagNumber(52)
  set restoreComplete(RestoreComplete v) { setField(52, v); }
  @$pb.TagNumber(52)
  $core.bool hasRestoreComplete() => $_has(25);
  @$pb.TagNumber(52)
  void clearRestoreComplete() => clearField(52);
  @$pb.TagNumber(52)
  RestoreComplete ensureRestoreComplete() => $_ensure(25);

  @$pb.TagNumber(60)
  ConsistencyRequest get consistencyRequest => $_getN(26);
  @$pb.TagNumber(60)
  set consistencyRequest(ConsistencyRequest v) { setField(60, v); }
  @$pb.TagNumber(60)
  $core.bool hasConsistencyRequest() => $_has(26);
  @$pb.TagNumber(60)
  void clearConsistencyRequest() => clearField(60);
  @$pb.TagNumber(60)
  ConsistencyRequest ensureConsistencyRequest() => $_ensure(26);

  @$pb.TagNumber(61)
  ConsistencyResponse get consistencyResponse => $_getN(27);
  @$pb.TagNumber(61)
  set consistencyResponse(ConsistencyResponse v) { setField(61, v); }
  @$pb.TagNumber(61)
  $core.bool hasConsistencyResponse() => $_has(27);
  @$pb.TagNumber(61)
  void clearConsistencyResponse() => clearField(61);
  @$pb.TagNumber(61)
  ConsistencyResponse ensureConsistencyResponse() => $_ensure(27);

  @$pb.TagNumber(62)
  MigrationSync get migrationSync => $_getN(28);
  @$pb.TagNumber(62)
  set migrationSync(MigrationSync v) { setField(62, v); }
  @$pb.TagNumber(62)
  $core.bool hasMigrationSync() => $_has(28);
  @$pb.TagNumber(62)
  void clearMigrationSync() => clearField(62);
  @$pb.TagNumber(62)
  MigrationSync ensureMigrationSync() => $_ensure(28);

  @$pb.TagNumber(70)
  KdsStatusChange get kdsStatusChange => $_getN(29);
  @$pb.TagNumber(70)
  set kdsStatusChange(KdsStatusChange v) { setField(70, v); }
  @$pb.TagNumber(70)
  $core.bool hasKdsStatusChange() => $_has(29);
  @$pb.TagNumber(70)
  void clearKdsStatusChange() => clearField(70);
  @$pb.TagNumber(70)
  KdsStatusChange ensureKdsStatusChange() => $_ensure(29);

  @$pb.TagNumber(80)
  LayoutChanged get layoutChanged => $_getN(30);
  @$pb.TagNumber(80)
  set layoutChanged(LayoutChanged v) { setField(80, v); }
  @$pb.TagNumber(80)
  $core.bool hasLayoutChanged() => $_has(30);
  @$pb.TagNumber(80)
  void clearLayoutChanged() => clearField(80);
  @$pb.TagNumber(80)
  LayoutChanged ensureLayoutChanged() => $_ensure(30);

  @$pb.TagNumber(81)
  DiningAreaChanged get diningAreaChanged => $_getN(31);
  @$pb.TagNumber(81)
  set diningAreaChanged(DiningAreaChanged v) { setField(81, v); }
  @$pb.TagNumber(81)
  $core.bool hasDiningAreaChanged() => $_has(31);
  @$pb.TagNumber(81)
  void clearDiningAreaChanged() => clearField(81);
  @$pb.TagNumber(81)
  DiningAreaChanged ensureDiningAreaChanged() => $_ensure(31);

  @$pb.TagNumber(82)
  RequestAllLayouts get requestAllLayouts => $_getN(32);
  @$pb.TagNumber(82)
  set requestAllLayouts(RequestAllLayouts v) { setField(82, v); }
  @$pb.TagNumber(82)
  $core.bool hasRequestAllLayouts() => $_has(32);
  @$pb.TagNumber(82)
  void clearRequestAllLayouts() => clearField(82);
  @$pb.TagNumber(82)
  RequestAllLayouts ensureRequestAllLayouts() => $_ensure(32);

  @$pb.TagNumber(83)
  LayoutsResponse get layoutsResponse => $_getN(33);
  @$pb.TagNumber(83)
  set layoutsResponse(LayoutsResponse v) { setField(83, v); }
  @$pb.TagNumber(83)
  $core.bool hasLayoutsResponse() => $_has(33);
  @$pb.TagNumber(83)
  void clearLayoutsResponse() => clearField(83);
  @$pb.TagNumber(83)
  LayoutsResponse ensureLayoutsResponse() => $_ensure(33);

  @$pb.TagNumber(84)
  RequestAllTables get requestAllTables => $_getN(34);
  @$pb.TagNumber(84)
  set requestAllTables(RequestAllTables v) { setField(84, v); }
  @$pb.TagNumber(84)
  $core.bool hasRequestAllTables() => $_has(34);
  @$pb.TagNumber(84)
  void clearRequestAllTables() => clearField(84);
  @$pb.TagNumber(84)
  RequestAllTables ensureRequestAllTables() => $_ensure(34);

  @$pb.TagNumber(85)
  TablesResponse get tablesResponse => $_getN(35);
  @$pb.TagNumber(85)
  set tablesResponse(TablesResponse v) { setField(85, v); }
  @$pb.TagNumber(85)
  $core.bool hasTablesResponse() => $_has(35);
  @$pb.TagNumber(85)
  void clearTablesResponse() => clearField(85);
  @$pb.TagNumber(85)
  TablesResponse ensureTablesResponse() => $_ensure(35);

  @$pb.TagNumber(86)
  RequestAllDiningAreas get requestAllDiningAreas => $_getN(36);
  @$pb.TagNumber(86)
  set requestAllDiningAreas(RequestAllDiningAreas v) { setField(86, v); }
  @$pb.TagNumber(86)
  $core.bool hasRequestAllDiningAreas() => $_has(36);
  @$pb.TagNumber(86)
  void clearRequestAllDiningAreas() => clearField(86);
  @$pb.TagNumber(86)
  RequestAllDiningAreas ensureRequestAllDiningAreas() => $_ensure(36);

  @$pb.TagNumber(87)
  DiningAreasResponse get diningAreasResponse => $_getN(37);
  @$pb.TagNumber(87)
  set diningAreasResponse(DiningAreasResponse v) { setField(87, v); }
  @$pb.TagNumber(87)
  $core.bool hasDiningAreasResponse() => $_has(37);
  @$pb.TagNumber(87)
  void clearDiningAreasResponse() => clearField(87);
  @$pb.TagNumber(87)
  DiningAreasResponse ensureDiningAreasResponse() => $_ensure(37);

  @$pb.TagNumber(90)
  PrintKitchenTicket get printKitchenTicket => $_getN(38);
  @$pb.TagNumber(90)
  set printKitchenTicket(PrintKitchenTicket v) { setField(90, v); }
  @$pb.TagNumber(90)
  $core.bool hasPrintKitchenTicket() => $_has(38);
  @$pb.TagNumber(90)
  void clearPrintKitchenTicket() => clearField(90);
  @$pb.TagNumber(90)
  PrintKitchenTicket ensurePrintKitchenTicket() => $_ensure(38);

  @$pb.TagNumber(91)
  ReprintInvoice get reprintInvoice => $_getN(39);
  @$pb.TagNumber(91)
  set reprintInvoice(ReprintInvoice v) { setField(91, v); }
  @$pb.TagNumber(91)
  $core.bool hasReprintInvoice() => $_has(39);
  @$pb.TagNumber(91)
  void clearReprintInvoice() => clearField(91);
  @$pb.TagNumber(91)
  ReprintInvoice ensureReprintInvoice() => $_ensure(39);

  @$pb.TagNumber(92)
  PrintProforma get printProforma => $_getN(40);
  @$pb.TagNumber(92)
  set printProforma(PrintProforma v) { setField(92, v); }
  @$pb.TagNumber(92)
  $core.bool hasPrintProforma() => $_has(40);
  @$pb.TagNumber(92)
  void clearPrintProforma() => clearField(92);
  @$pb.TagNumber(92)
  PrintProforma ensurePrintProforma() => $_ensure(40);

  @$pb.TagNumber(100)
  RequestInvoiceNumber get requestInvoiceNumber => $_getN(41);
  @$pb.TagNumber(100)
  set requestInvoiceNumber(RequestInvoiceNumber v) { setField(100, v); }
  @$pb.TagNumber(100)
  $core.bool hasRequestInvoiceNumber() => $_has(41);
  @$pb.TagNumber(100)
  void clearRequestInvoiceNumber() => clearField(100);
  @$pb.TagNumber(100)
  RequestInvoiceNumber ensureRequestInvoiceNumber() => $_ensure(41);

  @$pb.TagNumber(101)
  InvoiceNumberResponse get invoiceNumberResponse => $_getN(42);
  @$pb.TagNumber(101)
  set invoiceNumberResponse(InvoiceNumberResponse v) { setField(101, v); }
  @$pb.TagNumber(101)
  $core.bool hasInvoiceNumberResponse() => $_has(42);
  @$pb.TagNumber(101)
  void clearInvoiceNumberResponse() => clearField(101);
  @$pb.TagNumber(101)
  InvoiceNumberResponse ensureInvoiceNumberResponse() => $_ensure(42);

  @$pb.TagNumber(110)
  RequestAllTableStates get requestAllTableStates => $_getN(43);
  @$pb.TagNumber(110)
  set requestAllTableStates(RequestAllTableStates v) { setField(110, v); }
  @$pb.TagNumber(110)
  $core.bool hasRequestAllTableStates() => $_has(43);
  @$pb.TagNumber(110)
  void clearRequestAllTableStates() => clearField(110);
  @$pb.TagNumber(110)
  RequestAllTableStates ensureRequestAllTableStates() => $_ensure(43);

  @$pb.TagNumber(111)
  TableStatesResponse get tableStatesResponse => $_getN(44);
  @$pb.TagNumber(111)
  set tableStatesResponse(TableStatesResponse v) { setField(111, v); }
  @$pb.TagNumber(111)
  $core.bool hasTableStatesResponse() => $_has(44);
  @$pb.TagNumber(111)
  void clearTableStatesResponse() => clearField(111);
  @$pb.TagNumber(111)
  TableStatesResponse ensureTableStatesResponse() => $_ensure(44);

  @$pb.TagNumber(120)
  PaymentStateChanged get paymentStateChanged => $_getN(45);
  @$pb.TagNumber(120)
  set paymentStateChanged(PaymentStateChanged v) { setField(120, v); }
  @$pb.TagNumber(120)
  $core.bool hasPaymentStateChanged() => $_has(45);
  @$pb.TagNumber(120)
  void clearPaymentStateChanged() => clearField(120);
  @$pb.TagNumber(120)
  PaymentStateChanged ensurePaymentStateChanged() => $_ensure(45);

  @$pb.TagNumber(130)
  SystemEvent get systemEvent => $_getN(46);
  @$pb.TagNumber(130)
  set systemEvent(SystemEvent v) { setField(130, v); }
  @$pb.TagNumber(130)
  $core.bool hasSystemEvent() => $_has(46);
  @$pb.TagNumber(130)
  void clearSystemEvent() => clearField(130);
  @$pb.TagNumber(130)
  SystemEvent ensureSystemEvent() => $_ensure(46);
}

class Ping extends $pb.GeneratedMessage {
  factory Ping() => create();
  Ping._() : super();
  factory Ping.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory Ping.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'Ping', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  Ping clone() => Ping()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  Ping copyWith(void Function(Ping) updates) => super.copyWith((message) => updates(message as Ping)) as Ping;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static Ping create() => Ping._();
  Ping createEmptyInstance() => create();
  static $pb.PbList<Ping> createRepeated() => $pb.PbList<Ping>();
  @$core.pragma('dart2js:noInline')
  static Ping getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<Ping>(create);
  static Ping? _defaultInstance;
}

class Pong extends $pb.GeneratedMessage {
  factory Pong() => create();
  Pong._() : super();
  factory Pong.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory Pong.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'Pong', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  Pong clone() => Pong()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  Pong copyWith(void Function(Pong) updates) => super.copyWith((message) => updates(message as Pong)) as Pong;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static Pong create() => Pong._();
  Pong createEmptyInstance() => create();
  static $pb.PbList<Pong> createRepeated() => $pb.PbList<Pong>();
  @$core.pragma('dart2js:noInline')
  static Pong getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<Pong>(create);
  static Pong? _defaultInstance;
}

class Heartbeat extends $pb.GeneratedMessage {
  factory Heartbeat() => create();
  Heartbeat._() : super();
  factory Heartbeat.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory Heartbeat.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'Heartbeat', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  Heartbeat clone() => Heartbeat()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  Heartbeat copyWith(void Function(Heartbeat) updates) => super.copyWith((message) => updates(message as Heartbeat)) as Heartbeat;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static Heartbeat create() => Heartbeat._();
  Heartbeat createEmptyInstance() => create();
  static $pb.PbList<Heartbeat> createRepeated() => $pb.PbList<Heartbeat>();
  @$core.pragma('dart2js:noInline')
  static Heartbeat getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<Heartbeat>(create);
  static Heartbeat? _defaultInstance;
}

class HeartbeatAck extends $pb.GeneratedMessage {
  factory HeartbeatAck() => create();
  HeartbeatAck._() : super();
  factory HeartbeatAck.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory HeartbeatAck.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'HeartbeatAck', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  HeartbeatAck clone() => HeartbeatAck()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  HeartbeatAck copyWith(void Function(HeartbeatAck) updates) => super.copyWith((message) => updates(message as HeartbeatAck)) as HeartbeatAck;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static HeartbeatAck create() => HeartbeatAck._();
  HeartbeatAck createEmptyInstance() => create();
  static $pb.PbList<HeartbeatAck> createRepeated() => $pb.PbList<HeartbeatAck>();
  @$core.pragma('dart2js:noInline')
  static HeartbeatAck getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<HeartbeatAck>(create);
  static HeartbeatAck? _defaultInstance;
}

class TableStateChanged extends $pb.GeneratedMessage {
  factory TableStateChanged({
    $core.int? tableId,
    $core.Map<$core.String, $core.String>? tableState,
    $core.String? fromTermId,
  }) {
    final $result = create();
    if (tableId != null) {
      $result.tableId = tableId;
    }
    if (tableState != null) {
      $result.tableState.addAll(tableState);
    }
    if (fromTermId != null) {
      $result.fromTermId = fromTermId;
    }
    return $result;
  }
  TableStateChanged._() : super();
  factory TableStateChanged.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory TableStateChanged.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'TableStateChanged', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..a<$core.int>(1, _omitFieldNames ? '' : 'tableId', $pb.PbFieldType.O3)
    ..m<$core.String, $core.String>(2, _omitFieldNames ? '' : 'tableState', entryClassName: 'TableStateChanged.TableStateEntry', keyFieldType: $pb.PbFieldType.OS, valueFieldType: $pb.PbFieldType.OS, packageName: const $pb.PackageName('tpv3.sync'))
    ..aOS(3, _omitFieldNames ? '' : 'fromTermId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  TableStateChanged clone() => TableStateChanged()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  TableStateChanged copyWith(void Function(TableStateChanged) updates) => super.copyWith((message) => updates(message as TableStateChanged)) as TableStateChanged;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static TableStateChanged create() => TableStateChanged._();
  TableStateChanged createEmptyInstance() => create();
  static $pb.PbList<TableStateChanged> createRepeated() => $pb.PbList<TableStateChanged>();
  @$core.pragma('dart2js:noInline')
  static TableStateChanged getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<TableStateChanged>(create);
  static TableStateChanged? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get tableId => $_getIZ(0);
  @$pb.TagNumber(1)
  set tableId($core.int v) { $_setSignedInt32(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasTableId() => $_has(0);
  @$pb.TagNumber(1)
  void clearTableId() => clearField(1);

  /// / Full table state as key/value pairs (flexible schema).
  @$pb.TagNumber(2)
  $core.Map<$core.String, $core.String> get tableState => $_getMap(1);

  @$pb.TagNumber(3)
  $core.String get fromTermId => $_getSZ(2);
  @$pb.TagNumber(3)
  set fromTermId($core.String v) { $_setString(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasFromTermId() => $_has(2);
  @$pb.TagNumber(3)
  void clearFromTermId() => clearField(3);
}

class LockTableRequest extends $pb.GeneratedMessage {
  factory LockTableRequest({
    $core.int? tableId,
    $core.String? termId,
  }) {
    final $result = create();
    if (tableId != null) {
      $result.tableId = tableId;
    }
    if (termId != null) {
      $result.termId = termId;
    }
    return $result;
  }
  LockTableRequest._() : super();
  factory LockTableRequest.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory LockTableRequest.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'LockTableRequest', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..a<$core.int>(1, _omitFieldNames ? '' : 'tableId', $pb.PbFieldType.O3)
    ..aOS(2, _omitFieldNames ? '' : 'termId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  LockTableRequest clone() => LockTableRequest()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  LockTableRequest copyWith(void Function(LockTableRequest) updates) => super.copyWith((message) => updates(message as LockTableRequest)) as LockTableRequest;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static LockTableRequest create() => LockTableRequest._();
  LockTableRequest createEmptyInstance() => create();
  static $pb.PbList<LockTableRequest> createRepeated() => $pb.PbList<LockTableRequest>();
  @$core.pragma('dart2js:noInline')
  static LockTableRequest getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<LockTableRequest>(create);
  static LockTableRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get tableId => $_getIZ(0);
  @$pb.TagNumber(1)
  set tableId($core.int v) { $_setSignedInt32(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasTableId() => $_has(0);
  @$pb.TagNumber(1)
  void clearTableId() => clearField(1);

  @$pb.TagNumber(2)
  $core.String get termId => $_getSZ(1);
  @$pb.TagNumber(2)
  set termId($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasTermId() => $_has(1);
  @$pb.TagNumber(2)
  void clearTermId() => clearField(2);
}

class UnlockTableRequest extends $pb.GeneratedMessage {
  factory UnlockTableRequest({
    $core.int? tableId,
    $core.String? termId,
  }) {
    final $result = create();
    if (tableId != null) {
      $result.tableId = tableId;
    }
    if (termId != null) {
      $result.termId = termId;
    }
    return $result;
  }
  UnlockTableRequest._() : super();
  factory UnlockTableRequest.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory UnlockTableRequest.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'UnlockTableRequest', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..a<$core.int>(1, _omitFieldNames ? '' : 'tableId', $pb.PbFieldType.O3)
    ..aOS(2, _omitFieldNames ? '' : 'termId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  UnlockTableRequest clone() => UnlockTableRequest()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  UnlockTableRequest copyWith(void Function(UnlockTableRequest) updates) => super.copyWith((message) => updates(message as UnlockTableRequest)) as UnlockTableRequest;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static UnlockTableRequest create() => UnlockTableRequest._();
  UnlockTableRequest createEmptyInstance() => create();
  static $pb.PbList<UnlockTableRequest> createRepeated() => $pb.PbList<UnlockTableRequest>();
  @$core.pragma('dart2js:noInline')
  static UnlockTableRequest getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<UnlockTableRequest>(create);
  static UnlockTableRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get tableId => $_getIZ(0);
  @$pb.TagNumber(1)
  set tableId($core.int v) { $_setSignedInt32(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasTableId() => $_has(0);
  @$pb.TagNumber(1)
  void clearTableId() => clearField(1);

  @$pb.TagNumber(2)
  $core.String get termId => $_getSZ(1);
  @$pb.TagNumber(2)
  set termId($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasTermId() => $_has(1);
  @$pb.TagNumber(2)
  void clearTermId() => clearField(2);
}

class OrderChange extends $pb.GeneratedMessage {
  factory OrderChange({
    $core.int? tableNumber,
    $core.String? action,
    GenericRecord? articleData,
    $core.Iterable<GenericRecord>? articles,
    $core.int? articleIndex,
    $core.int? subtableId,
    $core.int? subtableNumber,
    $core.int? parentTableId,
    $core.String? sourceTermId,
  }) {
    final $result = create();
    if (tableNumber != null) {
      $result.tableNumber = tableNumber;
    }
    if (action != null) {
      $result.action = action;
    }
    if (articleData != null) {
      $result.articleData = articleData;
    }
    if (articles != null) {
      $result.articles.addAll(articles);
    }
    if (articleIndex != null) {
      $result.articleIndex = articleIndex;
    }
    if (subtableId != null) {
      $result.subtableId = subtableId;
    }
    if (subtableNumber != null) {
      $result.subtableNumber = subtableNumber;
    }
    if (parentTableId != null) {
      $result.parentTableId = parentTableId;
    }
    if (sourceTermId != null) {
      $result.sourceTermId = sourceTermId;
    }
    return $result;
  }
  OrderChange._() : super();
  factory OrderChange.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory OrderChange.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'OrderChange', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..a<$core.int>(1, _omitFieldNames ? '' : 'tableNumber', $pb.PbFieldType.O3)
    ..aOS(2, _omitFieldNames ? '' : 'action')
    ..aOM<GenericRecord>(3, _omitFieldNames ? '' : 'articleData', subBuilder: GenericRecord.create)
    ..pc<GenericRecord>(4, _omitFieldNames ? '' : 'articles', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..a<$core.int>(5, _omitFieldNames ? '' : 'articleIndex', $pb.PbFieldType.O3)
    ..a<$core.int>(6, _omitFieldNames ? '' : 'subtableId', $pb.PbFieldType.O3)
    ..a<$core.int>(7, _omitFieldNames ? '' : 'subtableNumber', $pb.PbFieldType.O3)
    ..a<$core.int>(8, _omitFieldNames ? '' : 'parentTableId', $pb.PbFieldType.O3)
    ..aOS(9, _omitFieldNames ? '' : 'sourceTermId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  OrderChange clone() => OrderChange()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  OrderChange copyWith(void Function(OrderChange) updates) => super.copyWith((message) => updates(message as OrderChange)) as OrderChange;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static OrderChange create() => OrderChange._();
  OrderChange createEmptyInstance() => create();
  static $pb.PbList<OrderChange> createRepeated() => $pb.PbList<OrderChange>();
  @$core.pragma('dart2js:noInline')
  static OrderChange getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<OrderChange>(create);
  static OrderChange? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get tableNumber => $_getIZ(0);
  @$pb.TagNumber(1)
  set tableNumber($core.int v) { $_setSignedInt32(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasTableNumber() => $_has(0);
  @$pb.TagNumber(1)
  void clearTableNumber() => clearField(1);

  /// / One of: article_added, article_removed, article_updated, order_cleared, full_order_sync
  @$pb.TagNumber(2)
  $core.String get action => $_getSZ(1);
  @$pb.TagNumber(2)
  set action($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasAction() => $_has(1);
  @$pb.TagNumber(2)
  void clearAction() => clearField(2);

  /// / Single article data (for add/remove/update).
  @$pb.TagNumber(3)
  GenericRecord get articleData => $_getN(2);
  @$pb.TagNumber(3)
  set articleData(GenericRecord v) { setField(3, v); }
  @$pb.TagNumber(3)
  $core.bool hasArticleData() => $_has(2);
  @$pb.TagNumber(3)
  void clearArticleData() => clearField(3);
  @$pb.TagNumber(3)
  GenericRecord ensureArticleData() => $_ensure(2);

  /// / Full article list (for full_order_sync).
  @$pb.TagNumber(4)
  $core.List<GenericRecord> get articles => $_getList(3);

  @$pb.TagNumber(5)
  $core.int get articleIndex => $_getIZ(4);
  @$pb.TagNumber(5)
  set articleIndex($core.int v) { $_setSignedInt32(4, v); }
  @$pb.TagNumber(5)
  $core.bool hasArticleIndex() => $_has(4);
  @$pb.TagNumber(5)
  void clearArticleIndex() => clearField(5);

  @$pb.TagNumber(6)
  $core.int get subtableId => $_getIZ(5);
  @$pb.TagNumber(6)
  set subtableId($core.int v) { $_setSignedInt32(5, v); }
  @$pb.TagNumber(6)
  $core.bool hasSubtableId() => $_has(5);
  @$pb.TagNumber(6)
  void clearSubtableId() => clearField(6);

  @$pb.TagNumber(7)
  $core.int get subtableNumber => $_getIZ(6);
  @$pb.TagNumber(7)
  set subtableNumber($core.int v) { $_setSignedInt32(6, v); }
  @$pb.TagNumber(7)
  $core.bool hasSubtableNumber() => $_has(6);
  @$pb.TagNumber(7)
  void clearSubtableNumber() => clearField(7);

  @$pb.TagNumber(8)
  $core.int get parentTableId => $_getIZ(7);
  @$pb.TagNumber(8)
  set parentTableId($core.int v) { $_setSignedInt32(7, v); }
  @$pb.TagNumber(8)
  $core.bool hasParentTableId() => $_has(7);
  @$pb.TagNumber(8)
  void clearParentTableId() => clearField(8);

  @$pb.TagNumber(9)
  $core.String get sourceTermId => $_getSZ(8);
  @$pb.TagNumber(9)
  set sourceTermId($core.String v) { $_setString(8, v); }
  @$pb.TagNumber(9)
  $core.bool hasSourceTermId() => $_has(8);
  @$pb.TagNumber(9)
  void clearSourceTermId() => clearField(9);
}

class SaleCreated extends $pb.GeneratedMessage {
  factory SaleCreated({
    $core.Iterable<GenericRecord>? sales,
    $core.int? invoiceId,
    $core.String? invoiceNumber,
    $core.String? sourceTermId,
    $core.String? sourceStoreId,
    $core.bool? printReceipt,
    $core.Iterable<GenericRecord>? invoiceRecords,
    $core.Iterable<GenericRecord>? invoiceItems,
    $core.Iterable<GenericRecord>? invoiceItemModifiers,
    $core.Iterable<GenericRecord>? invoiceTaxes,
    $core.Iterable<GenericRecord>? invoicePayments,
    $core.Iterable<GenericRecord>? invoiceRelations,
    $core.Iterable<GenericRecord>? paymentResults,
    $core.Iterable<GenericRecord>? paymentRequests,
    $core.Iterable<GenericRecord>? refundRequests,
    $core.Iterable<GenericRecord>? refundResults,
  }) {
    final $result = create();
    if (sales != null) {
      $result.sales.addAll(sales);
    }
    if (invoiceId != null) {
      $result.invoiceId = invoiceId;
    }
    if (invoiceNumber != null) {
      $result.invoiceNumber = invoiceNumber;
    }
    if (sourceTermId != null) {
      $result.sourceTermId = sourceTermId;
    }
    if (sourceStoreId != null) {
      $result.sourceStoreId = sourceStoreId;
    }
    if (printReceipt != null) {
      $result.printReceipt = printReceipt;
    }
    if (invoiceRecords != null) {
      $result.invoiceRecords.addAll(invoiceRecords);
    }
    if (invoiceItems != null) {
      $result.invoiceItems.addAll(invoiceItems);
    }
    if (invoiceItemModifiers != null) {
      $result.invoiceItemModifiers.addAll(invoiceItemModifiers);
    }
    if (invoiceTaxes != null) {
      $result.invoiceTaxes.addAll(invoiceTaxes);
    }
    if (invoicePayments != null) {
      $result.invoicePayments.addAll(invoicePayments);
    }
    if (invoiceRelations != null) {
      $result.invoiceRelations.addAll(invoiceRelations);
    }
    if (paymentResults != null) {
      $result.paymentResults.addAll(paymentResults);
    }
    if (paymentRequests != null) {
      $result.paymentRequests.addAll(paymentRequests);
    }
    if (refundRequests != null) {
      $result.refundRequests.addAll(refundRequests);
    }
    if (refundResults != null) {
      $result.refundResults.addAll(refundResults);
    }
    return $result;
  }
  SaleCreated._() : super();
  factory SaleCreated.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory SaleCreated.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'SaleCreated', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..pc<GenericRecord>(1, _omitFieldNames ? '' : 'sales', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..a<$core.int>(2, _omitFieldNames ? '' : 'invoiceId', $pb.PbFieldType.O3)
    ..aOS(3, _omitFieldNames ? '' : 'invoiceNumber')
    ..aOS(4, _omitFieldNames ? '' : 'sourceTermId')
    ..aOS(5, _omitFieldNames ? '' : 'sourceStoreId')
    ..aOB(6, _omitFieldNames ? '' : 'printReceipt')
    ..pc<GenericRecord>(7, _omitFieldNames ? '' : 'invoiceRecords', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..pc<GenericRecord>(8, _omitFieldNames ? '' : 'invoiceItems', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..pc<GenericRecord>(9, _omitFieldNames ? '' : 'invoiceItemModifiers', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..pc<GenericRecord>(10, _omitFieldNames ? '' : 'invoiceTaxes', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..pc<GenericRecord>(11, _omitFieldNames ? '' : 'invoicePayments', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..pc<GenericRecord>(12, _omitFieldNames ? '' : 'invoiceRelations', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..pc<GenericRecord>(13, _omitFieldNames ? '' : 'paymentResults', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..pc<GenericRecord>(14, _omitFieldNames ? '' : 'paymentRequests', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..pc<GenericRecord>(15, _omitFieldNames ? '' : 'refundRequests', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..pc<GenericRecord>(16, _omitFieldNames ? '' : 'refundResults', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  SaleCreated clone() => SaleCreated()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  SaleCreated copyWith(void Function(SaleCreated) updates) => super.copyWith((message) => updates(message as SaleCreated)) as SaleCreated;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SaleCreated create() => SaleCreated._();
  SaleCreated createEmptyInstance() => create();
  static $pb.PbList<SaleCreated> createRepeated() => $pb.PbList<SaleCreated>();
  @$core.pragma('dart2js:noInline')
  static SaleCreated getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<SaleCreated>(create);
  static SaleCreated? _defaultInstance;

  @$pb.TagNumber(1)
  $core.List<GenericRecord> get sales => $_getList(0);

  @$pb.TagNumber(2)
  $core.int get invoiceId => $_getIZ(1);
  @$pb.TagNumber(2)
  set invoiceId($core.int v) { $_setSignedInt32(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasInvoiceId() => $_has(1);
  @$pb.TagNumber(2)
  void clearInvoiceId() => clearField(2);

  @$pb.TagNumber(3)
  $core.String get invoiceNumber => $_getSZ(2);
  @$pb.TagNumber(3)
  set invoiceNumber($core.String v) { $_setString(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasInvoiceNumber() => $_has(2);
  @$pb.TagNumber(3)
  void clearInvoiceNumber() => clearField(3);

  @$pb.TagNumber(4)
  $core.String get sourceTermId => $_getSZ(3);
  @$pb.TagNumber(4)
  set sourceTermId($core.String v) { $_setString(3, v); }
  @$pb.TagNumber(4)
  $core.bool hasSourceTermId() => $_has(3);
  @$pb.TagNumber(4)
  void clearSourceTermId() => clearField(4);

  @$pb.TagNumber(5)
  $core.String get sourceStoreId => $_getSZ(4);
  @$pb.TagNumber(5)
  set sourceStoreId($core.String v) { $_setString(4, v); }
  @$pb.TagNumber(5)
  $core.bool hasSourceStoreId() => $_has(4);
  @$pb.TagNumber(5)
  void clearSourceStoreId() => clearField(5);

  @$pb.TagNumber(6)
  $core.bool get printReceipt => $_getBF(5);
  @$pb.TagNumber(6)
  set printReceipt($core.bool v) { $_setBool(5, v); }
  @$pb.TagNumber(6)
  $core.bool hasPrintReceipt() => $_has(5);
  @$pb.TagNumber(6)
  void clearPrintReceipt() => clearField(6);

  @$pb.TagNumber(7)
  $core.List<GenericRecord> get invoiceRecords => $_getList(6);

  @$pb.TagNumber(8)
  $core.List<GenericRecord> get invoiceItems => $_getList(7);

  @$pb.TagNumber(9)
  $core.List<GenericRecord> get invoiceItemModifiers => $_getList(8);

  @$pb.TagNumber(10)
  $core.List<GenericRecord> get invoiceTaxes => $_getList(9);

  @$pb.TagNumber(11)
  $core.List<GenericRecord> get invoicePayments => $_getList(10);

  @$pb.TagNumber(12)
  $core.List<GenericRecord> get invoiceRelations => $_getList(11);

  @$pb.TagNumber(13)
  $core.List<GenericRecord> get paymentResults => $_getList(12);

  @$pb.TagNumber(14)
  $core.List<GenericRecord> get paymentRequests => $_getList(13);

  @$pb.TagNumber(15)
  $core.List<GenericRecord> get refundRequests => $_getList(14);

  @$pb.TagNumber(16)
  $core.List<GenericRecord> get refundResults => $_getList(15);
}

class ArticleChanged extends $pb.GeneratedMessage {
  factory ArticleChanged({
    $core.String? changeType,
    $core.int? articleId,
    $core.int? productItemId,
    $core.double? salePrice,
    GenericRecord? articleData,
    $core.String? attribute,
    $core.String? value,
    $core.String? sourceTermId,
  }) {
    final $result = create();
    if (changeType != null) {
      $result.changeType = changeType;
    }
    if (articleId != null) {
      $result.articleId = articleId;
    }
    if (productItemId != null) {
      $result.productItemId = productItemId;
    }
    if (salePrice != null) {
      $result.salePrice = salePrice;
    }
    if (articleData != null) {
      $result.articleData = articleData;
    }
    if (attribute != null) {
      $result.attribute = attribute;
    }
    if (value != null) {
      $result.value = value;
    }
    if (sourceTermId != null) {
      $result.sourceTermId = sourceTermId;
    }
    return $result;
  }
  ArticleChanged._() : super();
  factory ArticleChanged.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory ArticleChanged.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'ArticleChanged', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'changeType')
    ..a<$core.int>(2, _omitFieldNames ? '' : 'articleId', $pb.PbFieldType.O3)
    ..a<$core.int>(3, _omitFieldNames ? '' : 'productItemId', $pb.PbFieldType.O3)
    ..a<$core.double>(4, _omitFieldNames ? '' : 'salePrice', $pb.PbFieldType.OD)
    ..aOM<GenericRecord>(5, _omitFieldNames ? '' : 'articleData', subBuilder: GenericRecord.create)
    ..aOS(6, _omitFieldNames ? '' : 'attribute')
    ..aOS(7, _omitFieldNames ? '' : 'value')
    ..aOS(8, _omitFieldNames ? '' : 'sourceTermId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  ArticleChanged clone() => ArticleChanged()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  ArticleChanged copyWith(void Function(ArticleChanged) updates) => super.copyWith((message) => updates(message as ArticleChanged)) as ArticleChanged;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ArticleChanged create() => ArticleChanged._();
  ArticleChanged createEmptyInstance() => create();
  static $pb.PbList<ArticleChanged> createRepeated() => $pb.PbList<ArticleChanged>();
  @$core.pragma('dart2js:noInline')
  static ArticleChanged getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<ArticleChanged>(create);
  static ArticleChanged? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get changeType => $_getSZ(0);
  @$pb.TagNumber(1)
  set changeType($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasChangeType() => $_has(0);
  @$pb.TagNumber(1)
  void clearChangeType() => clearField(1);

  @$pb.TagNumber(2)
  $core.int get articleId => $_getIZ(1);
  @$pb.TagNumber(2)
  set articleId($core.int v) { $_setSignedInt32(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasArticleId() => $_has(1);
  @$pb.TagNumber(2)
  void clearArticleId() => clearField(2);

  @$pb.TagNumber(3)
  $core.int get productItemId => $_getIZ(2);
  @$pb.TagNumber(3)
  set productItemId($core.int v) { $_setSignedInt32(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasProductItemId() => $_has(2);
  @$pb.TagNumber(3)
  void clearProductItemId() => clearField(3);

  @$pb.TagNumber(4)
  $core.double get salePrice => $_getN(3);
  @$pb.TagNumber(4)
  set salePrice($core.double v) { $_setDouble(3, v); }
  @$pb.TagNumber(4)
  $core.bool hasSalePrice() => $_has(3);
  @$pb.TagNumber(4)
  void clearSalePrice() => clearField(4);

  @$pb.TagNumber(5)
  GenericRecord get articleData => $_getN(4);
  @$pb.TagNumber(5)
  set articleData(GenericRecord v) { setField(5, v); }
  @$pb.TagNumber(5)
  $core.bool hasArticleData() => $_has(4);
  @$pb.TagNumber(5)
  void clearArticleData() => clearField(5);
  @$pb.TagNumber(5)
  GenericRecord ensureArticleData() => $_ensure(4);

  @$pb.TagNumber(6)
  $core.String get attribute => $_getSZ(5);
  @$pb.TagNumber(6)
  set attribute($core.String v) { $_setString(5, v); }
  @$pb.TagNumber(6)
  $core.bool hasAttribute() => $_has(5);
  @$pb.TagNumber(6)
  void clearAttribute() => clearField(6);

  @$pb.TagNumber(7)
  $core.String get value => $_getSZ(6);
  @$pb.TagNumber(7)
  set value($core.String v) { $_setString(6, v); }
  @$pb.TagNumber(7)
  $core.bool hasValue() => $_has(6);
  @$pb.TagNumber(7)
  void clearValue() => clearField(7);

  @$pb.TagNumber(8)
  $core.String get sourceTermId => $_getSZ(7);
  @$pb.TagNumber(8)
  set sourceTermId($core.String v) { $_setString(7, v); }
  @$pb.TagNumber(8)
  $core.bool hasSourceTermId() => $_has(7);
  @$pb.TagNumber(8)
  void clearSourceTermId() => clearField(8);
}

class DataSync extends $pb.GeneratedMessage {
  factory DataSync({
    $core.String? requestId,
    $core.String? tableName,
    $core.Iterable<ChangeLogEntry>? changes,
    $core.String? sourceTermId,
    $core.String? sourceStoreId,
  }) {
    final $result = create();
    if (requestId != null) {
      $result.requestId = requestId;
    }
    if (tableName != null) {
      $result.tableName = tableName;
    }
    if (changes != null) {
      $result.changes.addAll(changes);
    }
    if (sourceTermId != null) {
      $result.sourceTermId = sourceTermId;
    }
    if (sourceStoreId != null) {
      $result.sourceStoreId = sourceStoreId;
    }
    return $result;
  }
  DataSync._() : super();
  factory DataSync.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory DataSync.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'DataSync', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..aOS(2, _omitFieldNames ? '' : 'tableName')
    ..pc<ChangeLogEntry>(3, _omitFieldNames ? '' : 'changes', $pb.PbFieldType.PM, subBuilder: ChangeLogEntry.create)
    ..aOS(4, _omitFieldNames ? '' : 'sourceTermId')
    ..aOS(5, _omitFieldNames ? '' : 'sourceStoreId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  DataSync clone() => DataSync()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  DataSync copyWith(void Function(DataSync) updates) => super.copyWith((message) => updates(message as DataSync)) as DataSync;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static DataSync create() => DataSync._();
  DataSync createEmptyInstance() => create();
  static $pb.PbList<DataSync> createRepeated() => $pb.PbList<DataSync>();
  @$core.pragma('dart2js:noInline')
  static DataSync getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<DataSync>(create);
  static DataSync? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => clearField(1);

  @$pb.TagNumber(2)
  $core.String get tableName => $_getSZ(1);
  @$pb.TagNumber(2)
  set tableName($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasTableName() => $_has(1);
  @$pb.TagNumber(2)
  void clearTableName() => clearField(2);

  @$pb.TagNumber(3)
  $core.List<ChangeLogEntry> get changes => $_getList(2);

  @$pb.TagNumber(4)
  $core.String get sourceTermId => $_getSZ(3);
  @$pb.TagNumber(4)
  set sourceTermId($core.String v) { $_setString(3, v); }
  @$pb.TagNumber(4)
  $core.bool hasSourceTermId() => $_has(3);
  @$pb.TagNumber(4)
  void clearSourceTermId() => clearField(4);

  @$pb.TagNumber(5)
  $core.String get sourceStoreId => $_getSZ(4);
  @$pb.TagNumber(5)
  set sourceStoreId($core.String v) { $_setString(4, v); }
  @$pb.TagNumber(5)
  $core.bool hasSourceStoreId() => $_has(4);
  @$pb.TagNumber(5)
  void clearSourceStoreId() => clearField(5);
}

class ChangeLogEntry extends $pb.GeneratedMessage {
  factory ChangeLogEntry({
    $core.int? changeLogId,
    $core.int? recordId,
    $core.int? changeType,
    $core.String? changeData,
  }) {
    final $result = create();
    if (changeLogId != null) {
      $result.changeLogId = changeLogId;
    }
    if (recordId != null) {
      $result.recordId = recordId;
    }
    if (changeType != null) {
      $result.changeType = changeType;
    }
    if (changeData != null) {
      $result.changeData = changeData;
    }
    return $result;
  }
  ChangeLogEntry._() : super();
  factory ChangeLogEntry.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory ChangeLogEntry.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'ChangeLogEntry', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..a<$core.int>(1, _omitFieldNames ? '' : 'changeLogId', $pb.PbFieldType.O3)
    ..a<$core.int>(2, _omitFieldNames ? '' : 'recordId', $pb.PbFieldType.O3)
    ..a<$core.int>(3, _omitFieldNames ? '' : 'changeType', $pb.PbFieldType.O3)
    ..aOS(4, _omitFieldNames ? '' : 'changeData')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  ChangeLogEntry clone() => ChangeLogEntry()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  ChangeLogEntry copyWith(void Function(ChangeLogEntry) updates) => super.copyWith((message) => updates(message as ChangeLogEntry)) as ChangeLogEntry;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ChangeLogEntry create() => ChangeLogEntry._();
  ChangeLogEntry createEmptyInstance() => create();
  static $pb.PbList<ChangeLogEntry> createRepeated() => $pb.PbList<ChangeLogEntry>();
  @$core.pragma('dart2js:noInline')
  static ChangeLogEntry getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<ChangeLogEntry>(create);
  static ChangeLogEntry? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get changeLogId => $_getIZ(0);
  @$pb.TagNumber(1)
  set changeLogId($core.int v) { $_setSignedInt32(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasChangeLogId() => $_has(0);
  @$pb.TagNumber(1)
  void clearChangeLogId() => clearField(1);

  @$pb.TagNumber(2)
  $core.int get recordId => $_getIZ(1);
  @$pb.TagNumber(2)
  set recordId($core.int v) { $_setSignedInt32(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasRecordId() => $_has(1);
  @$pb.TagNumber(2)
  void clearRecordId() => clearField(2);

  /// / 1=insert, 2=update, 3=delete
  @$pb.TagNumber(3)
  $core.int get changeType => $_getIZ(2);
  @$pb.TagNumber(3)
  set changeType($core.int v) { $_setSignedInt32(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasChangeType() => $_has(2);
  @$pb.TagNumber(3)
  void clearChangeType() => clearField(3);

  /// / Serialized record data (kept as JSON string for DB compatibility).
  @$pb.TagNumber(4)
  $core.String get changeData => $_getSZ(3);
  @$pb.TagNumber(4)
  set changeData($core.String v) { $_setString(3, v); }
  @$pb.TagNumber(4)
  $core.bool hasChangeData() => $_has(3);
  @$pb.TagNumber(4)
  void clearChangeData() => clearField(4);
}

class DataSyncAck extends $pb.GeneratedMessage {
  factory DataSyncAck({
    $core.String? requestId,
    $core.String? tableName,
    $core.Iterable<$core.int>? acknowledgedChangeLogIds,
    $core.bool? success,
    $core.String? error,
  }) {
    final $result = create();
    if (requestId != null) {
      $result.requestId = requestId;
    }
    if (tableName != null) {
      $result.tableName = tableName;
    }
    if (acknowledgedChangeLogIds != null) {
      $result.acknowledgedChangeLogIds.addAll(acknowledgedChangeLogIds);
    }
    if (success != null) {
      $result.success = success;
    }
    if (error != null) {
      $result.error = error;
    }
    return $result;
  }
  DataSyncAck._() : super();
  factory DataSyncAck.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory DataSyncAck.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'DataSyncAck', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..aOS(2, _omitFieldNames ? '' : 'tableName')
    ..p<$core.int>(3, _omitFieldNames ? '' : 'acknowledgedChangeLogIds', $pb.PbFieldType.K3)
    ..aOB(4, _omitFieldNames ? '' : 'success')
    ..aOS(5, _omitFieldNames ? '' : 'error')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  DataSyncAck clone() => DataSyncAck()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  DataSyncAck copyWith(void Function(DataSyncAck) updates) => super.copyWith((message) => updates(message as DataSyncAck)) as DataSyncAck;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static DataSyncAck create() => DataSyncAck._();
  DataSyncAck createEmptyInstance() => create();
  static $pb.PbList<DataSyncAck> createRepeated() => $pb.PbList<DataSyncAck>();
  @$core.pragma('dart2js:noInline')
  static DataSyncAck getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<DataSyncAck>(create);
  static DataSyncAck? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => clearField(1);

  @$pb.TagNumber(2)
  $core.String get tableName => $_getSZ(1);
  @$pb.TagNumber(2)
  set tableName($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasTableName() => $_has(1);
  @$pb.TagNumber(2)
  void clearTableName() => clearField(2);

  @$pb.TagNumber(3)
  $core.List<$core.int> get acknowledgedChangeLogIds => $_getList(2);

  @$pb.TagNumber(4)
  $core.bool get success => $_getBF(3);
  @$pb.TagNumber(4)
  set success($core.bool v) { $_setBool(3, v); }
  @$pb.TagNumber(4)
  $core.bool hasSuccess() => $_has(3);
  @$pb.TagNumber(4)
  void clearSuccess() => clearField(4);

  @$pb.TagNumber(5)
  $core.String get error => $_getSZ(4);
  @$pb.TagNumber(5)
  set error($core.String v) { $_setString(4, v); }
  @$pb.TagNumber(5)
  $core.bool hasError() => $_has(4);
  @$pb.TagNumber(5)
  void clearError() => clearField(5);
}

class InitialSyncUpload extends $pb.GeneratedMessage {
  factory InitialSyncUpload({
    $core.String? tableName,
    $core.Iterable<GenericRecord>? records,
    $core.int? batchNumber,
    $core.int? totalBatches,
    $core.String? sourceTermId,
  }) {
    final $result = create();
    if (tableName != null) {
      $result.tableName = tableName;
    }
    if (records != null) {
      $result.records.addAll(records);
    }
    if (batchNumber != null) {
      $result.batchNumber = batchNumber;
    }
    if (totalBatches != null) {
      $result.totalBatches = totalBatches;
    }
    if (sourceTermId != null) {
      $result.sourceTermId = sourceTermId;
    }
    return $result;
  }
  InitialSyncUpload._() : super();
  factory InitialSyncUpload.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory InitialSyncUpload.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'InitialSyncUpload', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'tableName')
    ..pc<GenericRecord>(2, _omitFieldNames ? '' : 'records', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..a<$core.int>(3, _omitFieldNames ? '' : 'batchNumber', $pb.PbFieldType.O3)
    ..a<$core.int>(4, _omitFieldNames ? '' : 'totalBatches', $pb.PbFieldType.O3)
    ..aOS(5, _omitFieldNames ? '' : 'sourceTermId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  InitialSyncUpload clone() => InitialSyncUpload()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  InitialSyncUpload copyWith(void Function(InitialSyncUpload) updates) => super.copyWith((message) => updates(message as InitialSyncUpload)) as InitialSyncUpload;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static InitialSyncUpload create() => InitialSyncUpload._();
  InitialSyncUpload createEmptyInstance() => create();
  static $pb.PbList<InitialSyncUpload> createRepeated() => $pb.PbList<InitialSyncUpload>();
  @$core.pragma('dart2js:noInline')
  static InitialSyncUpload getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<InitialSyncUpload>(create);
  static InitialSyncUpload? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get tableName => $_getSZ(0);
  @$pb.TagNumber(1)
  set tableName($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasTableName() => $_has(0);
  @$pb.TagNumber(1)
  void clearTableName() => clearField(1);

  @$pb.TagNumber(2)
  $core.List<GenericRecord> get records => $_getList(1);

  @$pb.TagNumber(3)
  $core.int get batchNumber => $_getIZ(2);
  @$pb.TagNumber(3)
  set batchNumber($core.int v) { $_setSignedInt32(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasBatchNumber() => $_has(2);
  @$pb.TagNumber(3)
  void clearBatchNumber() => clearField(3);

  @$pb.TagNumber(4)
  $core.int get totalBatches => $_getIZ(3);
  @$pb.TagNumber(4)
  set totalBatches($core.int v) { $_setSignedInt32(3, v); }
  @$pb.TagNumber(4)
  $core.bool hasTotalBatches() => $_has(3);
  @$pb.TagNumber(4)
  void clearTotalBatches() => clearField(4);

  @$pb.TagNumber(5)
  $core.String get sourceTermId => $_getSZ(4);
  @$pb.TagNumber(5)
  set sourceTermId($core.String v) { $_setString(4, v); }
  @$pb.TagNumber(5)
  $core.bool hasSourceTermId() => $_has(4);
  @$pb.TagNumber(5)
  void clearSourceTermId() => clearField(5);
}

class RequestInitialSync extends $pb.GeneratedMessage {
  factory RequestInitialSync({
    $core.String? requestId,
    $core.String? sourceTermId,
  }) {
    final $result = create();
    if (requestId != null) {
      $result.requestId = requestId;
    }
    if (sourceTermId != null) {
      $result.sourceTermId = sourceTermId;
    }
    return $result;
  }
  RequestInitialSync._() : super();
  factory RequestInitialSync.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory RequestInitialSync.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'RequestInitialSync', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..aOS(2, _omitFieldNames ? '' : 'sourceTermId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  RequestInitialSync clone() => RequestInitialSync()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  RequestInitialSync copyWith(void Function(RequestInitialSync) updates) => super.copyWith((message) => updates(message as RequestInitialSync)) as RequestInitialSync;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RequestInitialSync create() => RequestInitialSync._();
  RequestInitialSync createEmptyInstance() => create();
  static $pb.PbList<RequestInitialSync> createRepeated() => $pb.PbList<RequestInitialSync>();
  @$core.pragma('dart2js:noInline')
  static RequestInitialSync getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<RequestInitialSync>(create);
  static RequestInitialSync? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => clearField(1);

  @$pb.TagNumber(2)
  $core.String get sourceTermId => $_getSZ(1);
  @$pb.TagNumber(2)
  set sourceTermId($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasSourceTermId() => $_has(1);
  @$pb.TagNumber(2)
  void clearSourceTermId() => clearField(2);
}

class InitialSyncData extends $pb.GeneratedMessage {
  factory InitialSyncData({
    $core.String? tableName,
    $core.Iterable<GenericRecord>? records,
    $core.int? batchNumber,
    $core.int? totalBatches,
  }) {
    final $result = create();
    if (tableName != null) {
      $result.tableName = tableName;
    }
    if (records != null) {
      $result.records.addAll(records);
    }
    if (batchNumber != null) {
      $result.batchNumber = batchNumber;
    }
    if (totalBatches != null) {
      $result.totalBatches = totalBatches;
    }
    return $result;
  }
  InitialSyncData._() : super();
  factory InitialSyncData.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory InitialSyncData.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'InitialSyncData', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'tableName')
    ..pc<GenericRecord>(2, _omitFieldNames ? '' : 'records', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..a<$core.int>(3, _omitFieldNames ? '' : 'batchNumber', $pb.PbFieldType.O3)
    ..a<$core.int>(4, _omitFieldNames ? '' : 'totalBatches', $pb.PbFieldType.O3)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  InitialSyncData clone() => InitialSyncData()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  InitialSyncData copyWith(void Function(InitialSyncData) updates) => super.copyWith((message) => updates(message as InitialSyncData)) as InitialSyncData;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static InitialSyncData create() => InitialSyncData._();
  InitialSyncData createEmptyInstance() => create();
  static $pb.PbList<InitialSyncData> createRepeated() => $pb.PbList<InitialSyncData>();
  @$core.pragma('dart2js:noInline')
  static InitialSyncData getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<InitialSyncData>(create);
  static InitialSyncData? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get tableName => $_getSZ(0);
  @$pb.TagNumber(1)
  set tableName($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasTableName() => $_has(0);
  @$pb.TagNumber(1)
  void clearTableName() => clearField(1);

  @$pb.TagNumber(2)
  $core.List<GenericRecord> get records => $_getList(1);

  @$pb.TagNumber(3)
  $core.int get batchNumber => $_getIZ(2);
  @$pb.TagNumber(3)
  set batchNumber($core.int v) { $_setSignedInt32(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasBatchNumber() => $_has(2);
  @$pb.TagNumber(3)
  void clearBatchNumber() => clearField(3);

  @$pb.TagNumber(4)
  $core.int get totalBatches => $_getIZ(3);
  @$pb.TagNumber(4)
  set totalBatches($core.int v) { $_setSignedInt32(3, v); }
  @$pb.TagNumber(4)
  $core.bool hasTotalBatches() => $_has(3);
  @$pb.TagNumber(4)
  void clearTotalBatches() => clearField(4);
}

class RequestChanges extends $pb.GeneratedMessage {
  factory RequestChanges({
    $core.String? requestId,
    $core.String? since,
    $core.String? sourceTermId,
  }) {
    final $result = create();
    if (requestId != null) {
      $result.requestId = requestId;
    }
    if (since != null) {
      $result.since = since;
    }
    if (sourceTermId != null) {
      $result.sourceTermId = sourceTermId;
    }
    return $result;
  }
  RequestChanges._() : super();
  factory RequestChanges.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory RequestChanges.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'RequestChanges', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..aOS(2, _omitFieldNames ? '' : 'since')
    ..aOS(3, _omitFieldNames ? '' : 'sourceTermId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  RequestChanges clone() => RequestChanges()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  RequestChanges copyWith(void Function(RequestChanges) updates) => super.copyWith((message) => updates(message as RequestChanges)) as RequestChanges;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RequestChanges create() => RequestChanges._();
  RequestChanges createEmptyInstance() => create();
  static $pb.PbList<RequestChanges> createRepeated() => $pb.PbList<RequestChanges>();
  @$core.pragma('dart2js:noInline')
  static RequestChanges getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<RequestChanges>(create);
  static RequestChanges? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => clearField(1);

  @$pb.TagNumber(2)
  $core.String get since => $_getSZ(1);
  @$pb.TagNumber(2)
  set since($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasSince() => $_has(1);
  @$pb.TagNumber(2)
  void clearSince() => clearField(2);

  @$pb.TagNumber(3)
  $core.String get sourceTermId => $_getSZ(2);
  @$pb.TagNumber(3)
  set sourceTermId($core.String v) { $_setString(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasSourceTermId() => $_has(2);
  @$pb.TagNumber(3)
  void clearSourceTermId() => clearField(3);
}

class ChangesResponse extends $pb.GeneratedMessage {
  factory ChangesResponse({
    $core.String? requestId,
    $core.Iterable<ChangeLogEntry>? changes,
  }) {
    final $result = create();
    if (requestId != null) {
      $result.requestId = requestId;
    }
    if (changes != null) {
      $result.changes.addAll(changes);
    }
    return $result;
  }
  ChangesResponse._() : super();
  factory ChangesResponse.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory ChangesResponse.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'ChangesResponse', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..pc<ChangeLogEntry>(2, _omitFieldNames ? '' : 'changes', $pb.PbFieldType.PM, subBuilder: ChangeLogEntry.create)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  ChangesResponse clone() => ChangesResponse()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  ChangesResponse copyWith(void Function(ChangesResponse) updates) => super.copyWith((message) => updates(message as ChangesResponse)) as ChangesResponse;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ChangesResponse create() => ChangesResponse._();
  ChangesResponse createEmptyInstance() => create();
  static $pb.PbList<ChangesResponse> createRepeated() => $pb.PbList<ChangesResponse>();
  @$core.pragma('dart2js:noInline')
  static ChangesResponse getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<ChangesResponse>(create);
  static ChangesResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => clearField(1);

  @$pb.TagNumber(2)
  $core.List<ChangeLogEntry> get changes => $_getList(1);
}

class RestoreRequest extends $pb.GeneratedMessage {
  factory RestoreRequest({
    $core.String? requestId,
    $core.Iterable<$core.String>? tables,
    $core.bool? rebuildMirror,
    $core.String? termId,
    $core.String? storeId,
  }) {
    final $result = create();
    if (requestId != null) {
      $result.requestId = requestId;
    }
    if (tables != null) {
      $result.tables.addAll(tables);
    }
    if (rebuildMirror != null) {
      $result.rebuildMirror = rebuildMirror;
    }
    if (termId != null) {
      $result.termId = termId;
    }
    if (storeId != null) {
      $result.storeId = storeId;
    }
    return $result;
  }
  RestoreRequest._() : super();
  factory RestoreRequest.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory RestoreRequest.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'RestoreRequest', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..pPS(2, _omitFieldNames ? '' : 'tables')
    ..aOB(3, _omitFieldNames ? '' : 'rebuildMirror')
    ..aOS(4, _omitFieldNames ? '' : 'termId')
    ..aOS(5, _omitFieldNames ? '' : 'storeId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  RestoreRequest clone() => RestoreRequest()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  RestoreRequest copyWith(void Function(RestoreRequest) updates) => super.copyWith((message) => updates(message as RestoreRequest)) as RestoreRequest;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RestoreRequest create() => RestoreRequest._();
  RestoreRequest createEmptyInstance() => create();
  static $pb.PbList<RestoreRequest> createRepeated() => $pb.PbList<RestoreRequest>();
  @$core.pragma('dart2js:noInline')
  static RestoreRequest getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<RestoreRequest>(create);
  static RestoreRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => clearField(1);

  @$pb.TagNumber(2)
  $core.List<$core.String> get tables => $_getList(1);

  @$pb.TagNumber(3)
  $core.bool get rebuildMirror => $_getBF(2);
  @$pb.TagNumber(3)
  set rebuildMirror($core.bool v) { $_setBool(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasRebuildMirror() => $_has(2);
  @$pb.TagNumber(3)
  void clearRebuildMirror() => clearField(3);

  @$pb.TagNumber(4)
  $core.String get termId => $_getSZ(3);
  @$pb.TagNumber(4)
  set termId($core.String v) { $_setString(3, v); }
  @$pb.TagNumber(4)
  $core.bool hasTermId() => $_has(3);
  @$pb.TagNumber(4)
  void clearTermId() => clearField(4);

  @$pb.TagNumber(5)
  $core.String get storeId => $_getSZ(4);
  @$pb.TagNumber(5)
  set storeId($core.String v) { $_setString(4, v); }
  @$pb.TagNumber(5)
  $core.bool hasStoreId() => $_has(4);
  @$pb.TagNumber(5)
  void clearStoreId() => clearField(5);
}

class RestoreData extends $pb.GeneratedMessage {
  factory RestoreData({
    $core.String? tableName,
    $core.Iterable<GenericRecord>? records,
    $core.int? batchNumber,
    $core.int? totalBatches,
  }) {
    final $result = create();
    if (tableName != null) {
      $result.tableName = tableName;
    }
    if (records != null) {
      $result.records.addAll(records);
    }
    if (batchNumber != null) {
      $result.batchNumber = batchNumber;
    }
    if (totalBatches != null) {
      $result.totalBatches = totalBatches;
    }
    return $result;
  }
  RestoreData._() : super();
  factory RestoreData.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory RestoreData.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'RestoreData', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'tableName')
    ..pc<GenericRecord>(2, _omitFieldNames ? '' : 'records', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..a<$core.int>(3, _omitFieldNames ? '' : 'batchNumber', $pb.PbFieldType.O3)
    ..a<$core.int>(4, _omitFieldNames ? '' : 'totalBatches', $pb.PbFieldType.O3)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  RestoreData clone() => RestoreData()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  RestoreData copyWith(void Function(RestoreData) updates) => super.copyWith((message) => updates(message as RestoreData)) as RestoreData;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RestoreData create() => RestoreData._();
  RestoreData createEmptyInstance() => create();
  static $pb.PbList<RestoreData> createRepeated() => $pb.PbList<RestoreData>();
  @$core.pragma('dart2js:noInline')
  static RestoreData getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<RestoreData>(create);
  static RestoreData? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get tableName => $_getSZ(0);
  @$pb.TagNumber(1)
  set tableName($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasTableName() => $_has(0);
  @$pb.TagNumber(1)
  void clearTableName() => clearField(1);

  @$pb.TagNumber(2)
  $core.List<GenericRecord> get records => $_getList(1);

  @$pb.TagNumber(3)
  $core.int get batchNumber => $_getIZ(2);
  @$pb.TagNumber(3)
  set batchNumber($core.int v) { $_setSignedInt32(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasBatchNumber() => $_has(2);
  @$pb.TagNumber(3)
  void clearBatchNumber() => clearField(3);

  @$pb.TagNumber(4)
  $core.int get totalBatches => $_getIZ(3);
  @$pb.TagNumber(4)
  set totalBatches($core.int v) { $_setSignedInt32(3, v); }
  @$pb.TagNumber(4)
  $core.bool hasTotalBatches() => $_has(3);
  @$pb.TagNumber(4)
  void clearTotalBatches() => clearField(4);
}

class RestoreComplete extends $pb.GeneratedMessage {
  factory RestoreComplete({
    $core.String? requestId,
    $core.int? totalTables,
    $core.int? totalRecords,
  }) {
    final $result = create();
    if (requestId != null) {
      $result.requestId = requestId;
    }
    if (totalTables != null) {
      $result.totalTables = totalTables;
    }
    if (totalRecords != null) {
      $result.totalRecords = totalRecords;
    }
    return $result;
  }
  RestoreComplete._() : super();
  factory RestoreComplete.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory RestoreComplete.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'RestoreComplete', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..a<$core.int>(2, _omitFieldNames ? '' : 'totalTables', $pb.PbFieldType.O3)
    ..a<$core.int>(3, _omitFieldNames ? '' : 'totalRecords', $pb.PbFieldType.O3)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  RestoreComplete clone() => RestoreComplete()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  RestoreComplete copyWith(void Function(RestoreComplete) updates) => super.copyWith((message) => updates(message as RestoreComplete)) as RestoreComplete;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RestoreComplete create() => RestoreComplete._();
  RestoreComplete createEmptyInstance() => create();
  static $pb.PbList<RestoreComplete> createRepeated() => $pb.PbList<RestoreComplete>();
  @$core.pragma('dart2js:noInline')
  static RestoreComplete getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<RestoreComplete>(create);
  static RestoreComplete? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => clearField(1);

  @$pb.TagNumber(2)
  $core.int get totalTables => $_getIZ(1);
  @$pb.TagNumber(2)
  set totalTables($core.int v) { $_setSignedInt32(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasTotalTables() => $_has(1);
  @$pb.TagNumber(2)
  void clearTotalTables() => clearField(2);

  @$pb.TagNumber(3)
  $core.int get totalRecords => $_getIZ(2);
  @$pb.TagNumber(3)
  set totalRecords($core.int v) { $_setSignedInt32(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasTotalRecords() => $_has(2);
  @$pb.TagNumber(3)
  void clearTotalRecords() => clearField(3);
}

class ConsistencyRequest extends $pb.GeneratedMessage {
  factory ConsistencyRequest({
    $core.String? requestId,
    $core.Iterable<$core.String>? tables,
    $core.Map<$core.String, TableChecksum>? checksums,
    $core.String? sourceTermId,
    $core.String? sourceStoreId,
  }) {
    final $result = create();
    if (requestId != null) {
      $result.requestId = requestId;
    }
    if (tables != null) {
      $result.tables.addAll(tables);
    }
    if (checksums != null) {
      $result.checksums.addAll(checksums);
    }
    if (sourceTermId != null) {
      $result.sourceTermId = sourceTermId;
    }
    if (sourceStoreId != null) {
      $result.sourceStoreId = sourceStoreId;
    }
    return $result;
  }
  ConsistencyRequest._() : super();
  factory ConsistencyRequest.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory ConsistencyRequest.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'ConsistencyRequest', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..pPS(2, _omitFieldNames ? '' : 'tables')
    ..m<$core.String, TableChecksum>(3, _omitFieldNames ? '' : 'checksums', entryClassName: 'ConsistencyRequest.ChecksumsEntry', keyFieldType: $pb.PbFieldType.OS, valueFieldType: $pb.PbFieldType.OM, valueCreator: TableChecksum.create, valueDefaultOrMaker: TableChecksum.getDefault, packageName: const $pb.PackageName('tpv3.sync'))
    ..aOS(4, _omitFieldNames ? '' : 'sourceTermId')
    ..aOS(5, _omitFieldNames ? '' : 'sourceStoreId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  ConsistencyRequest clone() => ConsistencyRequest()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  ConsistencyRequest copyWith(void Function(ConsistencyRequest) updates) => super.copyWith((message) => updates(message as ConsistencyRequest)) as ConsistencyRequest;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ConsistencyRequest create() => ConsistencyRequest._();
  ConsistencyRequest createEmptyInstance() => create();
  static $pb.PbList<ConsistencyRequest> createRepeated() => $pb.PbList<ConsistencyRequest>();
  @$core.pragma('dart2js:noInline')
  static ConsistencyRequest getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<ConsistencyRequest>(create);
  static ConsistencyRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => clearField(1);

  @$pb.TagNumber(2)
  $core.List<$core.String> get tables => $_getList(1);

  /// / Per-table checksums: table_name → { count, checksum, ... }
  @$pb.TagNumber(3)
  $core.Map<$core.String, TableChecksum> get checksums => $_getMap(2);

  @$pb.TagNumber(4)
  $core.String get sourceTermId => $_getSZ(3);
  @$pb.TagNumber(4)
  set sourceTermId($core.String v) { $_setString(3, v); }
  @$pb.TagNumber(4)
  $core.bool hasSourceTermId() => $_has(3);
  @$pb.TagNumber(4)
  void clearSourceTermId() => clearField(4);

  @$pb.TagNumber(5)
  $core.String get sourceStoreId => $_getSZ(4);
  @$pb.TagNumber(5)
  set sourceStoreId($core.String v) { $_setString(4, v); }
  @$pb.TagNumber(5)
  $core.bool hasSourceStoreId() => $_has(4);
  @$pb.TagNumber(5)
  void clearSourceStoreId() => clearField(5);
}

class TableChecksum extends $pb.GeneratedMessage {
  factory TableChecksum({
    $core.int? count,
    $core.String? checksum,
    $core.int? maxId,
  }) {
    final $result = create();
    if (count != null) {
      $result.count = count;
    }
    if (checksum != null) {
      $result.checksum = checksum;
    }
    if (maxId != null) {
      $result.maxId = maxId;
    }
    return $result;
  }
  TableChecksum._() : super();
  factory TableChecksum.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory TableChecksum.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'TableChecksum', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..a<$core.int>(1, _omitFieldNames ? '' : 'count', $pb.PbFieldType.O3)
    ..aOS(2, _omitFieldNames ? '' : 'checksum')
    ..a<$core.int>(3, _omitFieldNames ? '' : 'maxId', $pb.PbFieldType.O3)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  TableChecksum clone() => TableChecksum()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  TableChecksum copyWith(void Function(TableChecksum) updates) => super.copyWith((message) => updates(message as TableChecksum)) as TableChecksum;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static TableChecksum create() => TableChecksum._();
  TableChecksum createEmptyInstance() => create();
  static $pb.PbList<TableChecksum> createRepeated() => $pb.PbList<TableChecksum>();
  @$core.pragma('dart2js:noInline')
  static TableChecksum getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<TableChecksum>(create);
  static TableChecksum? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get count => $_getIZ(0);
  @$pb.TagNumber(1)
  set count($core.int v) { $_setSignedInt32(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasCount() => $_has(0);
  @$pb.TagNumber(1)
  void clearCount() => clearField(1);

  @$pb.TagNumber(2)
  $core.String get checksum => $_getSZ(1);
  @$pb.TagNumber(2)
  set checksum($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasChecksum() => $_has(1);
  @$pb.TagNumber(2)
  void clearChecksum() => clearField(2);

  @$pb.TagNumber(3)
  $core.int get maxId => $_getIZ(2);
  @$pb.TagNumber(3)
  set maxId($core.int v) { $_setSignedInt32(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasMaxId() => $_has(2);
  @$pb.TagNumber(3)
  void clearMaxId() => clearField(3);
}

class ConsistencyResponse extends $pb.GeneratedMessage {
  factory ConsistencyResponse({
    $core.String? requestId,
    $core.Iterable<$core.String>? mismatchedTables,
    $core.Map<$core.String, TableChecksum>? serverChecksums,
  }) {
    final $result = create();
    if (requestId != null) {
      $result.requestId = requestId;
    }
    if (mismatchedTables != null) {
      $result.mismatchedTables.addAll(mismatchedTables);
    }
    if (serverChecksums != null) {
      $result.serverChecksums.addAll(serverChecksums);
    }
    return $result;
  }
  ConsistencyResponse._() : super();
  factory ConsistencyResponse.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory ConsistencyResponse.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'ConsistencyResponse', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..pPS(2, _omitFieldNames ? '' : 'mismatchedTables')
    ..m<$core.String, TableChecksum>(3, _omitFieldNames ? '' : 'serverChecksums', entryClassName: 'ConsistencyResponse.ServerChecksumsEntry', keyFieldType: $pb.PbFieldType.OS, valueFieldType: $pb.PbFieldType.OM, valueCreator: TableChecksum.create, valueDefaultOrMaker: TableChecksum.getDefault, packageName: const $pb.PackageName('tpv3.sync'))
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  ConsistencyResponse clone() => ConsistencyResponse()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  ConsistencyResponse copyWith(void Function(ConsistencyResponse) updates) => super.copyWith((message) => updates(message as ConsistencyResponse)) as ConsistencyResponse;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ConsistencyResponse create() => ConsistencyResponse._();
  ConsistencyResponse createEmptyInstance() => create();
  static $pb.PbList<ConsistencyResponse> createRepeated() => $pb.PbList<ConsistencyResponse>();
  @$core.pragma('dart2js:noInline')
  static ConsistencyResponse getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<ConsistencyResponse>(create);
  static ConsistencyResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => clearField(1);

  @$pb.TagNumber(2)
  $core.List<$core.String> get mismatchedTables => $_getList(1);

  @$pb.TagNumber(3)
  $core.Map<$core.String, TableChecksum> get serverChecksums => $_getMap(2);
}

class MigrationSync extends $pb.GeneratedMessage {
  factory MigrationSync({
    $core.Iterable<MigrationEntry>? migrations,
    $core.String? termId,
    $core.String? storeId,
  }) {
    final $result = create();
    if (migrations != null) {
      $result.migrations.addAll(migrations);
    }
    if (termId != null) {
      $result.termId = termId;
    }
    if (storeId != null) {
      $result.storeId = storeId;
    }
    return $result;
  }
  MigrationSync._() : super();
  factory MigrationSync.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory MigrationSync.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'MigrationSync', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..pc<MigrationEntry>(1, _omitFieldNames ? '' : 'migrations', $pb.PbFieldType.PM, subBuilder: MigrationEntry.create)
    ..aOS(2, _omitFieldNames ? '' : 'termId')
    ..aOS(3, _omitFieldNames ? '' : 'storeId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  MigrationSync clone() => MigrationSync()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  MigrationSync copyWith(void Function(MigrationSync) updates) => super.copyWith((message) => updates(message as MigrationSync)) as MigrationSync;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static MigrationSync create() => MigrationSync._();
  MigrationSync createEmptyInstance() => create();
  static $pb.PbList<MigrationSync> createRepeated() => $pb.PbList<MigrationSync>();
  @$core.pragma('dart2js:noInline')
  static MigrationSync getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<MigrationSync>(create);
  static MigrationSync? _defaultInstance;

  @$pb.TagNumber(1)
  $core.List<MigrationEntry> get migrations => $_getList(0);

  @$pb.TagNumber(2)
  $core.String get termId => $_getSZ(1);
  @$pb.TagNumber(2)
  set termId($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasTermId() => $_has(1);
  @$pb.TagNumber(2)
  void clearTermId() => clearField(2);

  @$pb.TagNumber(3)
  $core.String get storeId => $_getSZ(2);
  @$pb.TagNumber(3)
  set storeId($core.String v) { $_setString(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasStoreId() => $_has(2);
  @$pb.TagNumber(3)
  void clearStoreId() => clearField(3);
}

class MigrationEntry extends $pb.GeneratedMessage {
  factory MigrationEntry({
    $core.int? version,
    $core.String? description,
    $core.String? sql,
  }) {
    final $result = create();
    if (version != null) {
      $result.version = version;
    }
    if (description != null) {
      $result.description = description;
    }
    if (sql != null) {
      $result.sql = sql;
    }
    return $result;
  }
  MigrationEntry._() : super();
  factory MigrationEntry.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory MigrationEntry.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'MigrationEntry', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..a<$core.int>(1, _omitFieldNames ? '' : 'version', $pb.PbFieldType.O3)
    ..aOS(2, _omitFieldNames ? '' : 'description')
    ..aOS(3, _omitFieldNames ? '' : 'sql')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  MigrationEntry clone() => MigrationEntry()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  MigrationEntry copyWith(void Function(MigrationEntry) updates) => super.copyWith((message) => updates(message as MigrationEntry)) as MigrationEntry;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static MigrationEntry create() => MigrationEntry._();
  MigrationEntry createEmptyInstance() => create();
  static $pb.PbList<MigrationEntry> createRepeated() => $pb.PbList<MigrationEntry>();
  @$core.pragma('dart2js:noInline')
  static MigrationEntry getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<MigrationEntry>(create);
  static MigrationEntry? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get version => $_getIZ(0);
  @$pb.TagNumber(1)
  set version($core.int v) { $_setSignedInt32(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasVersion() => $_has(0);
  @$pb.TagNumber(1)
  void clearVersion() => clearField(1);

  @$pb.TagNumber(2)
  $core.String get description => $_getSZ(1);
  @$pb.TagNumber(2)
  set description($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasDescription() => $_has(1);
  @$pb.TagNumber(2)
  void clearDescription() => clearField(2);

  @$pb.TagNumber(3)
  $core.String get sql => $_getSZ(2);
  @$pb.TagNumber(3)
  set sql($core.String v) { $_setString(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasSql() => $_has(2);
  @$pb.TagNumber(3)
  void clearSql() => clearField(3);
}

class KdsStatusChange extends $pb.GeneratedMessage {
  factory KdsStatusChange({
    $core.int? tableId,
    $core.Iterable<$core.int>? articleIds,
    $core.int? newStatusId,
    $core.String? sourceTermId,
    $core.Iterable<$core.String>? menuPlateUpdates,
  }) {
    final $result = create();
    if (tableId != null) {
      $result.tableId = tableId;
    }
    if (articleIds != null) {
      $result.articleIds.addAll(articleIds);
    }
    if (newStatusId != null) {
      $result.newStatusId = newStatusId;
    }
    if (sourceTermId != null) {
      $result.sourceTermId = sourceTermId;
    }
    if (menuPlateUpdates != null) {
      $result.menuPlateUpdates.addAll(menuPlateUpdates);
    }
    return $result;
  }
  KdsStatusChange._() : super();
  factory KdsStatusChange.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory KdsStatusChange.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'KdsStatusChange', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..a<$core.int>(1, _omitFieldNames ? '' : 'tableId', $pb.PbFieldType.O3)
    ..p<$core.int>(2, _omitFieldNames ? '' : 'articleIds', $pb.PbFieldType.K3)
    ..a<$core.int>(3, _omitFieldNames ? '' : 'newStatusId', $pb.PbFieldType.O3)
    ..aOS(4, _omitFieldNames ? '' : 'sourceTermId')
    ..p<$core.String>(5, _omitFieldNames ? '' : 'menuPlateUpdates', $pb.PbFieldType.PS)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  KdsStatusChange clone() => KdsStatusChange()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  KdsStatusChange copyWith(void Function(KdsStatusChange) updates) => super.copyWith((message) => updates(message as KdsStatusChange)) as KdsStatusChange;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static KdsStatusChange create() => KdsStatusChange._();
  KdsStatusChange createEmptyInstance() => create();
  static $pb.PbList<KdsStatusChange> createRepeated() => $pb.PbList<KdsStatusChange>();
  @$core.pragma('dart2js:noInline')
  static KdsStatusChange getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<KdsStatusChange>(create);
  static KdsStatusChange? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get tableId => $_getIZ(0);
  @$pb.TagNumber(1)
  set tableId($core.int v) { $_setSignedInt32(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasTableId() => $_has(0);
  @$pb.TagNumber(1)
  void clearTableId() => clearField(1);

  @$pb.TagNumber(2)
  $core.List<$core.int> get articleIds => $_getList(1);

  @$pb.TagNumber(3)
  $core.int get newStatusId => $_getIZ(2);
  @$pb.TagNumber(3)
  set newStatusId($core.int v) { $_setSignedInt32(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasNewStatusId() => $_has(2);
  @$pb.TagNumber(3)
  void clearNewStatusId() => clearField(3);

  @$pb.TagNumber(4)
  $core.String get sourceTermId => $_getSZ(3);
  @$pb.TagNumber(4)
  set sourceTermId($core.String v) { $_setString(3, v); }
  @$pb.TagNumber(4)
  $core.bool hasSourceTermId() => $_has(3);
  @$pb.TagNumber(4)
  void clearSourceTermId() => clearField(4);

  @$core.Deprecated('Use clearField instead')
  void clearMenuPlateUpdates() => clearField(5);

  @$pb.TagNumber(5)
  $core.List<$core.String> get menuPlateUpdates => $_getList(4);
}

class LayoutChanged extends $pb.GeneratedMessage {
  factory LayoutChanged({
    $core.int? layoutId,
    GenericRecord? layout,
    $core.String? action,
    $core.String? fromTermId,
    $core.Iterable<GenericRecord>? newTables,
    $core.Iterable<$core.int>? deletedTableIds,
  }) {
    final $result = create();
    if (layoutId != null) {
      $result.layoutId = layoutId;
    }
    if (layout != null) {
      $result.layout = layout;
    }
    if (action != null) {
      $result.action = action;
    }
    if (fromTermId != null) {
      $result.fromTermId = fromTermId;
    }
    if (newTables != null) {
      $result.newTables.addAll(newTables);
    }
    if (deletedTableIds != null) {
      $result.deletedTableIds.addAll(deletedTableIds);
    }
    return $result;
  }
  LayoutChanged._() : super();
  factory LayoutChanged.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory LayoutChanged.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'LayoutChanged', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..a<$core.int>(1, _omitFieldNames ? '' : 'layoutId', $pb.PbFieldType.O3)
    ..aOM<GenericRecord>(2, _omitFieldNames ? '' : 'layout', subBuilder: GenericRecord.create)
    ..aOS(3, _omitFieldNames ? '' : 'action')
    ..aOS(4, _omitFieldNames ? '' : 'fromTermId')
    ..pc<GenericRecord>(5, _omitFieldNames ? '' : 'newTables', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..p<$core.int>(6, _omitFieldNames ? '' : 'deletedTableIds', $pb.PbFieldType.K3)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  LayoutChanged clone() => LayoutChanged()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  LayoutChanged copyWith(void Function(LayoutChanged) updates) => super.copyWith((message) => updates(message as LayoutChanged)) as LayoutChanged;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static LayoutChanged create() => LayoutChanged._();
  LayoutChanged createEmptyInstance() => create();
  static $pb.PbList<LayoutChanged> createRepeated() => $pb.PbList<LayoutChanged>();
  @$core.pragma('dart2js:noInline')
  static LayoutChanged getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<LayoutChanged>(create);
  static LayoutChanged? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get layoutId => $_getIZ(0);
  @$pb.TagNumber(1)
  set layoutId($core.int v) { $_setSignedInt32(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasLayoutId() => $_has(0);
  @$pb.TagNumber(1)
  void clearLayoutId() => clearField(1);

  @$pb.TagNumber(2)
  GenericRecord get layout => $_getN(1);
  @$pb.TagNumber(2)
  set layout(GenericRecord v) { setField(2, v); }
  @$pb.TagNumber(2)
  $core.bool hasLayout() => $_has(1);
  @$pb.TagNumber(2)
  void clearLayout() => clearField(2);
  @$pb.TagNumber(2)
  GenericRecord ensureLayout() => $_ensure(1);

  /// / One of: created, updated, deleted, activated
  @$pb.TagNumber(3)
  $core.String get action => $_getSZ(2);
  @$pb.TagNumber(3)
  set action($core.String v) { $_setString(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasAction() => $_has(2);
  @$pb.TagNumber(3)
  void clearAction() => clearField(3);

  @$pb.TagNumber(4)
  $core.String get fromTermId => $_getSZ(3);
  @$pb.TagNumber(4)
  set fromTermId($core.String v) { $_setString(3, v); }
  @$pb.TagNumber(4)
  $core.bool hasFromTermId() => $_has(3);
  @$pb.TagNumber(4)
  void clearFromTermId() => clearField(4);

  @$pb.TagNumber(5)
  $core.List<GenericRecord> get newTables => $_getList(4);

  @$pb.TagNumber(6)
  $core.List<$core.int> get deletedTableIds => $_getList(5);
}

class DiningAreaChanged extends $pb.GeneratedMessage {
  factory DiningAreaChanged({
    $core.int? areaId,
    GenericRecord? area,
    $core.String? action,
    $core.String? fromTermId,
  }) {
    final $result = create();
    if (areaId != null) {
      $result.areaId = areaId;
    }
    if (area != null) {
      $result.area = area;
    }
    if (action != null) {
      $result.action = action;
    }
    if (fromTermId != null) {
      $result.fromTermId = fromTermId;
    }
    return $result;
  }
  DiningAreaChanged._() : super();
  factory DiningAreaChanged.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory DiningAreaChanged.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'DiningAreaChanged', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..a<$core.int>(1, _omitFieldNames ? '' : 'areaId', $pb.PbFieldType.O3)
    ..aOM<GenericRecord>(2, _omitFieldNames ? '' : 'area', subBuilder: GenericRecord.create)
    ..aOS(3, _omitFieldNames ? '' : 'action')
    ..aOS(4, _omitFieldNames ? '' : 'fromTermId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  DiningAreaChanged clone() => DiningAreaChanged()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  DiningAreaChanged copyWith(void Function(DiningAreaChanged) updates) => super.copyWith((message) => updates(message as DiningAreaChanged)) as DiningAreaChanged;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static DiningAreaChanged create() => DiningAreaChanged._();
  DiningAreaChanged createEmptyInstance() => create();
  static $pb.PbList<DiningAreaChanged> createRepeated() => $pb.PbList<DiningAreaChanged>();
  @$core.pragma('dart2js:noInline')
  static DiningAreaChanged getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<DiningAreaChanged>(create);
  static DiningAreaChanged? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get areaId => $_getIZ(0);
  @$pb.TagNumber(1)
  set areaId($core.int v) { $_setSignedInt32(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasAreaId() => $_has(0);
  @$pb.TagNumber(1)
  void clearAreaId() => clearField(1);

  @$pb.TagNumber(2)
  GenericRecord get area => $_getN(1);
  @$pb.TagNumber(2)
  set area(GenericRecord v) { setField(2, v); }
  @$pb.TagNumber(2)
  $core.bool hasArea() => $_has(1);
  @$pb.TagNumber(2)
  void clearArea() => clearField(2);
  @$pb.TagNumber(2)
  GenericRecord ensureArea() => $_ensure(1);

  @$pb.TagNumber(3)
  $core.String get action => $_getSZ(2);
  @$pb.TagNumber(3)
  set action($core.String v) { $_setString(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasAction() => $_has(2);
  @$pb.TagNumber(3)
  void clearAction() => clearField(3);

  @$pb.TagNumber(4)
  $core.String get fromTermId => $_getSZ(3);
  @$pb.TagNumber(4)
  set fromTermId($core.String v) { $_setString(3, v); }
  @$pb.TagNumber(4)
  $core.bool hasFromTermId() => $_has(3);
  @$pb.TagNumber(4)
  void clearFromTermId() => clearField(4);
}

class RequestAllLayouts extends $pb.GeneratedMessage {
  factory RequestAllLayouts({
    $core.String? requestId,
    $core.String? requestingTermId,
  }) {
    final $result = create();
    if (requestId != null) {
      $result.requestId = requestId;
    }
    if (requestingTermId != null) {
      $result.requestingTermId = requestingTermId;
    }
    return $result;
  }
  RequestAllLayouts._() : super();
  factory RequestAllLayouts.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory RequestAllLayouts.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'RequestAllLayouts', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..aOS(2, _omitFieldNames ? '' : 'requestingTermId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  RequestAllLayouts clone() => RequestAllLayouts()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  RequestAllLayouts copyWith(void Function(RequestAllLayouts) updates) => super.copyWith((message) => updates(message as RequestAllLayouts)) as RequestAllLayouts;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RequestAllLayouts create() => RequestAllLayouts._();
  RequestAllLayouts createEmptyInstance() => create();
  static $pb.PbList<RequestAllLayouts> createRepeated() => $pb.PbList<RequestAllLayouts>();
  @$core.pragma('dart2js:noInline')
  static RequestAllLayouts getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<RequestAllLayouts>(create);
  static RequestAllLayouts? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => clearField(1);

  @$pb.TagNumber(2)
  $core.String get requestingTermId => $_getSZ(1);
  @$pb.TagNumber(2)
  set requestingTermId($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasRequestingTermId() => $_has(1);
  @$pb.TagNumber(2)
  void clearRequestingTermId() => clearField(2);
}

class LayoutsResponse extends $pb.GeneratedMessage {
  factory LayoutsResponse({
    $core.String? requestId,
    $core.Iterable<GenericRecord>? layouts,
  }) {
    final $result = create();
    if (requestId != null) {
      $result.requestId = requestId;
    }
    if (layouts != null) {
      $result.layouts.addAll(layouts);
    }
    return $result;
  }
  LayoutsResponse._() : super();
  factory LayoutsResponse.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory LayoutsResponse.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'LayoutsResponse', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..pc<GenericRecord>(2, _omitFieldNames ? '' : 'layouts', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  LayoutsResponse clone() => LayoutsResponse()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  LayoutsResponse copyWith(void Function(LayoutsResponse) updates) => super.copyWith((message) => updates(message as LayoutsResponse)) as LayoutsResponse;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static LayoutsResponse create() => LayoutsResponse._();
  LayoutsResponse createEmptyInstance() => create();
  static $pb.PbList<LayoutsResponse> createRepeated() => $pb.PbList<LayoutsResponse>();
  @$core.pragma('dart2js:noInline')
  static LayoutsResponse getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<LayoutsResponse>(create);
  static LayoutsResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => clearField(1);

  @$pb.TagNumber(2)
  $core.List<GenericRecord> get layouts => $_getList(1);
}

class RequestAllTables extends $pb.GeneratedMessage {
  factory RequestAllTables({
    $core.String? requestId,
    $core.String? requestingTermId,
  }) {
    final $result = create();
    if (requestId != null) {
      $result.requestId = requestId;
    }
    if (requestingTermId != null) {
      $result.requestingTermId = requestingTermId;
    }
    return $result;
  }
  RequestAllTables._() : super();
  factory RequestAllTables.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory RequestAllTables.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'RequestAllTables', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..aOS(2, _omitFieldNames ? '' : 'requestingTermId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  RequestAllTables clone() => RequestAllTables()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  RequestAllTables copyWith(void Function(RequestAllTables) updates) => super.copyWith((message) => updates(message as RequestAllTables)) as RequestAllTables;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RequestAllTables create() => RequestAllTables._();
  RequestAllTables createEmptyInstance() => create();
  static $pb.PbList<RequestAllTables> createRepeated() => $pb.PbList<RequestAllTables>();
  @$core.pragma('dart2js:noInline')
  static RequestAllTables getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<RequestAllTables>(create);
  static RequestAllTables? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => clearField(1);

  @$pb.TagNumber(2)
  $core.String get requestingTermId => $_getSZ(1);
  @$pb.TagNumber(2)
  set requestingTermId($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasRequestingTermId() => $_has(1);
  @$pb.TagNumber(2)
  void clearRequestingTermId() => clearField(2);
}

class TablesResponse extends $pb.GeneratedMessage {
  factory TablesResponse({
    $core.String? requestId,
    $core.Iterable<GenericRecord>? tables,
  }) {
    final $result = create();
    if (requestId != null) {
      $result.requestId = requestId;
    }
    if (tables != null) {
      $result.tables.addAll(tables);
    }
    return $result;
  }
  TablesResponse._() : super();
  factory TablesResponse.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory TablesResponse.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'TablesResponse', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..pc<GenericRecord>(2, _omitFieldNames ? '' : 'tables', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  TablesResponse clone() => TablesResponse()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  TablesResponse copyWith(void Function(TablesResponse) updates) => super.copyWith((message) => updates(message as TablesResponse)) as TablesResponse;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static TablesResponse create() => TablesResponse._();
  TablesResponse createEmptyInstance() => create();
  static $pb.PbList<TablesResponse> createRepeated() => $pb.PbList<TablesResponse>();
  @$core.pragma('dart2js:noInline')
  static TablesResponse getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<TablesResponse>(create);
  static TablesResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => clearField(1);

  @$pb.TagNumber(2)
  $core.List<GenericRecord> get tables => $_getList(1);
}

class RequestAllDiningAreas extends $pb.GeneratedMessage {
  factory RequestAllDiningAreas({
    $core.String? requestId,
    $core.String? requestingTermId,
  }) {
    final $result = create();
    if (requestId != null) {
      $result.requestId = requestId;
    }
    if (requestingTermId != null) {
      $result.requestingTermId = requestingTermId;
    }
    return $result;
  }
  RequestAllDiningAreas._() : super();
  factory RequestAllDiningAreas.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory RequestAllDiningAreas.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'RequestAllDiningAreas', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..aOS(2, _omitFieldNames ? '' : 'requestingTermId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  RequestAllDiningAreas clone() => RequestAllDiningAreas()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  RequestAllDiningAreas copyWith(void Function(RequestAllDiningAreas) updates) => super.copyWith((message) => updates(message as RequestAllDiningAreas)) as RequestAllDiningAreas;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RequestAllDiningAreas create() => RequestAllDiningAreas._();
  RequestAllDiningAreas createEmptyInstance() => create();
  static $pb.PbList<RequestAllDiningAreas> createRepeated() => $pb.PbList<RequestAllDiningAreas>();
  @$core.pragma('dart2js:noInline')
  static RequestAllDiningAreas getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<RequestAllDiningAreas>(create);
  static RequestAllDiningAreas? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => clearField(1);

  @$pb.TagNumber(2)
  $core.String get requestingTermId => $_getSZ(1);
  @$pb.TagNumber(2)
  set requestingTermId($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasRequestingTermId() => $_has(1);
  @$pb.TagNumber(2)
  void clearRequestingTermId() => clearField(2);
}

class DiningAreasResponse extends $pb.GeneratedMessage {
  factory DiningAreasResponse({
    $core.String? requestId,
    $core.Iterable<GenericRecord>? diningAreas,
  }) {
    final $result = create();
    if (requestId != null) {
      $result.requestId = requestId;
    }
    if (diningAreas != null) {
      $result.diningAreas.addAll(diningAreas);
    }
    return $result;
  }
  DiningAreasResponse._() : super();
  factory DiningAreasResponse.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory DiningAreasResponse.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'DiningAreasResponse', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..pc<GenericRecord>(2, _omitFieldNames ? '' : 'diningAreas', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  DiningAreasResponse clone() => DiningAreasResponse()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  DiningAreasResponse copyWith(void Function(DiningAreasResponse) updates) => super.copyWith((message) => updates(message as DiningAreasResponse)) as DiningAreasResponse;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static DiningAreasResponse create() => DiningAreasResponse._();
  DiningAreasResponse createEmptyInstance() => create();
  static $pb.PbList<DiningAreasResponse> createRepeated() => $pb.PbList<DiningAreasResponse>();
  @$core.pragma('dart2js:noInline')
  static DiningAreasResponse getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<DiningAreasResponse>(create);
  static DiningAreasResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => clearField(1);

  @$pb.TagNumber(2)
  $core.List<GenericRecord> get diningAreas => $_getList(1);
}

class PrintKitchenTicket extends $pb.GeneratedMessage {
  factory PrintKitchenTicket({
    $core.int? tableNumber,
    $core.String? tableName,
    $core.String? operatorName,
    $core.int? parentTableId,
    $core.int? subtableNumber,
    $core.Iterable<GenericRecord>? articles,
    $core.bool? isCancellation,
    $core.String? sourceTermId,
  }) {
    final $result = create();
    if (tableNumber != null) {
      $result.tableNumber = tableNumber;
    }
    if (tableName != null) {
      $result.tableName = tableName;
    }
    if (operatorName != null) {
      $result.operatorName = operatorName;
    }
    if (parentTableId != null) {
      $result.parentTableId = parentTableId;
    }
    if (subtableNumber != null) {
      $result.subtableNumber = subtableNumber;
    }
    if (articles != null) {
      $result.articles.addAll(articles);
    }
    if (isCancellation != null) {
      $result.isCancellation = isCancellation;
    }
    if (sourceTermId != null) {
      $result.sourceTermId = sourceTermId;
    }
    return $result;
  }
  PrintKitchenTicket._() : super();
  factory PrintKitchenTicket.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory PrintKitchenTicket.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'PrintKitchenTicket', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..a<$core.int>(1, _omitFieldNames ? '' : 'tableNumber', $pb.PbFieldType.O3)
    ..aOS(2, _omitFieldNames ? '' : 'tableName')
    ..aOS(3, _omitFieldNames ? '' : 'operatorName')
    ..a<$core.int>(4, _omitFieldNames ? '' : 'parentTableId', $pb.PbFieldType.O3)
    ..a<$core.int>(5, _omitFieldNames ? '' : 'subtableNumber', $pb.PbFieldType.O3)
    ..pc<GenericRecord>(6, _omitFieldNames ? '' : 'articles', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..aOB(7, _omitFieldNames ? '' : 'isCancellation')
    ..aOS(8, _omitFieldNames ? '' : 'sourceTermId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  PrintKitchenTicket clone() => PrintKitchenTicket()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  PrintKitchenTicket copyWith(void Function(PrintKitchenTicket) updates) => super.copyWith((message) => updates(message as PrintKitchenTicket)) as PrintKitchenTicket;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static PrintKitchenTicket create() => PrintKitchenTicket._();
  PrintKitchenTicket createEmptyInstance() => create();
  static $pb.PbList<PrintKitchenTicket> createRepeated() => $pb.PbList<PrintKitchenTicket>();
  @$core.pragma('dart2js:noInline')
  static PrintKitchenTicket getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<PrintKitchenTicket>(create);
  static PrintKitchenTicket? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get tableNumber => $_getIZ(0);
  @$pb.TagNumber(1)
  set tableNumber($core.int v) { $_setSignedInt32(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasTableNumber() => $_has(0);
  @$pb.TagNumber(1)
  void clearTableNumber() => clearField(1);

  @$pb.TagNumber(2)
  $core.String get tableName => $_getSZ(1);
  @$pb.TagNumber(2)
  set tableName($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasTableName() => $_has(1);
  @$pb.TagNumber(2)
  void clearTableName() => clearField(2);

  @$pb.TagNumber(3)
  $core.String get operatorName => $_getSZ(2);
  @$pb.TagNumber(3)
  set operatorName($core.String v) { $_setString(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasOperatorName() => $_has(2);
  @$pb.TagNumber(3)
  void clearOperatorName() => clearField(3);

  @$pb.TagNumber(4)
  $core.int get parentTableId => $_getIZ(3);
  @$pb.TagNumber(4)
  set parentTableId($core.int v) { $_setSignedInt32(3, v); }
  @$pb.TagNumber(4)
  $core.bool hasParentTableId() => $_has(3);
  @$pb.TagNumber(4)
  void clearParentTableId() => clearField(4);

  @$pb.TagNumber(5)
  $core.int get subtableNumber => $_getIZ(4);
  @$pb.TagNumber(5)
  set subtableNumber($core.int v) { $_setSignedInt32(4, v); }
  @$pb.TagNumber(5)
  $core.bool hasSubtableNumber() => $_has(4);
  @$pb.TagNumber(5)
  void clearSubtableNumber() => clearField(5);

  @$pb.TagNumber(6)
  $core.List<GenericRecord> get articles => $_getList(5);

  @$pb.TagNumber(7)
  $core.bool get isCancellation => $_getBF(6);
  @$pb.TagNumber(7)
  set isCancellation($core.bool v) { $_setBool(6, v); }
  @$pb.TagNumber(7)
  $core.bool hasIsCancellation() => $_has(6);
  @$pb.TagNumber(7)
  void clearIsCancellation() => clearField(7);

  @$pb.TagNumber(8)
  $core.String get sourceTermId => $_getSZ(7);
  @$pb.TagNumber(8)
  set sourceTermId($core.String v) { $_setString(7, v); }
  @$pb.TagNumber(8)
  $core.bool hasSourceTermId() => $_has(7);
  @$pb.TagNumber(8)
  void clearSourceTermId() => clearField(8);
}

class ReprintInvoice extends $pb.GeneratedMessage {
  factory ReprintInvoice({
    $core.String? invoiceNumber,
    $core.String? sourceTermId,
  }) {
    final $result = create();
    if (invoiceNumber != null) {
      $result.invoiceNumber = invoiceNumber;
    }
    if (sourceTermId != null) {
      $result.sourceTermId = sourceTermId;
    }
    return $result;
  }
  ReprintInvoice._() : super();
  factory ReprintInvoice.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory ReprintInvoice.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'ReprintInvoice', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'invoiceNumber')
    ..aOS(2, _omitFieldNames ? '' : 'sourceTermId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  ReprintInvoice clone() => ReprintInvoice()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  ReprintInvoice copyWith(void Function(ReprintInvoice) updates) => super.copyWith((message) => updates(message as ReprintInvoice)) as ReprintInvoice;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static ReprintInvoice create() => ReprintInvoice._();
  ReprintInvoice createEmptyInstance() => create();
  static $pb.PbList<ReprintInvoice> createRepeated() => $pb.PbList<ReprintInvoice>();
  @$core.pragma('dart2js:noInline')
  static ReprintInvoice getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<ReprintInvoice>(create);
  static ReprintInvoice? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get invoiceNumber => $_getSZ(0);
  @$pb.TagNumber(1)
  set invoiceNumber($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasInvoiceNumber() => $_has(0);
  @$pb.TagNumber(1)
  void clearInvoiceNumber() => clearField(1);

  @$pb.TagNumber(2)
  $core.String get sourceTermId => $_getSZ(1);
  @$pb.TagNumber(2)
  set sourceTermId($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasSourceTermId() => $_has(1);
  @$pb.TagNumber(2)
  void clearSourceTermId() => clearField(2);
}

class PrintProforma extends $pb.GeneratedMessage {
  factory PrintProforma({
    $core.int? tableId,
    $core.String? sourceTermId,
  }) {
    final $result = create();
    if (tableId != null) {
      $result.tableId = tableId;
    }
    if (sourceTermId != null) {
      $result.sourceTermId = sourceTermId;
    }
    return $result;
  }
  PrintProforma._() : super();
  factory PrintProforma.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory PrintProforma.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'PrintProforma', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..a<$core.int>(1, _omitFieldNames ? '' : 'tableId', $pb.PbFieldType.O3)
    ..aOS(2, _omitFieldNames ? '' : 'sourceTermId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  PrintProforma clone() => PrintProforma()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  PrintProforma copyWith(void Function(PrintProforma) updates) => super.copyWith((message) => updates(message as PrintProforma)) as PrintProforma;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static PrintProforma create() => PrintProforma._();
  PrintProforma createEmptyInstance() => create();
  static $pb.PbList<PrintProforma> createRepeated() => $pb.PbList<PrintProforma>();
  @$core.pragma('dart2js:noInline')
  static PrintProforma getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<PrintProforma>(create);
  static PrintProforma? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get tableId => $_getIZ(0);
  @$pb.TagNumber(1)
  set tableId($core.int v) { $_setSignedInt32(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasTableId() => $_has(0);
  @$pb.TagNumber(1)
  void clearTableId() => clearField(1);

  @$pb.TagNumber(2)
  $core.String get sourceTermId => $_getSZ(1);
  @$pb.TagNumber(2)
  set sourceTermId($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasSourceTermId() => $_has(1);
  @$pb.TagNumber(2)
  void clearSourceTermId() => clearField(2);
}

class RequestInvoiceNumber extends $pb.GeneratedMessage {
  factory RequestInvoiceNumber({
    $core.String? requestId,
    $core.String? invoiceType,
    $core.String? series,
    $core.String? requestingTermId,
  }) {
    final $result = create();
    if (requestId != null) {
      $result.requestId = requestId;
    }
    if (invoiceType != null) {
      $result.invoiceType = invoiceType;
    }
    if (series != null) {
      $result.series = series;
    }
    if (requestingTermId != null) {
      $result.requestingTermId = requestingTermId;
    }
    return $result;
  }
  RequestInvoiceNumber._() : super();
  factory RequestInvoiceNumber.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory RequestInvoiceNumber.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'RequestInvoiceNumber', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..aOS(2, _omitFieldNames ? '' : 'invoiceType')
    ..aOS(3, _omitFieldNames ? '' : 'series')
    ..aOS(4, _omitFieldNames ? '' : 'requestingTermId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  RequestInvoiceNumber clone() => RequestInvoiceNumber()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  RequestInvoiceNumber copyWith(void Function(RequestInvoiceNumber) updates) => super.copyWith((message) => updates(message as RequestInvoiceNumber)) as RequestInvoiceNumber;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RequestInvoiceNumber create() => RequestInvoiceNumber._();
  RequestInvoiceNumber createEmptyInstance() => create();
  static $pb.PbList<RequestInvoiceNumber> createRepeated() => $pb.PbList<RequestInvoiceNumber>();
  @$core.pragma('dart2js:noInline')
  static RequestInvoiceNumber getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<RequestInvoiceNumber>(create);
  static RequestInvoiceNumber? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => clearField(1);

  @$pb.TagNumber(2)
  $core.String get invoiceType => $_getSZ(1);
  @$pb.TagNumber(2)
  set invoiceType($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasInvoiceType() => $_has(1);
  @$pb.TagNumber(2)
  void clearInvoiceType() => clearField(2);

  @$pb.TagNumber(3)
  $core.String get series => $_getSZ(2);
  @$pb.TagNumber(3)
  set series($core.String v) { $_setString(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasSeries() => $_has(2);
  @$pb.TagNumber(3)
  void clearSeries() => clearField(3);

  @$pb.TagNumber(4)
  $core.String get requestingTermId => $_getSZ(3);
  @$pb.TagNumber(4)
  set requestingTermId($core.String v) { $_setString(3, v); }
  @$pb.TagNumber(4)
  $core.bool hasRequestingTermId() => $_has(3);
  @$pb.TagNumber(4)
  void clearRequestingTermId() => clearField(4);
}

class InvoiceNumberResponse extends $pb.GeneratedMessage {
  factory InvoiceNumberResponse({
    $core.String? requestId,
    $core.String? invoiceNumber,
    $core.int? nextNumber,
  }) {
    final $result = create();
    if (requestId != null) {
      $result.requestId = requestId;
    }
    if (invoiceNumber != null) {
      $result.invoiceNumber = invoiceNumber;
    }
    if (nextNumber != null) {
      $result.nextNumber = nextNumber;
    }
    return $result;
  }
  InvoiceNumberResponse._() : super();
  factory InvoiceNumberResponse.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory InvoiceNumberResponse.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'InvoiceNumberResponse', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..aOS(2, _omitFieldNames ? '' : 'invoiceNumber')
    ..a<$core.int>(3, _omitFieldNames ? '' : 'nextNumber', $pb.PbFieldType.O3)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  InvoiceNumberResponse clone() => InvoiceNumberResponse()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  InvoiceNumberResponse copyWith(void Function(InvoiceNumberResponse) updates) => super.copyWith((message) => updates(message as InvoiceNumberResponse)) as InvoiceNumberResponse;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static InvoiceNumberResponse create() => InvoiceNumberResponse._();
  InvoiceNumberResponse createEmptyInstance() => create();
  static $pb.PbList<InvoiceNumberResponse> createRepeated() => $pb.PbList<InvoiceNumberResponse>();
  @$core.pragma('dart2js:noInline')
  static InvoiceNumberResponse getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<InvoiceNumberResponse>(create);
  static InvoiceNumberResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => clearField(1);

  @$pb.TagNumber(2)
  $core.String get invoiceNumber => $_getSZ(1);
  @$pb.TagNumber(2)
  set invoiceNumber($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasInvoiceNumber() => $_has(1);
  @$pb.TagNumber(2)
  void clearInvoiceNumber() => clearField(2);

  @$pb.TagNumber(3)
  $core.int get nextNumber => $_getIZ(2);
  @$pb.TagNumber(3)
  set nextNumber($core.int v) { $_setSignedInt32(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasNextNumber() => $_has(2);
  @$pb.TagNumber(3)
  void clearNextNumber() => clearField(3);
}

class RequestAllTableStates extends $pb.GeneratedMessage {
  factory RequestAllTableStates({
    $core.String? requestId,
    $core.String? requestingTermId,
  }) {
    final $result = create();
    if (requestId != null) {
      $result.requestId = requestId;
    }
    if (requestingTermId != null) {
      $result.requestingTermId = requestingTermId;
    }
    return $result;
  }
  RequestAllTableStates._() : super();
  factory RequestAllTableStates.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory RequestAllTableStates.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'RequestAllTableStates', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..aOS(2, _omitFieldNames ? '' : 'requestingTermId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  RequestAllTableStates clone() => RequestAllTableStates()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  RequestAllTableStates copyWith(void Function(RequestAllTableStates) updates) => super.copyWith((message) => updates(message as RequestAllTableStates)) as RequestAllTableStates;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static RequestAllTableStates create() => RequestAllTableStates._();
  RequestAllTableStates createEmptyInstance() => create();
  static $pb.PbList<RequestAllTableStates> createRepeated() => $pb.PbList<RequestAllTableStates>();
  @$core.pragma('dart2js:noInline')
  static RequestAllTableStates getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<RequestAllTableStates>(create);
  static RequestAllTableStates? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => clearField(1);

  @$pb.TagNumber(2)
  $core.String get requestingTermId => $_getSZ(1);
  @$pb.TagNumber(2)
  set requestingTermId($core.String v) { $_setString(1, v); }
  @$pb.TagNumber(2)
  $core.bool hasRequestingTermId() => $_has(1);
  @$pb.TagNumber(2)
  void clearRequestingTermId() => clearField(2);
}

class TableStatesResponse extends $pb.GeneratedMessage {
  factory TableStatesResponse({
    $core.String? requestId,
    $core.Iterable<GenericRecord>? tableStates,
    $core.Iterable<GenericRecord>? subtables,
  }) {
    final $result = create();
    if (requestId != null) {
      $result.requestId = requestId;
    }
    if (tableStates != null) {
      $result.tableStates.addAll(tableStates);
    }
    if (subtables != null) {
      $result.subtables.addAll(subtables);
    }
    return $result;
  }
  TableStatesResponse._() : super();
  factory TableStatesResponse.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory TableStatesResponse.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'TableStatesResponse', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'requestId')
    ..pc<GenericRecord>(2, _omitFieldNames ? '' : 'tableStates', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..pc<GenericRecord>(3, _omitFieldNames ? '' : 'subtables', $pb.PbFieldType.PM, subBuilder: GenericRecord.create)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  TableStatesResponse clone() => TableStatesResponse()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  TableStatesResponse copyWith(void Function(TableStatesResponse) updates) => super.copyWith((message) => updates(message as TableStatesResponse)) as TableStatesResponse;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static TableStatesResponse create() => TableStatesResponse._();
  TableStatesResponse createEmptyInstance() => create();
  static $pb.PbList<TableStatesResponse> createRepeated() => $pb.PbList<TableStatesResponse>();
  @$core.pragma('dart2js:noInline')
  static TableStatesResponse getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<TableStatesResponse>(create);
  static TableStatesResponse? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get requestId => $_getSZ(0);
  @$pb.TagNumber(1)
  set requestId($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasRequestId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRequestId() => clearField(1);

  @$pb.TagNumber(2)
  $core.List<GenericRecord> get tableStates => $_getList(1);

  @$pb.TagNumber(3)
  $core.List<GenericRecord> get subtables => $_getList(2);
}

class PaymentStateChanged extends $pb.GeneratedMessage {
  factory PaymentStateChanged({
    $core.int? tableNumber,
    GenericRecord? paymentState,
    $core.String? sourceTermId,
  }) {
    final $result = create();
    if (tableNumber != null) {
      $result.tableNumber = tableNumber;
    }
    if (paymentState != null) {
      $result.paymentState = paymentState;
    }
    if (sourceTermId != null) {
      $result.sourceTermId = sourceTermId;
    }
    return $result;
  }
  PaymentStateChanged._() : super();
  factory PaymentStateChanged.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory PaymentStateChanged.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'PaymentStateChanged', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..a<$core.int>(1, _omitFieldNames ? '' : 'tableNumber', $pb.PbFieldType.O3)
    ..aOM<GenericRecord>(2, _omitFieldNames ? '' : 'paymentState', subBuilder: GenericRecord.create)
    ..aOS(3, _omitFieldNames ? '' : 'sourceTermId')
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  PaymentStateChanged clone() => PaymentStateChanged()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  PaymentStateChanged copyWith(void Function(PaymentStateChanged) updates) => super.copyWith((message) => updates(message as PaymentStateChanged)) as PaymentStateChanged;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static PaymentStateChanged create() => PaymentStateChanged._();
  PaymentStateChanged createEmptyInstance() => create();
  static $pb.PbList<PaymentStateChanged> createRepeated() => $pb.PbList<PaymentStateChanged>();
  @$core.pragma('dart2js:noInline')
  static PaymentStateChanged getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<PaymentStateChanged>(create);
  static PaymentStateChanged? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get tableNumber => $_getIZ(0);
  @$pb.TagNumber(1)
  set tableNumber($core.int v) { $_setSignedInt32(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasTableNumber() => $_has(0);
  @$pb.TagNumber(1)
  void clearTableNumber() => clearField(1);

  @$pb.TagNumber(2)
  GenericRecord get paymentState => $_getN(1);
  @$pb.TagNumber(2)
  set paymentState(GenericRecord v) { setField(2, v); }
  @$pb.TagNumber(2)
  $core.bool hasPaymentState() => $_has(1);
  @$pb.TagNumber(2)
  void clearPaymentState() => clearField(2);
  @$pb.TagNumber(2)
  GenericRecord ensurePaymentState() => $_ensure(1);

  @$pb.TagNumber(3)
  $core.String get sourceTermId => $_getSZ(2);
  @$pb.TagNumber(3)
  set sourceTermId($core.String v) { $_setString(2, v); }
  @$pb.TagNumber(3)
  $core.bool hasSourceTermId() => $_has(2);
  @$pb.TagNumber(3)
  void clearSourceTermId() => clearField(3);
}

class SystemEvent extends $pb.GeneratedMessage {
  factory SystemEvent({
    $core.String? eventType,
    GenericRecord? data,
  }) {
    final $result = create();
    if (eventType != null) {
      $result.eventType = eventType;
    }
    if (data != null) {
      $result.data = data;
    }
    return $result;
  }
  SystemEvent._() : super();
  factory SystemEvent.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory SystemEvent.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'SystemEvent', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..aOS(1, _omitFieldNames ? '' : 'eventType')
    ..aOM<GenericRecord>(2, _omitFieldNames ? '' : 'data', subBuilder: GenericRecord.create)
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  SystemEvent clone() => SystemEvent()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  SystemEvent copyWith(void Function(SystemEvent) updates) => super.copyWith((message) => updates(message as SystemEvent)) as SystemEvent;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static SystemEvent create() => SystemEvent._();
  SystemEvent createEmptyInstance() => create();
  static $pb.PbList<SystemEvent> createRepeated() => $pb.PbList<SystemEvent>();
  @$core.pragma('dart2js:noInline')
  static SystemEvent getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<SystemEvent>(create);
  static SystemEvent? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get eventType => $_getSZ(0);
  @$pb.TagNumber(1)
  set eventType($core.String v) { $_setString(0, v); }
  @$pb.TagNumber(1)
  $core.bool hasEventType() => $_has(0);
  @$pb.TagNumber(1)
  void clearEventType() => clearField(1);

  @$pb.TagNumber(2)
  GenericRecord get data => $_getN(1);
  @$pb.TagNumber(2)
  set data(GenericRecord v) { setField(2, v); }
  @$pb.TagNumber(2)
  $core.bool hasData() => $_has(1);
  @$pb.TagNumber(2)
  void clearData() => clearField(2);
  @$pb.TagNumber(2)
  GenericRecord ensureData() => $_ensure(1);
}

/// / Represents a database row as a key→value map.
/// / This preserves the existing schema-agnostic pattern while benefiting
/// / from protobuf's compact binary encoding.
/// /
/// / Values are stored as strings; the receiver converts to the appropriate
/// / DB column type (int, double, bool, DateTime) as it does today with JSON.
class GenericRecord extends $pb.GeneratedMessage {
  factory GenericRecord({
    $core.Map<$core.String, $core.String>? fields,
  }) {
    final $result = create();
    if (fields != null) {
      $result.fields.addAll(fields);
    }
    return $result;
  }
  GenericRecord._() : super();
  factory GenericRecord.fromBuffer($core.List<$core.int> i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromBuffer(i, r);
  factory GenericRecord.fromJson($core.String i, [$pb.ExtensionRegistry r = $pb.ExtensionRegistry.EMPTY]) => create()..mergeFromJson(i, r);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(_omitMessageNames ? '' : 'GenericRecord', package: const $pb.PackageName(_omitMessageNames ? '' : 'tpv3.sync'), createEmptyInstance: create)
    ..m<$core.String, $core.String>(1, _omitFieldNames ? '' : 'fields', entryClassName: 'GenericRecord.FieldsEntry', keyFieldType: $pb.PbFieldType.OS, valueFieldType: $pb.PbFieldType.OS, packageName: const $pb.PackageName('tpv3.sync'))
    ..hasRequiredFields = false
  ;

  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.deepCopy] instead. '
  'Will be removed in next major version')
  GenericRecord clone() => GenericRecord()..mergeFromMessage(this);
  @$core.Deprecated(
  'Using this can add significant overhead to your binary. '
  'Use [GeneratedMessageGenericExtensions.rebuild] instead. '
  'Will be removed in next major version')
  GenericRecord copyWith(void Function(GenericRecord) updates) => super.copyWith((message) => updates(message as GenericRecord)) as GenericRecord;

  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  static GenericRecord create() => GenericRecord._();
  GenericRecord createEmptyInstance() => create();
  static $pb.PbList<GenericRecord> createRepeated() => $pb.PbList<GenericRecord>();
  @$core.pragma('dart2js:noInline')
  static GenericRecord getDefault() => _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<GenericRecord>(create);
  static GenericRecord? _defaultInstance;

  @$pb.TagNumber(1)
  $core.Map<$core.String, $core.String> get fields => $_getMap(0);
}


const _omitFieldNames = $core.bool.fromEnvironment('protobuf.omit_field_names');
const _omitMessageNames = $core.bool.fromEnvironment('protobuf.omit_message_names');
