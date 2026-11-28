import 'dart:collection';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../data/database_provider.dart';

class TableConsistencyChecksum {
  const TableConsistencyChecksum({
    required this.rowCount,
    required this.checksum,
  });

  final int rowCount;
  final int checksum;
}

class TableConsistencyChecksumCalculator {
  TableConsistencyChecksumCalculator._();

  static Object? canonicalizeConsistencyValue(Object? value) {
    return _canonicalValue(value);
  }

  static Future<TableConsistencyChecksum> compute(
    DatabaseProvider db,
    String tableName, {
    Set<String>? includedColumns,
    Set<String> ignoredColumns = const <String>{},
    Map<String, Object?> nullEquivalentDefaults = const <String, Object?>{},
  }) async {
    final rows = await db.rawQuery(
      'SELECT * FROM ${_quoteSqlServerIdentifier(tableName)}',
    );
    return computeFromRows(
      rows,
      includedColumns: includedColumns,
      ignoredColumns: ignoredColumns,
      nullEquivalentDefaults: nullEquivalentDefaults,
    );
  }

  static TableConsistencyChecksum computeFromRows(
    List<Map<String, dynamic>> rows, {
    Set<String>? includedColumns,
    Set<String> ignoredColumns = const <String>{},
    Map<String, Object?> nullEquivalentDefaults = const <String, Object?>{},
  }) {
    if (rows.isEmpty) {
      return const TableConsistencyChecksum(rowCount: 0, checksum: 0);
    }

    final canonicalRows = rows
        .map((row) => _projectIncludedColumns(row, includedColumns))
        .map((row) => _withoutIgnoredColumns(row, ignoredColumns))
        .map((row) => _withNullEquivalentDefaults(
              row,
              nullEquivalentDefaults,
            ))
        .map(_canonicalRow)
        .toList(growable: false)
      ..sort();
    final buffer = StringBuffer();
    for (final row in canonicalRows) {
      buffer
        ..write(row.length)
        ..write(':')
        ..write(row)
        ..write('\n');
    }

    return TableConsistencyChecksum(
      rowCount: rows.length,
      checksum: _stableIntChecksum(buffer.toString()),
    );
  }

  static Map<String, dynamic> _withoutIgnoredColumns(
    Map<String, dynamic> row,
    Set<String> ignoredColumns,
  ) {
    if (ignoredColumns.isEmpty) {
      return row;
    }

    final ignoredLower =
        ignoredColumns.map((column) => column.toLowerCase()).toSet();
    final filtered = Map<String, dynamic>.from(row);
    filtered.removeWhere(
      (key, _) =>
          ignoredColumns.contains(key) ||
          ignoredLower.contains(key.toLowerCase()),
    );
    return filtered;
  }

  static Map<String, dynamic> _withNullEquivalentDefaults(
    Map<String, dynamic> row,
    Map<String, Object?> nullEquivalentDefaults,
  ) {
    if (nullEquivalentDefaults.isEmpty || row.isEmpty) {
      return row;
    }

    final defaultsByLower = <String, Object?>{};
    for (final entry in nullEquivalentDefaults.entries) {
      defaultsByLower[entry.key.toLowerCase()] = entry.value;
    }

    var changed = false;
    final normalized = <String, dynamic>{};
    for (final entry in row.entries) {
      final defaultValue = defaultsByLower[entry.key.toLowerCase()];
      if (defaultsByLower.containsKey(entry.key.toLowerCase()) &&
          _isNullEquivalentDefault(entry.value, defaultValue)) {
        normalized[entry.key] = defaultValue;
        changed = true;
      } else {
        normalized[entry.key] = entry.value;
      }
    }

    for (final defaultEntry in nullEquivalentDefaults.entries) {
      final defaultColumnLower = defaultEntry.key.toLowerCase();
      final rowContainsColumn = row.keys.any(
        (column) => column.toLowerCase() == defaultColumnLower,
      );
      if (!rowContainsColumn) {
        normalized[defaultEntry.key] = defaultEntry.value;
        changed = true;
      }
    }

    return changed ? normalized : row;
  }

