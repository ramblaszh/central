import 'dart:convert';

const int remoteTpvProtocolVersion = 1;
const String remoteTpvApiPrefix = '/api/remote-tpv/v1';
const String remoteTpvHttpRequestMessageType = 'remote_tpv_http_request';
const String remoteTpvHttpResponseMessageType = 'remote_tpv_http_response';

const int remoteTpvMaxRequestBodyBytes = 10 * 1024 * 1024;
const int remoteTpvMaxResponseBodyBytes = 16 * 1024 * 1024;

const Set<String> remoteTpvRequestMethods = <String>{
  'DELETE',
  'GET',
  'HEAD',
  'PATCH',
  'POST',
  'PUT',
};

const Set<String> remoteTpvForwardRequestHeaders = <String>{
  'accept',
  'content-type',
  'if-match',
  'if-none-match',
  'idempotency-key',
  'x-correlation-id',
};

const Set<String> remoteTpvForwardResponseHeaders = <String>{
  'cache-control',
  'content-disposition',
  'content-type',
  'etag',
  'location',
  'pragma',
  'x-content-type-options',
};

bool isRemoteTpvApiPath(String path) {
  return path == remoteTpvApiPrefix ||
      path.startsWith('$remoteTpvApiPrefix/');
}

String normalizeRemoteTpvPath(Object? value) {
  final path = value?.toString().trim() ?? '';
  if (path.isEmpty || !path.startsWith('/') || path.contains('?')) {
    throw const FormatException('invalid_remote_tpv_path');
  }
  final segments = path.split('/');
  if (segments.any((segment) => segment == '..' || segment == '.')) {
    throw const FormatException('invalid_remote_tpv_path');
  }
  if (!isRemoteTpvApiPath(path)) {
    throw const FormatException('unsupported_remote_tpv_path');
  }
  return path;
}

Map<String, String> sanitizeRemoteTpvHeaders(
  Object? rawHeaders, {
  Set<String> allowed = remoteTpvForwardRequestHeaders,
}) {
  if (rawHeaders is! Map) {
    return const <String, String>{};
  }

  final normalizedAllowed = allowed.map((name) => name.toLowerCase()).toSet();
  final headers = <String, String>{};
  for (final entry in rawHeaders.entries) {
    final name = entry.key?.toString().trim().toLowerCase() ?? '';
    final value = entry.value?.toString().trim() ?? '';
    if (name.isEmpty || value.isEmpty || !normalizedAllowed.contains(name)) {
      continue;
    }
    headers[name] = value;
  }
  return headers;
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key]?.toString().trim() ?? '';
  if (value.isEmpty) {
    throw FormatException('missing_$key');
  }
  return value;
}

List<String> _stringList(Object? value) {
  if (value is! Iterable) {
    return const <String>[];
  }
  return value
      .map((entry) => entry?.toString().trim() ?? '')
      .where((entry) => entry.isNotEmpty)
      .toList(growable: false);
}

class RemoteTpvAuthContext {
  final String userId;
  final String displayName;
  final String clientId;
  final String storeId;
  final String sessionId;
  final String correlationId;
  final List<String> permissions;

  const RemoteTpvAuthContext({
    required this.userId,
    required this.displayName,
    required this.clientId,
    required this.storeId,
    required this.sessionId,
    required this.correlationId,
    required this.permissions,
  });

