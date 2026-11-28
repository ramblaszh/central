import 'dart:convert';

import 'package:crypto/crypto.dart';

const liveCaptureTables = [
  'RestaurantTable',
  'RestaurantSubTable',
  'TableOrder',
  'OrderArticle',
];

Object? _canonical(Object? value) {
  if (value is Map) {
    final keys = value.keys.cast<String>().toList()..sort();
    return {for (final key in keys) key: _canonical(value[key])};
  }
  if (value is List) return value.map(_canonical).toList();
  return value;
}

String liveCaptureCanonicalJson(Object? value) => jsonEncode(_canonical(value));
String liveCaptureSha256(String value) => sha256.convert(utf8.encode(value)).toString();

class LiveCaptureError implements Exception {
  const LiveCaptureError(this.code, this.message, {
    this.retryable = false,
    this.requiresRebootstrap = false,
  });
  final String code;
  final String message;
  final bool retryable;
  final bool requiresRebootstrap;
  @override
  String toString() => '$code: $message';
}

Never captureError(String code, String message, {bool rebootstrap = false}) =>
    throw LiveCaptureError(code, message, requiresRebootstrap: rebootstrap);

class LiveCaptureIdentity {
  LiveCaptureIdentity.fromMap(Map<String, dynamic> value)
      : requestId = _identifier(value['requestId'], 'requestId'),
        databaseId = _identifier(value['sourceDatabaseId'], 'sourceDatabaseId'),
        revision = _revision(value['captureRevision'], 'captureRevision'),
        previous = _revision(value['previousRevision'], 'previousRevision') {
    if (value['protocolVersion'] != 1 || revision <= previous) {
      captureError('invalid_identity', 'Expected protocol 1 and increasing revision');
    }
  }
  final String requestId;
  final String databaseId;
  final int revision;
  final int previous;

  Map<String, dynamic> get json => {
    'protocolVersion': 1,
    'requestId': requestId,
    'sourceDatabaseId': databaseId,
    'captureRevision': revision.toString(),
    'previousRevision': previous.toString(),
  };

  bool sameAs(LiveCaptureIdentity other) =>
      liveCaptureCanonicalJson(json) == liveCaptureCanonicalJson(other.json);

  static String _identifier(Object? value, String name) {
    if (value is! String || value.isEmpty || value.trim() != value || value.length > 128) {
      captureError('invalid_identity', '$name must be a nonempty string <=128 characters');
    }
    return value;
  }

  static int _revision(Object? value, String name) {
    if (value is! String || !RegExp(r'^(0|[1-9][0-9]*)$').hasMatch(value)) {
      captureError('invalid_identity', '$name must be a canonical decimal string');
    }
    final parsed = int.tryParse(value);
    if (parsed == null || parsed < 0) captureError('invalid_identity', '$name exceeds bigint');
    return parsed;
  }
}

class LiveCaptureDescriptor {
  LiveCaptureDescriptor.fromBegin(Map<String, dynamic> message)
      : identity = LiveCaptureIdentity.fromMap(message) {
    scope = message['scope']?.toString() ?? '';
    if (scope != 'store' && scope != 'roots') captureError('invalid_scope', 'Expected store or roots');
    final rawRoots = message['rootTableIds'];
    if (rawRoots is! List ||
        rawRoots.any((id) => id is! int || id <= 0 || id > 2147483647)) {
      captureError('invalid_roots', 'Root IDs must be positive int32 values');
    }
    roots = rawRoots.cast<int>().toList(growable: false);
    if (roots.toSet().length != roots.length || (scope == 'roots' && roots.isEmpty)) {
      captureError('invalid_roots', 'Root IDs must be distinct; roots scope cannot be empty');
    }
    final rawCounts = message['tableCounts'];
    if (rawCounts is! Map || rawCounts.length != liveCaptureTables.length ||
        liveCaptureTables.any((table) =>
            rawCounts[table] is! int || (rawCounts[table] as int) < 0)) {
      captureError('invalid_counts', 'Declare nonnegative counts for all four tables');
    }
    counts = {for (final table in liveCaptureTables) table: rawCounts[table] as int};
    final rawManifest = message['manifest'];
    if (rawManifest is! List) captureError('invalid_manifest', 'Expected manifest array');
    manifest = <Map<String, dynamic>>[];
    final sums = {for (final table in liveCaptureTables) table: 0};
    for (var index = 0; index < rawManifest.length; index++) {
      final raw = rawManifest[index];
      if (raw is! Map || raw.length != 4 || raw['chunkNumber'] is! int ||
          raw['chunkNumber'] != index + 1 ||
          !liveCaptureTables.contains(raw['tableName']) ||
          raw['recordCount'] is! int || raw['recordCount'] < 1 || raw['recordCount'] > 100 ||
          !isHash(raw['sha256'])) {
        captureError('invalid_manifest', 'Invalid chunk descriptor at ${index + 1}');
      }
      final chunk = Map<String, dynamic>.from(raw);
      manifest.add(chunk);
      sums[chunk['tableName'] as String] = sums[chunk['tableName']]! + (chunk['recordCount'] as int);
    }
    if (liveCaptureTables.any((table) => sums[table] != counts[table])) {
      captureError('invalid_counts', 'Manifest does not match tableCounts');
    }
    payloadHash = message['payloadHash']?.toString() ?? '';
    if (!isHash(payloadHash) || liveCaptureSha256(liveCaptureCanonicalJson(json)) != payloadHash) {
      captureError('payload_hash_mismatch', 'BEGIN descriptor hash does not match');
    }
  }

