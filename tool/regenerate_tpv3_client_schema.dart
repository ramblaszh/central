import 'dart:io';

final RegExp _createTableRegex = RegExp(
  r'CREATE TABLE\s+\[dbo\]\.\[(?<name>[^\]]+)\]',
  caseSensitive: false,
);

final RegExp _optimizeForSequentialKeyRegex = RegExp(
  r',?\s*OPTIMIZE_FOR_SEQUENTIAL_KEY\s*=\s*(?:ON|OFF)',
  caseSensitive: false,
);

const String _schemaVersionMarker = '-- __SchemaVersion';
const String _defaultSourcePath = '../madisatpv/lib/server/tpv3.sql';
const String _defaultOutputPath = 'assets/sql/tpv3_client.sql';

const String _generatedHeader = '''-- =============================================
-- TPV Client Database Schema for Central
-- GENERATED from madisatpv/lib/server/tpv3.sql.
-- Run: dart run tool/regenerate_tpv3_client_schema.dart
-- =============================================

''';

void main(List<String> args) {
  final sourceFile = File.fromUri(
    Directory.current.uri.resolve(
      args.isNotEmpty ? args[0] : _defaultSourcePath,
    ),
  );
  final outputFile = File.fromUri(
    Directory.current.uri.resolve(
      args.length > 1 ? args[1] : _defaultOutputPath,
    ),
  );

  if (!sourceFile.existsSync()) {
    stderr.writeln('Source schema not found: ${sourceFile.path}');
    exitCode = 1;
    return;
  }
  if (!outputFile.existsSync()) {
    stderr.writeln('Output asset not found: ${outputFile.path}');
    exitCode = 1;
    return;
  }

  final sourceSql = sourceFile.readAsStringSync();
  final existingAssetSql = outputFile.readAsStringSync();

  final sourceTableOrder = _extractOrderedSourceTables(sourceSql);
  final sourceTableDefinitions = _extractSourceCreateBatches(sourceSql);
  final schemaVersionBlock = _extractSchemaVersionBlock(existingAssetSql);

  final missingTables = <String>[];
  final buffer = StringBuffer(_generatedHeader);

  for (final tableName in sourceTableOrder) {
    final createBatch = sourceTableDefinitions[tableName];
    if (createBatch == null) {
      missingTables.add(tableName);
      continue;
    }

    buffer.write(_buildTableBlock(tableName, createBatch));
    buffer.writeln();
  }

  if (schemaVersionBlock != null) {
    buffer.write(schemaVersionBlock.trim());
    buffer.writeln();
  }

  if (missingTables.isNotEmpty) {
    stderr.writeln(
      'Missing canonical CREATE TABLE blocks for: ${missingTables.join(', ')}',
    );
    exitCode = 1;
    return;
  }

  outputFile.writeAsStringSync(buffer.toString());

  stdout.writeln(
    'Regenerated ${outputFile.path} from ${sourceFile.path} '
    '(${sourceTableOrder.length} tables).',
  );
}

List<String> _extractOrderedSourceTables(String sourceSql) {
  final tables = <String>[];
  final seenTables = <String>{};

  for (final match in _createTableRegex.allMatches(sourceSql)) {
    final tableName = match.namedGroup('name');
    if (tableName == null || tableName.isEmpty || !seenTables.add(tableName)) {
      continue;
    }
    tables.add(tableName);
  }

  return tables;
}

Map<String, String> _extractSourceCreateBatches(String sourceSql) {
  final sourceBatches = sourceSql.split(RegExp(r'^\s*GO\s*$', multiLine: true));
  final tableBatches = <String, String>{};

  for (final batch in sourceBatches) {
    final trimmedBatch = batch.trim();
    if (trimmedBatch.isEmpty) {
      continue;
    }

    final match = _createTableRegex.firstMatch(trimmedBatch);
    if (match == null) {
      continue;
    }

    final tableName = match.namedGroup('name');
    if (tableName == null || tableName.isEmpty) {
      continue;
    }

    tableBatches[tableName] = trimmedBatch;
  }

  return tableBatches;
}

String? _extractSchemaVersionBlock(String assetSql) {
  final markerIndex = assetSql.indexOf(_schemaVersionMarker);
  if (markerIndex < 0) {
    return null;
  }

  return assetSql.substring(markerIndex).trim();
}

String _buildTableBlock(String tableName, String createBatch) {
  final sanitizedBatch = createBatch
      .replaceAll(_optimizeForSequentialKeyRegex, '')
      .trim();

  return '''-- $tableName
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = '$tableName')
$sanitizedBatch
GO''';
}