  factory RemoteTpvAuthContext.fromJson(Map<String, dynamic> json) {
    return RemoteTpvAuthContext(
      userId: _requiredString(json, 'userId'),
      displayName: _requiredString(json, 'displayName'),
      clientId: _requiredString(json, 'clientId'),
      storeId: _requiredString(json, 'storeId'),
      sessionId: _requiredString(json, 'sessionId'),
      correlationId: _requiredString(json, 'correlationId'),
      permissions: _stringList(json['permissions']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'userId': userId,
        'displayName': displayName,
        'clientId': clientId,
        'storeId': storeId,
        'sessionId': sessionId,
        'correlationId': correlationId,
        'permissions': permissions,
      };
}

class RemoteTpvHttpRequest {
  final String requestId;
  final String method;
  final String path;
  final String query;
  final Map<String, String> headers;
  final List<int> bodyBytes;
  final RemoteTpvAuthContext authContext;

  const RemoteTpvHttpRequest({
    required this.requestId,
    required this.method,
    required this.path,
    required this.query,
    required this.headers,
    required this.bodyBytes,
    required this.authContext,
  });

  factory RemoteTpvHttpRequest.fromJson(Map<String, dynamic> json) {
    final method = _requiredString(json, 'method').toUpperCase();
    if (!remoteTpvRequestMethods.contains(method)) {
      throw const FormatException('unsupported_remote_tpv_method');
    }

    final bodyBase64 = json['bodyBase64']?.toString() ?? '';
    late final List<int> bodyBytes;
    try {
      bodyBytes = bodyBase64.isEmpty ? const <int>[] : base64.decode(bodyBase64);
    } on FormatException {
      throw const FormatException('invalid_remote_tpv_body');
    }
    if (bodyBytes.length > remoteTpvMaxRequestBodyBytes) {
      throw const FormatException('remote_tpv_request_too_large');
    }

    final rawContext = json['authContext'];
    if (rawContext is! Map) {
      throw const FormatException('invalid_auth_context');
    }
    return RemoteTpvHttpRequest(
      requestId: _requiredString(json, 'requestId'),
      method: method,
      path: normalizeRemoteTpvPath(json['path']),
      query: json['query']?.toString() ?? '',
      headers: sanitizeRemoteTpvHeaders(json['headers']),
      bodyBytes: bodyBytes,
      authContext: RemoteTpvAuthContext.fromJson(
        Map<String, dynamic>.from(rawContext),
      ),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'type': remoteTpvHttpRequestMessageType,
        'version': remoteTpvProtocolVersion,
        'requestId': requestId,
        'method': method,
        'path': path,
        'query': query,
        'headers': headers,
        'bodyBase64': base64.encode(bodyBytes),
        'authContext': authContext.toJson(),
      };
}

class RemoteTpvHttpResponse {
  final String requestId;
  final int statusCode;
  final Map<String, String> headers;
  final List<int> bodyBytes;

  const RemoteTpvHttpResponse({
    required this.requestId,
    required this.statusCode,
    required this.headers,
    required this.bodyBytes,
  });

  factory RemoteTpvHttpResponse.fromJson(Map<String, dynamic> json) {
    final statusCode = json['statusCode'];
    if (statusCode is! num || statusCode < 100 || statusCode > 599) {
      throw const FormatException('invalid_remote_tpv_status');
    }

    final bodyBase64 = json['bodyBase64']?.toString() ?? '';
    late final List<int> bodyBytes;
    try {
      bodyBytes = bodyBase64.isEmpty ? const <int>[] : base64.decode(bodyBase64);
    } on FormatException {
      throw const FormatException('invalid_remote_tpv_body');
    }
    if (bodyBytes.length > remoteTpvMaxResponseBodyBytes) {
      throw const FormatException('remote_tpv_response_too_large');
    }

    return RemoteTpvHttpResponse(
      requestId: _requiredString(json, 'requestId'),
      statusCode: statusCode.toInt(),
      headers: sanitizeRemoteTpvHeaders(
        json['headers'],
        allowed: remoteTpvForwardResponseHeaders,
      ),
      bodyBytes: bodyBytes,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'type': remoteTpvHttpResponseMessageType,
        'version': remoteTpvProtocolVersion,
        'requestId': requestId,
        'statusCode': statusCode,
        'headers': headers,
        'bodyBase64': base64.encode(bodyBytes),
      };
}

Map<String, dynamic> remoteTpvErrorBody({
  required String code,
  required String message,
  Map<String, dynamic>? details,
}) {
  return <String, dynamic>{
    'error': <String, dynamic>{
      'code': code,
      'message': message,
      if (details != null && details.isNotEmpty) 'details': details,
    },
  };
}