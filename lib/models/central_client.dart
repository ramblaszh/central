import '../data/db_utils.dart';

/// Represents a registered TPV client in the Central server
class CentralClient {
  int? id;
  String clientId;
  int port;
  String databaseName;
  String? storeId;
  String? displayName;
  bool isActive;
  bool articlesManagedByCentral;
  DateTime? createdAt;
  DateTime? lastConnectedAt;
  DateTime? lastSyncAt;
  String? notes;

  CentralClient({
    this.id,
    required this.clientId,
    required this.port,
    required this.databaseName,
    this.storeId,
    this.displayName,
    this.isActive = true,
    this.articlesManagedByCentral = false,
    this.createdAt,
    this.lastConnectedAt,
    this.lastSyncAt,
    this.notes,
  });

  factory CentralClient.fromMap(Map<String, dynamic> map) => CentralClient(
    id: parseInt(map['ID']),
    clientId: parseString(map['ClientId']) ?? '',
    port: parseInt(map['Port']) ?? 0,
    databaseName: parseString(map['DatabaseName']) ?? '',
    storeId: parseString(map['STOREId']),
    displayName: parseString(map['DisplayName']),
    isActive: parseBool(map['IsActive'], defaultValue: true),
    articlesManagedByCentral: parseBool(map['ArticlesManagedByCentral'], defaultValue: false),
    createdAt: parseDateTime(map['CreatedAt']),
    lastConnectedAt: parseDateTime(map['LastConnectedAt']),
    lastSyncAt: parseDateTime(map['LastSyncAt']),
    notes: parseString(map['Notes']),
  );

  Map<String, dynamic> toMap() => {
    if (id != null) 'ID': id,
    'ClientId': clientId,
    'Port': port,
    'DatabaseName': databaseName,
    'STOREId': storeId,
    'DisplayName': displayName,
    'IsActive': isActive ? 1 : 0,
    'ArticlesManagedByCentral': articlesManagedByCentral ? 1 : 0,
    'LastConnectedAt': lastConnectedAt?.toIso8601String(),
    'LastSyncAt': lastSyncAt?.toIso8601String(),
    'Notes': notes,
  };
}

/// Connection log entry
class ConnectionLogEntry {
  int? id;
  String clientId;
  DateTime connectedAt;
  DateTime? disconnectedAt;
  String? remoteAddress;
  String? deviceId;
  String? status;

  ConnectionLogEntry({
    this.id,
    required this.clientId,
    required this.connectedAt,
    this.disconnectedAt,
    this.remoteAddress,
    this.deviceId,
    this.status,
  });

  factory ConnectionLogEntry.fromMap(Map<String, dynamic> map) => ConnectionLogEntry(
    id: parseInt(map['ID']),
    clientId: parseString(map['ClientId']) ?? '',
    connectedAt: parseDateTime(map['ConnectedAt']) ?? DateTime.now(),
    disconnectedAt: parseDateTime(map['DisconnectedAt']),
    remoteAddress: parseString(map['RemoteAddress']),
    deviceId: parseString(map['DeviceId']),
    status: parseString(map['Status']),
  );
}
