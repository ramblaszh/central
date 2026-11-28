/// Abstract database provider interface for Central server.
/// Mirrors the TPV database provider contract.
abstract class DatabaseProvider {
  Future<void> init();
  Future<List<Map<String, dynamic>>> query(String table,
      {String? where, List<dynamic>? whereArgs});
  Future<List<Map<String, dynamic>>> rawQuery(String sql,
      [List<dynamic>? arguments]);
  Future<int> insert(String table, Map<String, dynamic> values);
  Future<int> update(String table, Map<String, dynamic> values,
      {String? where, List<dynamic>? whereArgs});
  Future<int> delete(String table, {String? where, List<dynamic>? whereArgs});
  Future<void> execute(String sql, [List<dynamic>? arguments]);
  Future<T> withTransaction<T>(Future<T> Function() action) async {
    return action();
  }

  Future<void> dispose();

  bool get isSqlServer;
}

abstract interface class BoundedRawQueryDatabaseProvider {
  Future<List<Map<String, dynamic>>> rawQueryBounded(
    String sql, {
    List<dynamic>? arguments,
    required int maxResultBytes,
  });
}
