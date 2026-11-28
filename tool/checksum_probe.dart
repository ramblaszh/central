import 'dart:convert';

import 'package:central/data/mssql_provider.dart';
import 'package:central/services/sync/table_consistency_checksum.dart';

Future<void> main() async {
  final db = MsSqlProvider(
    'Data Source=.;Initial Catalog=Entorno_Test-6102-T-888;Integrated Security=SSPI;TrustServerCertificate=True',
  );
  await db.init();
  try {
    final rows = await db.rawQuery(
      'SELECT * FROM [ActionLogType] ORDER BY [ID]',
    );
    final checksum = TableConsistencyChecksumCalculator.computeFromRows(rows);
    print('rows=${checksum.rowCount} checksum=${checksum.checksum}');
    for (final id in [1, 2, 3, 10, 11, 12, 13, 14, 15, 16, 17]) {
      final row = rows.firstWhere((row) => row['ID'].toString() == id.toString());
      final rowChecksum = TableConsistencyChecksumCalculator.computeFromRows([row]);
      final sqliteLikeRow = <String, dynamic>{
        'id': row['ID'],
        'type': row['Type'],
        'description': null,
        'isactive': null,
      };
      final sqliteLikeChecksum =
          TableConsistencyChecksumCalculator.computeFromRows([sqliteLikeRow]);
      print(
        'id=$id sqlHash=${rowChecksum.checksum} '
        'sqliteLikeHash=${sqliteLikeChecksum.checksum} '
        'row=${jsonEncode(row)}',
      );
    }
  } finally {
    await db.dispose();
  }
}