  static bool _isNullEquivalentDefault(Object? value, Object? defaultValue) {
    if (value == null) {
      return true;
    }
    if (defaultValue is String &&
        defaultValue.isEmpty &&
        value is String &&
        value.trim().isEmpty) {
      return true;
    }

    return _canonicalValue(value) == _canonicalValue(defaultValue);
  }

  static Map<String, dynamic> _projectIncludedColumns(
    Map<String, dynamic> row,
    Set<String>? includedColumns,
  ) {
    if (includedColumns == null || includedColumns.isEmpty) {
      return row;
    }

    final rowEntriesByLower = <String, MapEntry<String, dynamic>>{};
    for (final entry in row.entries) {
      rowEntriesByLower.putIfAbsent(entry.key.toLowerCase(), () => entry);
    }

    final projected = <String, dynamic>{};
    for (final column in includedColumns) {
      final entry = rowEntriesByLower[column.toLowerCase()];
      if (entry != null) {
        projected[column] = entry.value;
      }
    }
    return projected;
  }

  static String _canonicalRow(Map<String, dynamic> row) {
    return jsonEncode(_canonicalValue(row));
  }

  static Object? _canonicalValue(Object? value) {
    if (value == null) {
      return value;
    }
    if (value is bool) {
      return value ? 1 : 0;
    }
    if (value is num) {
      return value.isFinite && value == value.roundToDouble()
          ? value.toInt()
          : value;
    }
    if (value is String) {
      final trimmed = value.trim();
      final boolValue = _tryParseCanonicalBoolString(trimmed);
      if (boolValue != null) {
        return boolValue;
      }
      final dateValue = _tryParseCanonicalDateString(trimmed);
      if (dateValue != null) {
        return dateValue;
      }
      final numberValue = _tryParseCanonicalNumberString(trimmed);
      if (numberValue != null) {
        return numberValue;
      }
      return _repairPotentialMojibake(value);
    }
    if (value is DateTime) {
      return _canonicalDateTime(value);
    }
    if (value is List<int>) {
      return {'__bytes': base64Encode(value)};
    }
    if (value is Iterable) {
      return value.map(_canonicalValue).toList(growable: false);
    }
    if (value is Map) {
      final sorted = SplayTreeMap<String, Object?>();
      for (final entry in value.entries) {
        final canonicalEntryValue = _canonicalValue(entry.value);
        if (canonicalEntryValue == null) {
          continue;
        }
        sorted[entry.key.toString().toLowerCase()] = canonicalEntryValue;
      }
      return sorted;
    }
    return value.toString();
  }

  static String _canonicalDateTime(DateTime value) {
    return _formatDateTimeWithoutZone(value);
  }

  static String _formatDateTimeWithoutZone(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    String six(int number) => number.toString().padLeft(6, '0');
    final fraction = value.millisecond * 1000 + value.microsecond;

    return '${value.year.toString().padLeft(4, '0')}-'
        '${two(value.month)}-'
        '${two(value.day)}T'
        '${two(value.hour)}:'
        '${two(value.minute)}:'
        '${two(value.second)}.'
      '${six(fraction)}';
  }

  static String? _tryParseCanonicalDateString(String value) {
    final datePattern = RegExp(
      r'^\d{4}-\d{2}-\d{2}([T\s]\d{2}:\d{2}:\d{2}(\.\d{1,7})?(Z)?)?$',
    );
    if (!datePattern.hasMatch(value)) {
      return null;
    }

    if (!value.endsWith('Z')) {
      final normalized = value.replaceFirst(' ', 'T');
      if (!normalized.contains('T')) {
        return normalized;
      }

      final parts = normalized.split('.');
      if (parts.length == 1) {
        return '$normalized.000000';
      }

      final fraction = parts.last.padRight(6, '0').substring(0, 6);
      return '${parts.first}.$fraction';
    }

    final parsed = DateTime.tryParse(value);
    return parsed == null ? null : _canonicalDateTime(parsed);
  }

