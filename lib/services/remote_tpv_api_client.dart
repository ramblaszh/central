import 'dart:convert';
import 'dart:io';

/// A browser-compatible client for the Central Remote TPV HTTP relay.
///
/// The relay uses cookies for the session and exposes the CSRF token returned
/// by login for state-changing requests. Responses are kept untyped so the
/// client can follow the store API without duplicating every resource model.
class RemoteTpvApiClient {
  final int port;
  final String clientAlias;
  final HttpClient _httpClient;
  final bool _ownsHttpClient;
  final Map<String, String> _cookies = <String, String>{};
  final Map<String, String> _etags = <String, String>{};

  String? _csrfToken;

  RemoteTpvApiClient({
    required this.port,
    required this.clientAlias,
    HttpClient? httpClient,
  })  : _httpClient = httpClient ?? HttpClient(),
        _ownsHttpClient = httpClient == null;

  String? get csrfToken => _csrfToken;

  Future<RemoteTpvApiResponse> login({
    required String username,
    required String password,
    String? storeId,
  }) async {
    final response = await request(
      'POST',
      '/auth/login',
      body: <String, dynamic>{
        'username': username,
        'password': password,
        if (storeId != null && storeId.trim().isNotEmpty) 'storeId': storeId,
      },
      includeCsrf: false,
    );
    final responseToken = response.jsonMap?['csrfToken']?.toString().trim();
    if (responseToken != null && responseToken.isNotEmpty) {
      _csrfToken = responseToken;
    }
    return response;
  }

  Future<RemoteTpvApiResponse> session() => request('GET', '/auth/session');

  Future<RemoteTpvApiResponse> logout() => request('POST', '/auth/logout');

  Future<RemoteTpvApiResponse> bootstrap() =>
      request('GET', '/bootstrap');

  Future<RemoteTpvApiResponse> revisions() =>
      request('GET', '/revisions');

  Future<RemoteTpvApiResponse> get(
    String path, {
    Map<String, String>? queryParameters,
    bool useCachedEtag = true,
  }) {
    final cacheKey = _etagKey(path, queryParameters);
    return request(
      'GET',
      path,
      queryParameters: queryParameters,
      ifNoneMatch: useCachedEtag ? _etags[cacheKey] : null,
    );
  }

  Future<RemoteTpvApiResponse> request(
    String method,
    String path, {
    Map<String, String>? queryParameters,
    Map<String, String>? headers,
    Object? body,
    String? ifMatch,
    String? ifNoneMatch,
    String? idempotencyKey,
    bool includeCsrf = true,
  }) async {
    final request = await _httpClient.openUrl(
      method.toUpperCase(),
      _buildUri(path, queryParameters),
    );
    request.headers
      ..set(HttpHeaders.acceptHeader, 'application/json')
      ..set(HttpHeaders.cacheControlHeader, 'no-cache');
    if (_cookies.isNotEmpty) {
      request.headers.set(
        HttpHeaders.cookieHeader,
        _cookies.entries.map((entry) => '${entry.key}=${entry.value}').join('; '),
      );
    }
    if (headers != null) {
      headers.forEach(request.headers.set);
    }
    if (ifMatch != null && ifMatch.isNotEmpty) {
      request.headers.set('If-Match', ifMatch);
    }
    if (ifNoneMatch != null && ifNoneMatch.isNotEmpty) {
      request.headers.set('If-None-Match', ifNoneMatch);
    }
    if (idempotencyKey != null && idempotencyKey.isNotEmpty) {
      request.headers.set('Idempotency-Key', idempotencyKey);
    }
    if (includeCsrf && _isStateChanging(method) &&
        _csrfToken?.isNotEmpty == true) {
      request.headers.set('X-CSRF-Token', _csrfToken!);
    }
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.add(utf8.encode(jsonEncode(body)));
    }

    final response = await request.close();
    _captureCookies(response);
    final responseBytes = await response.fold<List<int>>(
      <int>[],
      (bytes, chunk) => bytes..addAll(chunk),
    );
    final responseText = utf8.decode(responseBytes);
    final responseJson = responseText.trim().isEmpty
        ? null
        : _decodeJson(responseText);
    final etag = response.headers.value('etag');
    if (etag != null && etag.isNotEmpty) {
      _etags[_etagKey(path, queryParameters)] = etag;
    }
    final responseHeaders = <String, String>{};
    response.headers.forEach((name, values) {
      responseHeaders[name.toLowerCase()] = values.join(',');
    });
    return RemoteTpvApiResponse(
      statusCode: response.statusCode,
      headers: responseHeaders,
      json: responseJson,
      text: responseText,
    );
  }

  void dispose() {
    if (_ownsHttpClient) {
      _httpClient.close(force: true);
    }
  }

  Uri _buildUri(String path, Map<String, String>? queryParameters) {
    final normalizedPath = path.startsWith('/') ? path.substring(1) : path;
    final pathSegments = <String>[
      clientAlias,
      'api',
      'remote-tpv',
      'v1',
      ...normalizedPath.split('/').where((segment) => segment.isNotEmpty),
    ];
    return Uri(
      scheme: 'http',
      host: InternetAddress.loopbackIPv4.host,
      port: port,
      pathSegments: pathSegments,
      queryParameters: queryParameters,
    );
  }

  String _etagKey(String path, Map<String, String>? queryParameters) {
    if (queryParameters == null || queryParameters.isEmpty) return path;
    final sortedEntries = queryParameters.entries.toList()
      ..sort((left, right) => left.key.compareTo(right.key));
    return '$path?${Uri(queryParameters: <String, String>{
      for (final entry in sortedEntries) entry.key: entry.value,
    }).query}';
  }

  void _captureCookies(HttpClientResponse response) {
    for (final setCookie in response.headers[HttpHeaders.setCookieHeader] ??
        const <String>[]) {
      final separator = setCookie.indexOf(';');
      final pair = separator < 0 ? setCookie : setCookie.substring(0, separator);
      final equals = pair.indexOf('=');
      if (equals <= 0) continue;
      final name = pair.substring(0, equals).trim();
      final value = pair.substring(equals + 1).trim();
      if (name.isEmpty) continue;
      if (value.isEmpty) {
        _cookies.remove(name);
      } else {
        _cookies[name] = value;
      }
      if (name.startsWith('remote_tpv_csrf_')) {
        _csrfToken = value.isEmpty ? null : value;
      }
    }
  }

  Object? _decodeJson(String value) {
    try {
      return jsonDecode(value);
    } on FormatException {
      return null;
    }
  }

  bool _isStateChanging(String method) {
    final normalized = method.toUpperCase();
    return normalized != 'GET' && normalized != 'HEAD';
  }
}

class RemoteTpvApiResponse {
  final int statusCode;
  final Map<String, String> headers;
  final Object? json;
  final String text;

  const RemoteTpvApiResponse({
    required this.statusCode,
    required this.headers,
    required this.json,
    required this.text,
  });

  bool get isSuccess => statusCode >= 200 && statusCode < 300;

  bool get isNotModified => statusCode == HttpStatus.notModified;

  String? get etag => headers['etag'];

  Map<String, dynamic>? get jsonMap {
    final value = json;
    return value is Map ? Map<String, dynamic>.from(value) : null;
  }
}