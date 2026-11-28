import 'dart:isolate';

import 'package:central/data/mssql_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void _connectionLossWorker(List<dynamic> bootstrap) {
  final parentPort = bootstrap[0] as SendPort;
  final failure = bootstrap[1] as String;
  final commands = ReceivePort();
  final operations = <String>[];
  var failed = false;
  var reconnects = 0;
  commands.listen((dynamic message) {
    final request = message as List<dynamic>;
    final requestId = request[0] as int;
    final operation = request[1] as String;
    operations.add(operation);
    if (operation == 'reconnect') {
      reconnects++;
      if (failure == 'reconnect fails' && reconnects == 1) {
        parentPort.send([requestId, false, 'Failed to connect: [08001] offline']);
        return;
      }
    }
    if (operation == 'execute' && !failed) {
      failed = true;
      parentPort.send([
        requestId,
        false,
        failure == 'reconnect fails' ? '[IMC06] connection lost' : failure,
      ]);
      return;
    }
    if (operation == 'rawQuery') {
      parentPort.send([
        requestId,
        true,
        <Map<String, dynamic>>[
          {'operations': operations.join(',')},
        ],
      ]);
      return;
    }
    parentPort.send([requestId, true, null]);
    if (operation == 'dispose') commands.close();
  });
  parentPort.send(['ready', commands.sendPort]);
}

void main() {
  test('operations before initialization fail without waiting for a worker',
      () async {
    final provider = MsSqlProvider('unused');

    await expectLater(
      provider.rawQuery('SELECT 1'),
      throwsStateError,
    );
    await provider.dispose();
  });

  test('operations after disposal fail promptly', () async {
    final provider = MsSqlProvider('unused');
    await provider.dispose();

    await expectLater(
      provider.rawQuery('SELECT 1'),
      throwsStateError,
    );
  });

  for (final state in ['IMC06', 'IMC01', '08S01', '08003', '08007']) {
    test('$state reconnects before the next operation without replaying writes',
        () async {
      final provider = MsSqlProvider.withWorker(
        '[$state] connection lost',
        _connectionLossWorker,
      );
      addTearDown(provider.dispose);
      await provider.init();

      await expectLater(provider.execute('INSERT INTO Sales DEFAULT VALUES'),
          throwsException);
      final rows = await provider.rawQuery('SELECT 1');

      expect(rows.single['operations'], 'init,execute,reconnect,rawQuery');
    });
  }

  test('ordinary SQL errors do not reconnect', () async {
    final provider = MsSqlProvider.withWorker(
      '[23000] duplicate key\nSQL: INSERT INTO [08S01] DEFAULT VALUES',
      _connectionLossWorker,
    );
    addTearDown(provider.dispose);
    await provider.init();

    await expectLater(provider.execute('INSERT'), throwsException);
    final rows = await provider.rawQuery('SELECT 1');

    expect(rows.single['operations'], 'init,execute,rawQuery');
  });

  test('failed reconnect is retried by the next operation', () async {
    final provider = MsSqlProvider.withWorker(
      'reconnect fails',
      _connectionLossWorker,
    );
    addTearDown(provider.dispose);
    await provider.init();

    await expectLater(provider.execute('INSERT'), throwsException);
    await expectLater(provider.rawQuery('SELECT 1'), throwsException);
    final rows = await provider.rawQuery('SELECT 1');

    expect(rows.single['operations'],
        'init,execute,reconnect,reconnect,rawQuery');
  });

  test('connection loss aborts a transaction even when the action catches it',
      () async {
    final provider = MsSqlProvider.withWorker(
      '[IMC06] connection lost',
      _connectionLossWorker,
    );
    addTearDown(provider.dispose);
    await provider.init();

    await expectLater(
      provider.withTransaction(() async {
        await expectLater(provider.execute('INSERT'), throwsException);
        await expectLater(provider.rawQuery('SELECT 1'), throwsStateError);
      }),
      throwsStateError,
    );
    final rows = await provider.rawQuery('SELECT 1');

    expect(rows.single['operations'],
        'init,beginTransaction,execute,rollbackTransaction,reconnect,rawQuery');
  });
}