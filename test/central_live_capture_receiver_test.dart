import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:central/services/sync/central_live_capture_receiver.dart';
import 'package:central/services/sync/live_state_capture_protocol.dart';
import 'package:central/services/sync/wire_serializer.dart';

Map<String, List<Map<String, dynamic>>> emptyGraph() => {
  for (final table in liveCaptureTables) table: [],
};

class CaptureFixture {
  CaptureFixture({
    String database = 'database-1',
    String revision = '1',
    String previous = '0',
    String? requestId,
    String scope = 'store',
    List<int>? roots,
    Map<String, List<Map<String, dynamic>>>? rows,
  }) {
    final graph = rows ?? emptyGraph();
    final identity = {
      'protocolVersion': 1,
      'requestId': requestId ?? '$database-$revision',
      'sourceDatabaseId': database,
      'captureRevision': revision,
      'previousRevision': previous,
    };
    final manifest = <Map<String, dynamic>>[];
    for (final table in liveCaptureTables) {
      final tableRows = graph[table] ?? [];
      for (var start = 0; start < tableRows.length; start += 100) {
        final page = tableRows.skip(start).take(100).toList();
        final text = jsonEncode(page);
        final number = chunks.length + 1;
        final hash = liveCaptureSha256(text);
        manifest.add({
          'chunkNumber': number,
          'tableName': table,
          'recordCount': page.length,
          'sha256': hash,
        });
        chunks.add({
          ...identity,
          'type': 'live_state_capture_chunk',
          'chunkNumber': number,
          'recordsJson': text,
          'sha256': hash,
        });
      }
    }
    final descriptor = {
      ...identity,
      'scope': scope,
      'rootTableIds':
          roots ??
          (graph['RestaurantTable'] ?? []).map((row) => row['ID']).toList(),
      'manifest': manifest,
      'tableCounts': {
        for (final table in liveCaptureTables)
          table: (graph[table] ?? []).length,
      },
    };
    final hash = liveCaptureSha256(liveCaptureCanonicalJson(descriptor));
    begin = {
      ...descriptor,
      'type': 'live_state_capture_begin',
      'payloadHash': hash,
    };
    commit = {
      ...identity,
      'type': 'live_state_capture_commit',
      'payloadHash': hash,
    };
  }
  late final Map<String, dynamic> begin;
  late final Map<String, dynamic> commit;
  final chunks = <Map<String, dynamic>>[];

  Future<Map<String, dynamic>> send(
    CentralLiveCaptureReceiver receiver, {
    String device = 'server',
  }) async {
    await receiver.receive(device, begin);
    for (final chunk in chunks) {
      await receiver.receive(device, chunk);
    }
    return receiver.receive(device, commit);
  }
}

class MemoryCaptureStore implements LiveCaptureStore {
  CaptureAuthority? current;
  CaptureAuthority? resetAt;
  String? resetDevice;
  LiveCaptureDescriptor? pending;
  String? pendingDevice;
  Map<int, String> hashes = {};
  Map<String, List<Map<String, dynamic>>> rows = emptyGraph();
  Map<String, List<Map<String, dynamic>>> graph = emptyGraph();
  Map<String, LiveCaptureDescriptor> receipts = {};
  Set<String> retiredDatabases = {};
  int commits = 0;
  bool failReceipt = false;

