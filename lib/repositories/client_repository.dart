import '../data/database_provider.dart';
import '../models/central_client.dart';

/// Repository for managing CentralClient records in the central database
class ClientRepository {
  final DatabaseProvider _db;

  ClientRepository(this._db);

  Future<List<CentralClient>> getAll() async {
    final rows = await _db.query('CentralClients');
    return rows.map((r) => CentralClient.fromMap(r)).toList();
  }

  Future<CentralClient?> getById(int id) async {
    final rows = await _db.query('CentralClients', where: 'ID = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return CentralClient.fromMap(rows.first);
  }

  Future<CentralClient?> getByClientId(String clientId) async {
    final rows = await _db.query('CentralClients', where: 'ClientId = ?', whereArgs: [clientId]);
    if (rows.isEmpty) return null;
    return CentralClient.fromMap(rows.first);
  }

  Future<CentralClient?> getByPort(int port) async {
    final rows = await _db.query('CentralClients', where: 'Port = ?', whereArgs: [port]);
    if (rows.isEmpty) return null;
    return CentralClient.fromMap(rows.first);
  }

  Future<bool> isClientIdUnique(String clientId, {int? excludeId}) async {
    final existing = await getByClientId(clientId);
    if (existing == null) return true;
    return excludeId != null && existing.id == excludeId;
  }

  Future<bool> isPortUnique(int port, {int? excludeId}) async {
    final existing = await getByPort(port);
    if (existing == null) return true;
    return excludeId != null && existing.id == excludeId;
  }

  Future<int> create(CentralClient client) async {
    final map = client.toMap();
    map.remove('ID');
    return await _db.insert('CentralClients', map);
  }

  Future<int> update(CentralClient client) async {
    final map = client.toMap();
    map.remove('ID');
    return await _db.update('CentralClients', map,
        where: 'ID = ?', whereArgs: [client.id]);
  }

  Future<int> delete(int id) async {
    return await _db.delete('CentralClients', where: 'ID = ?', whereArgs: [id]);
  }

  Future<void> updateLastConnected(String clientId) async {
    await _db.update('CentralClients',
        {'LastConnectedAt': DateTime.now().toIso8601String()},
        where: 'ClientId = ?', whereArgs: [clientId]);
  }

  Future<void> updateLastSync(String clientId) async {
    await _db.update('CentralClients',
        {'LastSyncAt': DateTime.now().toIso8601String()},
        where: 'ClientId = ?', whereArgs: [clientId]);
  }

  Future<void> logConnection(ConnectionLogEntry entry) async {
    await _db.insert('ConnectionLog', {
      'ClientId': entry.clientId,
      'RemoteAddress': entry.remoteAddress,
      'DeviceId': entry.deviceId,
      'Status': entry.status,
    });
  }
}
