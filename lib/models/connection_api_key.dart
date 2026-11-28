import '../data/db_utils.dart';

/// Represents a connection API key used for TPV sync authentication.
///
/// Completely separate from RestApiKey (used for REST API access).
/// Each key belongs to one client; clients can have multiple keys. The key
/// value is auto-generated. Key types:
///   - "servidor_tienda" – store server connecting to Central
///   - "aplicacion_control" – control application connecting to Central
class ConnectionApiKey {
  int? id;
  String clientId;
  String apiKey;

  /// "servidor_tienda" or "aplicacion_control"
  String keyType;

  /// Terminal identifier – must match on connection
  String termId;

  /// Store identifier – together with TERMId must be unique
  String storeId;
  bool isActive;
  DateTime? createdAt;

  ConnectionApiKey({
    this.id,
    required this.clientId,
    required this.apiKey,
    this.keyType = 'servidor_tienda',
    required this.termId,
    this.storeId = '',
    this.isActive = true,
    this.createdAt,
  });

  factory ConnectionApiKey.fromMap(Map<String, dynamic> map) =>
      ConnectionApiKey(
        id: parseInt(map['ID']),
        clientId: parseString(map['ClientId']) ?? '',
        apiKey: parseString(map['ApiKey']) ?? '',
        keyType: parseString(map['KeyType']) ?? 'servidor_tienda',
        termId: parseString(map['TERMId']) ?? '',
        storeId: parseString(map['STOREId']) ?? '',
        isActive: parseBool(map['IsActive'], defaultValue: true),
        createdAt: parseDateTime(map['CreatedAt']),
      );

  Map<String, dynamic> toMap() => {
        if (id != null) 'ID': id,
        'ClientId': clientId,
        'ApiKey': apiKey,
        'KeyType': keyType,
        'TERMId': termId,
        'STOREId': storeId,
        'IsActive': isActive ? 1 : 0,
      };

  String get keyTypeLabel => keyType == 'aplicacion_control'
      ? 'Aplicación control'
      : 'Servidor tienda';
}