  Map<String, List<Map<String, dynamic>>> cloneGraph(
    Map<String, List<Map<String, dynamic>>> graph,
  ) => {
    for (final entry in graph.entries)
      entry.key: (jsonDecode(jsonEncode(entry.value)) as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList(),
  };

  @override
  Future<void> ensureSchema() async {}
  @override
  Future<T> transaction<T>(Future<T> Function() action) async {
    final oldCurrent = current, oldReset = resetAt;
    final oldResetDevice = resetDevice, oldPendingDevice = pendingDevice;
    final oldPending = pending;
    final oldHashes = Map<int, String>.from(hashes);
    final oldRows = cloneGraph(rows), oldGraph = cloneGraph(graph);
    final oldReceipts = Map<String, LiveCaptureDescriptor>.from(receipts);
    final oldRetired = Set<String>.from(retiredDatabases);
    final oldCommits = commits;
    try {
      return await action();
    } catch (_) {
      current = oldCurrent;
      resetAt = oldReset;
      resetDevice = oldResetDevice;
      pendingDevice = oldPendingDevice;
      pending = oldPending;
      hashes = oldHashes;
      rows = oldRows;
      graph = oldGraph;
      receipts = oldReceipts;
      retiredDatabases = oldRetired;
      commits = oldCommits;
      rethrow;
    }
  }

  @override
  Future<CaptureAuthority?> authority() async => current;
  @override
  Future<LiveCaptureDescriptor?> receipt(
    String databaseId,
    int revision,
  ) async => receipts['$databaseId:$revision'];
  @override
  Future<LiveCaptureDescriptor?> receiptForRequest(String requestId) async {
    for (final receipt in receipts.values) {
      if (receipt.identity.requestId == requestId) return receipt;
    }
    return null;
  }

  @override
  Future<bool> databaseSeen(String databaseId) async =>
      retiredDatabases.contains(databaseId) ||
      receipts.values.any(
        (receipt) => receipt.identity.databaseId == databaseId,
      );
  @override
  Future<bool> databaseRetired(String databaseId) async =>
      retiredDatabases.contains(databaseId);
  @override
  Future<void> authorizeReset(String deviceId) async {
    resetAt =
        current ??
        (pending == null
            ? null
            : CaptureAuthority(deviceId, pending!.identity.databaseId, 0));
    resetDevice = deviceId;
  }

  @override
  Future<bool> resetAuthorized(
    String deviceId,
    CaptureAuthority authority,
  ) async =>
      resetDevice == deviceId &&
      resetAt?.databaseId == authority.databaseId &&
      resetAt?.revision == authority.revision;
  @override
  Future<LiveCaptureDescriptor?> stage() async => pending;
  @override
  Future<void> createStage(
    String deviceId,
    LiveCaptureDescriptor descriptor,
  ) async {
    pending = descriptor;
    pendingDevice = deviceId;
  }

  @override
  Future<bool> stageOwnedBy(String deviceId) async => pendingDevice == deviceId;
  @override
  Future<String?> chunkHash(int number) async => hashes[number];
  @override
  Future<void> saveChunk(
    int number,
    String table,
    String hash,
    List<Map<String, dynamic>> records,
  ) async {
    final existing = rows[table]!.map((row) => row['ID']).toSet();
    if (records.any((row) => existing.contains(row['ID']))) {
      captureError('duplicate_row', 'Duplicate row across chunks');
    }
    rows[table]!.addAll(records);
    hashes[number] = hash;
  }

  @override
  Future<void> applyGraph(LiveCaptureDescriptor descriptor) async {
    // Graph SQL is tested separately; this fake exercises transaction rollback.
    graph = cloneGraph(rows);
  }

  @override
  Future<void> commitReceipt(
    String deviceId,
    LiveCaptureDescriptor descriptor,
  ) async {
    if (failReceipt) throw StateError('simulated receipt write failure');
    receipts['${descriptor.identity.databaseId}:${descriptor.identity.revision}'] =
        descriptor;
    current = CaptureAuthority(
      deviceId,
      descriptor.identity.databaseId,
      descriptor.identity.revision,
    );
    resetAt = null;
    resetDevice = null;
    commits++;
  }

  @override
  Future<void> clearStage({bool abandon = false}) async {
    if (abandon && pending != null)
      retiredDatabases.add(pending!.identity.databaseId);
    pending = null;
    pendingDevice = null;
    hashes.clear();
    rows = emptyGraph();
  }
}

Matcher captureFailure(String code) => throwsA(
  isA<LiveCaptureError>().having((error) => error.code, 'code', code),
);

void main() {
  late MemoryCaptureStore store;
  late CentralLiveCaptureReceiver receiver;
  setUp(() {
    store = MemoryCaptureStore();
    receiver = CentralLiveCaptureReceiver(store);
  });

  test(
    'descriptor canonicalization sorts keys recursively, preserving list order and UTF8',
    () {
      expect(
        liveCaptureCanonicalJson({
          'z': [
            {'b': 2, 'a': 'ñ'},
          ],
          'a': [2, 1],
        }),
        '{"a":[2,1],"z":[{"a":"ñ","b":2}]}',
      );
      expect(
        liveCaptureSha256('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      final fixture = CaptureFixture();
      final descriptor = LiveCaptureDescriptor.fromBegin({
        ...fixture.begin,
        'messageId': 'transport-id',
        '_deviceId': 'trusted-server',
      });
      expect(descriptor.payloadHash, fixture.begin['payloadHash']);
    },
  );

  test('revisions are exact canonical bigint strings, not numeric clocks', () {
    final fixture = CaptureFixture(revision: '9007199254740993');
    expect(
      LiveCaptureDescriptor.fromBegin(
        fixture.begin,
      ).identity.json['captureRevision'],
      '9007199254740993',
    );
    for (final revision in [1, '01', '-1', '9223372036854775808']) {
      expect(
        () => LiveCaptureIdentity.fromMap({
          ...fixture.begin,
          'captureRevision': revision,
        }),
        throwsA(isA<LiveCaptureError>()),
      );
    }
  });

  test(
    'protobuf generic transport preserves immutable capture strings and nested manifest',
    () {
      final fixture = CaptureFixture(
        database: '001',
        revision: '9007199254740993',
        requestId: '0001',
        rows: {
          'OrderArticle': [
            {
              'ID': 1,
              'Quantity': -1,
              'MenuDetailsJson': '{"name":"café","PlateStatuses":{}}',
            },
          ],
        },
      );
      for (final message in [
        fixture.begin,
        ...fixture.chunks,
        fixture.commit,
        {
          ...fixture.commit,
          'type': 'live_state_capture_ack',
          'status': 'committed',
          'committedRevision': '9007199254740993',
        },
      ]) {
        final decoded = WireSerializer.decode(
          WireSerializer.encode({...message, 'storeId': '001'}),
        );
        final data = Map<String, dynamic>.from(decoded['data'] as Map);
        for (final entry in message.entries) {
          expect(
            data[entry.key],
            entry.value,
            reason: '${message['type']}: ${entry.key}',
          );
        }
        expect(data['storeId'], '001');
      }
    },
  );

  test(
    'empty complete-store baseline commits and activates exclusive authority',
    () async {
      expect(await receiver.active, false);
      expect(
        (await receiver.receive('server', CaptureFixture().begin))['status'],
        'staged',
      );
      expect(await receiver.active, false);
      final ack = await receiver.receive('server', CaptureFixture().commit);
      expect(ack['type'], 'live_state_capture_ack');
      expect(ack['status'], 'committed');
      expect(ack['committedRevision'], '1');
      expect(await receiver.active, true);
      expect(store.pending, isNull);
    },
  );

  test(
    'legacy writer fence activates only on committed baseline and only for the four protected tables',
    () async {
      final fixture = CaptureFixture();
      expect(await receiver.blocksLegacyWrites(liveCaptureTables), false);
      await receiver.receive('server', fixture.begin);
      expect(await receiver.blocksLegacyWrites(liveCaptureTables), false);
      await receiver.receive('server', fixture.commit);
      for (final table in liveCaptureTables) {
        expect(await receiver.blocksLegacyWrites([table]), true);
      }
      expect(
        await receiver.blocksLegacyWrites([
          'Article',
          'Sales',
          'GlobalState',
          'TableSession',
        ]),
        false,
      );
    },
  );

  test(
    'all raw rows survive staging, including archival and retained annulled articles',
    () async {
      final graph = emptyGraph()
        ..['RestaurantTable'] = [
          {'ID': 1, 'State': 2, 'LockedBy': 'term-1'},
        ]
        ..['TableOrder'] = [
          {'ID': 10, 'Table': 1, 'Status': 'paid'},
          {'ID': 11, 'Table': 1, 'Status': 'cancelled'},
        ]
        ..['OrderArticle'] = [
          {
            'ID': 100,
            'Order': 10,
            'Article': 7,
            'Quantity': -2,
            'KitchenTicketPrinted': true,
            'KitchenTicketPrintedQuantity': -1,
            'MenuDetailsJson': '{"PlateStatuses":{"first":"prepared"}}',
          },
          {'ID': 101, 'Order': 10, 'Article': 7, 'Quantity': 2},
          {'ID': 102, 'Order': 10, 'Article': 7, 'Quantity': 1},
        ];
      final fixture = CaptureFixture(rows: graph);
      await receiver.receive('server', fixture.begin);
      for (final chunk in fixture.chunks.reversed) {
        expect((await receiver.receive('server', chunk))['status'], 'staged');
      }
      expect(store.graph.values.every((rows) => rows.isEmpty), true);
      await receiver.receive('server', fixture.commit);
      expect(store.graph, graph);
    },
  );

  test(
    'missing chunks and corrupt bytes never commit or acknowledge success',
    () async {
      final fixture = CaptureFixture(
        rows: {
          'RestaurantTable': [
            {'ID': 1},
          ],
        },
      );
      await receiver.receive('server', fixture.begin);
      await expectLater(
        receiver.receive('server', fixture.commit),
        captureFailure('chunks_missing'),
      );
      await expectLater(
        receiver.receive('server', {
          ...fixture.chunks.single,
          'recordsJson': '[{"ID":2}]',
        }),
        captureFailure('chunk_hash_mismatch'),
      );
      await expectLater(
        receiver.receive('server', {
          ...fixture.chunks.single,
          'payloadHash': 'different',
        }),
        captureFailure('payload_conflict'),
      );
      expect(store.current, isNull);
      expect(store.hashes, isEmpty);
    },
  );

  test(
    'duplicate chunks are idempotent and receiver restart resumes durable stage',
    () async {
      final fixture = CaptureFixture(
        rows: {
          'RestaurantTable': [
            {'ID': 1},
          ],
        },
      );
      await receiver.receive('server', fixture.begin);
      await receiver.receive('server', fixture.chunks.single);
      receiver = CentralLiveCaptureReceiver(store);
      expect(
        (await receiver.receive('server', fixture.chunks.single))['status'],
        'duplicate',
      );
      await fixture.send(receiver);
      expect(store.graph['RestaurantTable'], [
        {'ID': 1},
      ]);
      expect(store.commits, 1);
    },
  );

  test(
    'duplicate ID spanning chunks rolls back the rejected chunk only',
    () async {
      final fixture = CaptureFixture(
        rows: {
          'OrderArticle': [
            for (var id = 1; id <= 100; id++) {'ID': id, 'Order': 10},
            {'ID': 1, 'Order': 10},
          ],
        },
      );
      await receiver.receive('server', fixture.begin);
      await receiver.receive('server', fixture.chunks.first);
      await expectLater(
        receiver.receive('server', fixture.chunks.last),
        captureFailure('duplicate_row'),
      );
      expect(store.rows['OrderArticle'], hasLength(100));
      expect(store.hashes.keys, [1]);
    },
  );

  test(
    'another capture cannot replace immutable staging or borrow another device stage',
    () async {
      final first = CaptureFixture();
      await receiver.receive('server', first.begin);
      await expectLater(
        receiver.receive('other', first.begin),
        captureFailure('capture_in_progress'),
      );
      await expectLater(
        receiver.receive('other', first.commit),
        captureFailure('identity_conflict'),
      );
      await expectLater(
        receiver.receive(
          'server',
          CaptureFixture(requestId: 'other-capture').begin,
        ),
        captureFailure('capture_in_progress'),
      );
      expect(store.pending!.identity.requestId, first.begin['requestId']);
    },
  );

  test(
    'first roots capture is rejected until complete-store baseline',
    () async {
      await expectLater(
        CaptureFixture(scope: 'roots', roots: [1]).send(receiver),
        captureFailure('baseline_required'),
      );
      expect(store.current, isNull);
    },
  );

  test(
    'exact old receipts ACK duplicates, changed old payload or UUID never do',
    () async {
      final first = CaptureFixture();
      await first.send(receiver);
      await CaptureFixture(revision: '2', previous: '1').send(receiver);
      final duplicate = await first.send(receiver);
      expect(duplicate['status'], 'duplicate');
      expect(duplicate['committedRevision'], '2');
      expect(store.commits, 2);
      await expectLater(
        receiver.receive(
          'server',
          CaptureFixture(
            rows: {
              'RestaurantTable': [
                {'ID': 1},
              ],
            },
          ).begin,
        ),
        captureFailure('revision_conflict'),
      );
      await expectLater(
        receiver.receive(
          'server',
          CaptureFixture(requestId: 'different').begin,
        ),
        captureFailure('revision_conflict'),
      );
      await expectLater(
        receiver.receive(
          'server',
          CaptureFixture(
            revision: '3',
            previous: '2',
            requestId: first.begin['requestId'] as String,
          ).begin,
        ),
        captureFailure('request_conflict'),
      );
    },
  );

  test(
    'unknown old revisions and future previous links reject, not blind ACK',
    () async {
      await CaptureFixture(revision: '10').send(receiver);
      for (final fixture in [
        CaptureFixture(revision: '2', previous: '1'),
        CaptureFixture(revision: '12', previous: '11'),
      ]) {
        await expectLater(
          receiver.receive('server', fixture.begin),
          captureFailure('chain_mismatch'),
        );
      }
      expect(store.current!.revision, 10);
    },
  );

  test(
    'database and device changes require reset; retired epochs remain fenced',
    () async {
      final old = CaptureFixture();
      await old.send(receiver);
      final replacement = CaptureFixture(database: 'database-2');
      await expectLater(
        replacement.send(receiver),
        captureFailure('authority_conflict'),
      );
      await expectLater(
        old.send(receiver, device: 'other'),
        captureFailure('authority_conflict'),
      );
      await receiver.authorizeReset('server');
      await replacement.send(receiver);
      await receiver.authorizeReset('server');
      await expectLater(
        old.send(receiver),
        captureFailure('authority_conflict'),
      );
      expect(store.current!.databaseId, 'database-2');
    },
  );

  test(
    'manual reset abandons incomplete stage only for a new complete-store epoch',
    () async {
      await CaptureFixture().send(receiver);
      await receiver.receive(
        'server',
        CaptureFixture(revision: '2', previous: '1').begin,
      );
      await receiver.authorizeReset('server');
      await CaptureFixture(database: 'database-2').send(receiver);
      expect(store.current!.databaseId, 'database-2');
      await receiver.authorizeReset('server');
      await expectLater(
        CaptureFixture().send(receiver),
        captureFailure('authority_conflict'),
      );
      expect(store.pending, isNull);
    },
  );

  test(
    'explicit reset can abandon an interrupted first bootstrap, but not its same identity',
    () async {
      await receiver.receive('server', CaptureFixture().begin);
      await receiver.authorizeReset('server');
      await expectLater(
        receiver.receive('server', CaptureFixture(requestId: 'changed').begin),
        captureFailure('capture_in_progress'),
      );
      await CaptureFixture(database: 'database-2').send(receiver);
      expect(store.current!.databaseId, 'database-2');
      await receiver.authorizeReset('server');
      await expectLater(
        CaptureFixture().send(receiver),
        captureFailure('authority_conflict'),
      );
    },
  );

  test(
    'failed receipt transaction leaves graph, authority, receipts and stage unchanged',
    () async {
      await CaptureFixture(
        rows: {
          'RestaurantTable': [
            {'ID': 1},
          ],
        },
      ).send(receiver);
      final next = CaptureFixture(
        revision: '2',
        previous: '1',
        rows: {
          'RestaurantTable': [
            {'ID': 2},
          ],
        },
      );
      await receiver.receive('server', next.begin);
      await receiver.receive('server', next.chunks.single);
      store.failReceipt = true;
      await expectLater(
        receiver.receive('server', next.commit),
        throwsStateError,
      );
      expect(store.graph['RestaurantTable'], [
        {'ID': 1},
      ]);
      expect(store.current!.revision, 1);
      expect(store.receipts, hasLength(1));
      expect(store.pending!.identity.revision, 2);
      store.failReceipt = false;
      expect(
        (await receiver.receive('server', next.commit))['status'],
        'committed',
      );
      expect(store.graph['RestaurantTable'], [
        {'ID': 2},
      ]);
    },
  );
}
