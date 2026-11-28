import 'package:flutter_test/flutter_test.dart';
import 'package:central/data/database_provider.dart';
import 'package:central/repositories/connection_api_key_repository.dart';

class _RecordingDatabaseProvider extends DatabaseProvider {
  final statements = <String>[];
  final rows = <Map<String, dynamic>>[];
  String? lastQueryTable;
  String? lastWhere;
  List<dynamic>? lastWhereArgs;

  @override
  bool get isSqlServer => true;

  @override
  Future<void> init() async {}

  @override
  Future<void> execute(String sql, [List<dynamic>? arguments]) async {
    statements.add(sql);
  }

  @override
  Future<List<Map<String, dynamic>>> query(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    lastQueryTable = table;
    lastWhere = where;
    lastWhereArgs = whereArgs;
    return rows.map(Map<String, dynamic>.from).toList(growable: false);
  }

  @override
  Future<List<Map<String, dynamic>>> rawQuery(
    String sql, [
    List<dynamic>? arguments,
  ]) async =>
      const [];

  @override
  Future<int> insert(String table, Map<String, dynamic> values) async => 1;

  @override
  Future<int> update(
    String table,
    Map<String, dynamic> values, {
    String? where,
    List<dynamic>? whereArgs,
  }) async =>
      1;

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
  }) async =>
      1;

  @override
  Future<void> dispose() async {}
}

void main() {
  test('schema scopes TERMId and STOREId uniqueness by client', () async {
    final db = _RecordingDatabaseProvider();
    final repository = ConnectionApiKeyRepository(db);

    await repository.ensureTables();

    final ddl = db.statements.join('\n');
    expect(
      ddl,
      contains(
        'DROP CONSTRAINT [UQ_ConnectionApiKeys_TermStore]',
      ),
    );
    expect(
      ddl,
      contains(
        'ADD CONSTRAINT [UQ_ConnectionApiKeys_ClientTermStore] UNIQUE ([ClientId], [TERMId], [STOREId])',
      ),
    );
  });

  test('connection key lookups include client id when supplied', () async {
    final db = _RecordingDatabaseProvider()
      ..rows.add({
        'ID': 1,
        'ClientId': 'CLIENT-A',
        'ApiKey': 'CK-1',
        'KeyType': 'servidor_tienda',
        'TERMId': 'TPV-1',
        'STOREId': 'STORE-1',
        'IsActive': 1,
      });
    final repository = ConnectionApiKeyRepository(db);

    final byKey = await repository.getByKeyAndTermId(
      'CK-1',
      'TPV-1',
      clientId: 'CLIENT-A',
    );

    expect(byKey?.clientId, 'CLIENT-A');
    expect(db.lastQueryTable, 'ConnectionApiKeys');
    expect(db.lastWhere, 'ApiKey = ? AND TERMId = ? AND ClientId = ?');
    expect(db.lastWhereArgs, ['CK-1', 'TPV-1', 'CLIENT-A']);

    final byTermStore = await repository.getByTermIdAndStoreId(
      'CLIENT-A',
      'TPV-1',
      'STORE-1',
    );

    expect(byTermStore?.termId, 'TPV-1');
    expect(db.lastQueryTable, 'ConnectionApiKeys');
    expect(
      db.lastWhere,
      'ClientId = ? AND TERMId = ? AND STOREId = ?',
    );
    expect(db.lastWhereArgs, ['CLIENT-A', 'TPV-1', 'STORE-1']);
  });

  test('raw connection key lookup supports shared-port routing', () async {
    final db = _RecordingDatabaseProvider()
      ..rows.add({
        'ID': 2,
        'ClientId': 'CLIENT-B',
        'ApiKey': 'CK-2',
        'KeyType': 'aplicacion_control',
        'TERMId': 'CONTROL-1',
        'STOREId': 'STORE-2',
        'IsActive': 1,
      });
    final repository = ConnectionApiKeyRepository(db);

    final byKey = await repository.getByKey('CK-2');

    expect(byKey?.clientId, 'CLIENT-B');
    expect(db.lastQueryTable, 'ConnectionApiKeys');
    expect(db.lastWhere, 'ApiKey = ?');
    expect(db.lastWhereArgs, ['CK-2']);
  });
}
