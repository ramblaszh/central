import 'dart:convert';

import 'package:central/data/mssql_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'large capture JSON never splits SQL escaped apostrophe pairs or Unicode scalars',
    () {
      for (final value in [
        '${'x' * 1999}\'${'y' * 2000}',
        '${'x' * 1999}🍕 café? ${'y' * 2000}',
        jsonEncode({
          'MenuDetailsJson':
              '{"note":"${'x' * 1950}O\'Brien?","PlateStatuses":{}}',
        }),
      ]) {
        final sql = formatMsSqlUnicodeLiteral(value);
        final parts = RegExp(r"N'((?:[^']|'')*)'", dotAll: true)
            .allMatches(sql)
            .map((match) => match.group(1)!.replaceAll("''", "'"))
            .toList();
        expect(parts.join(), value);
        for (final part in parts) {
          expect(utf8.decode(utf8.encode(part)), part);
        }
        expect(sql, contains('NVARCHAR(MAX)'));
      }
    },
  );

  test(
    'short Unicode SQL literals preserve question marks and apostrophes',
    () {
      expect(formatMsSqlUnicodeLiteral("café? O'Brien"), "N'café? O''Brien'");
      expect(formatMsSqlUnicodeLiteral(''), "N''");
    },
  );
}
