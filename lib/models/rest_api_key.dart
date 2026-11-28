import '../data/db_utils.dart';

/// Represents a REST API key with configurable resource permissions.
///
/// Modelled after PrestaShop Webservice key management:
/// each key has a description, active status, and per-resource
/// permission flags (GET / PUT / POST / DELETE → view / modify / add / delete).
class RestApiKey {
  int? id;
  String key;
  String clientId;
  String description;
  bool isActive;
  DateTime? createdAt;
  DateTime? lastUsedAt;

  /// Per-resource permissions: resource name → set of allowed methods.
  /// e.g. {'Sales': {'GET'}, 'Articles': {'GET','PUT','POST','DELETE'}}
  Map<String, Set<String>> permissions;

  RestApiKey({
    this.id,
    required this.key,
    required this.clientId,
    this.description = '',
    this.isActive = true,
    this.createdAt,
    this.lastUsedAt,
    Map<String, Set<String>>? permissions,
  }) : permissions = permissions ?? {};

  factory RestApiKey.fromMap(Map<String, dynamic> map) => RestApiKey(
        id: parseInt(map['ID']),
        key: parseString(map['ApiKey']) ?? '',
        clientId: parseString(map['ClientId']) ?? '',
        description: parseString(map['Description']) ?? '',
        isActive: parseBool(map['IsActive'], defaultValue: true),
        createdAt: parseDateTime(map['CreatedAt']),
        lastUsedAt: parseDateTime(map['LastUsedAt']),
      );

  Map<String, dynamic> toMap() => {
        if (id != null) 'ID': id,
        'ApiKey': key,
        'ClientId': clientId,
        'Description': description,
        'IsActive': isActive ? 1 : 0,
        'LastUsedAt': lastUsedAt?.toIso8601String(),
      };

  /// Check if this key is allowed to perform [method] on [resource].
  bool isAllowed(String resource, String method) {
    if (!isActive) return false;
    final perms = permissions[resource];
    if (perms == null) return false;
    return perms.contains(method.toUpperCase());
  }
}

/// Single permission row linking a REST API key to a resource + method.
class RestApiKeyPermission {
  int? id;
  int apiKeyId;
  String resource;
  String method; // GET, PUT, POST, DELETE

  RestApiKeyPermission({
    this.id,
    required this.apiKeyId,
    required this.resource,
    required this.method,
  });

  factory RestApiKeyPermission.fromMap(Map<String, dynamic> map) =>
      RestApiKeyPermission(
        id: parseInt(map['ID']),
        apiKeyId: parseInt(map['ApiKeyId']) ?? 0,
        resource: parseString(map['Resource']) ?? '',
        method: parseString(map['Method']) ?? '',
      );

  Map<String, dynamic> toMap() => {
        if (id != null) 'ID': id,
        'ApiKeyId': apiKeyId,
        'Resource': resource,
        'Method': method,
      };
}