  final LiveCaptureIdentity identity;
  late final String scope;
  late final List<int> roots;
  late final Map<String, int> counts;
  late final List<Map<String, dynamic>> manifest;
  late final String payloadHash;

  Map<String, dynamic> get json => {
    ...identity.json,
    'scope': scope,
    'rootTableIds': roots,
    'manifest': manifest,
    'tableCounts': counts,
  };
  Map<String, dynamic> get begin => {...json, 'payloadHash': payloadHash};

  static bool isHash(Object? value) =>
      value is String && RegExp(r'^[0-9a-f]{64}$').hasMatch(value);

  static const _integerLinks = <String, Set<String>>{
    'RestaurantTable': {
      'parenttable', 'joinedtotableid', 'infoclient', 'clientid', 'diningarea', 'currentorderid',
    },
    'RestaurantSubTable': {'parenttableid', 'currentorderid'},
    'TableOrder': {'table', 'subtableid'},
    'OrderArticle': {'order', 'menuitem', 'ordergroup'},
  };

  static int? _sqlInteger(Object? value) {
    if (value is int) return value;
    if (value is String && RegExp(r'^-?[0-9]+$').hasMatch(value)) {
      return int.tryParse(value);
    }
    return null;
  }

  List<Map<String, dynamic>> validateChunk(Map<String, dynamic> message) {
    if (message.containsKey('payloadHash') && message['payloadHash'] != payloadHash) {
      throw const LiveCaptureError('payload_conflict', 'Chunk descriptor hash differs');
    }
    if (!identity.sameAs(LiveCaptureIdentity.fromMap(message))) {
      captureError('identity_conflict', 'Chunk identity differs from BEGIN');
    }
    final number = message['chunkNumber'];
    if (number is! int || number < 1 || number > manifest.length) {
      captureError('invalid_chunk', 'Unknown chunk number');
    }
    final expected = manifest[number - 1];
    final text = message['recordsJson'];
    if (text is! String || message['sha256'] != expected['sha256'] ||
        liveCaptureSha256(text) != expected['sha256']) {
      captureError('chunk_hash_mismatch', 'Chunk bytes do not match manifest');
    }
    Object? decoded;
    try { decoded = jsonDecode(text); } catch (_) {
      captureError('invalid_chunk', 'recordsJson is not JSON');
    }
    if (decoded is! List || decoded.length != expected['recordCount'] ||
        decoded.any((row) => row is! Map)) {
      captureError('invalid_chunk', 'Chunk row count or shape differs from manifest');
    }
    final rows = decoded.map((row) => Map<String, dynamic>.from(row as Map)).toList();
    final ids = <int>{};
    for (final row in rows) {
      final id = _sqlInteger(row['ID']);
      if (id == null || id <= 0 || id > 2147483647 || !ids.add(id)) {
        captureError('invalid_row_id', 'Rows require distinct positive int32 ID values');
      }
      // ODBC returns nonbinary SQL values as strings. Hash original bytes first;
      // normalize only schema-known integer keys, never opaque IDs or JSON text.
      row['ID'] = id;
      for (final key in row.keys) {
        if (!_integerLinks[expected['tableName']]!.contains(key.toLowerCase()) ||
            row[key] == null) continue;
        final link = _sqlInteger(row[key]);
        if (link == null || link < -2147483648 || link > 2147483647) {
          captureError('invalid_foreign_key', '$key requires a nullable int32 value');
        }
        row[key] = link;
      }
    }
    return rows;
  }
}