  static int? _tryParseCanonicalBoolString(String value) {
    final normalized = value.toLowerCase();
    if (normalized == 'true') {
      return 1;
    }
    if (normalized == 'false') {
      return 0;
    }
    return null;
  }

  static num? _tryParseCanonicalNumberString(String value) {
    final normalizedValue =
        _normalizeLeadingDecimal(_normalizeDecimalSeparator(value));
    final numberPattern = RegExp(r'^[-+]?(\d+)(\.\d+)?$');
    final match = numberPattern.firstMatch(normalizedValue);
    if (match == null) {
      return null;
    }

    final unsigned =
        normalizedValue.startsWith('-') || normalizedValue.startsWith('+')
            ? normalizedValue.substring(1)
            : normalizedValue;
    final integerPart = unsigned.split('.').first;
    if (integerPart.length > 1 && integerPart.startsWith('0')) {
      return null;
    }

    final parsedInt = int.tryParse(normalizedValue);
    if (parsedInt != null) {
      return parsedInt;
    }

    final parsedDouble = double.tryParse(normalizedValue);
    if (parsedDouble == null) {
      return null;
    }
    return parsedDouble.isFinite && parsedDouble == parsedDouble.roundToDouble()
        ? parsedDouble.toInt()
        : parsedDouble;
  }

  static String _normalizeLeadingDecimal(String value) {
    if (value.startsWith('.')) {
      return '0$value';
    }
    if (value.startsWith('-.') || value.startsWith('+.')) {
      return '${value.substring(0, 1)}0${value.substring(1)}';
    }
    return value;
  }

  static String _normalizeDecimalSeparator(String value) {
    if (!value.contains(',') && !value.contains('.')) {
      return value;
    }

    final normalized = value.replaceAll(RegExp(r'[\s\u00A0]'), '');
    final lastComma = normalized.lastIndexOf(',');
    final lastDot = normalized.lastIndexOf('.');

    if (lastComma > lastDot) {
      final commaDecimalPattern = RegExp(r'^[-+]?[\d.]+,\d+$');
      return commaDecimalPattern.hasMatch(normalized)
          ? normalized.replaceAll('.', '').replaceAll(',', '.')
          : value;
    }

    if (lastDot > lastComma) {
      final dotDecimalPattern = RegExp(r'^[-+]?[\d,]+\.\d+$');
      return dotDecimalPattern.hasMatch(normalized)
          ? normalized.replaceAll(',', '')
          : value;
    }

    final commaDecimalPattern = RegExp(r'^[-+]?\d+,\d+$');
    return commaDecimalPattern.hasMatch(normalized)
        ? normalized.replaceAll(',', '.')
        : value;
  }

  static String _repairPotentialMojibake(String input) {
    if (!_looksLikeMojibake(input)) {
      return input;
    }

    try {
      final repaired = utf8.decode(latin1.encode(input), allowMalformed: true);
      return _mojibakeScore(repaired) < _mojibakeScore(input)
          ? repaired
          : input;
    } catch (_) {
      return input;
    }
  }

  static bool _looksLikeMojibake(String input) {
    return input.contains('Ã') ||
        input.contains('Â') ||
        input.contains('â€™') ||
        input.contains('â€œ') ||
        input.contains('â€') ||
        input.contains('�');
  }

  static int _mojibakeScore(String input) {
    var score = 0;
    for (final rune in input.runes) {
      if (rune == 0x00C3 || rune == 0x00C2 || rune == 0xFFFD) {
        score++;
      }
    }

    score += RegExp(r'â€|â€™|â€œ|â€�').allMatches(input).length;
    return score;
  }

  static int _stableIntChecksum(String value) {
    final bytes = sha256.convert(utf8.encode(value)).bytes;
    if (bytes.isEmpty) return 0;
    return ((bytes[0] << 24) | (bytes[1] << 16) | (bytes[2] << 8) | bytes[3]) &
        0x7fffffff;
  }

  static String _quoteSqlServerIdentifier(String identifier) {
    return '[${identifier.replaceAll(']', ']]')}]';
  }
}
