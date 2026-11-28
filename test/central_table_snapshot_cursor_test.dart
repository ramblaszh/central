import 'package:central/data/database_provider.dart';
import 'package:central/services/sync/central_table_snapshot_cursor.dart';
import 'package:central/services/client_sync_server.dart';
import 'package:flutter_test/flutter_test.dart';

class _CursorDb implements DatabaseProvider {
  final Map<String, int> versions = {};
  List<int> articleIds = [100, 101];
  bool failCursorWrite = false;
  final List<String> events = [];

  String key(List<dynamic> values) => values.join('|');

  @override
  Future<void> execute(String sql, [List<dynamic>? arguments]) async {}

  @override
  Future<List<Map<String, dynamic>>> rawQuery(
    String sql, [
    List<dynamic>? arguments,
  ]) async {
    expect(sql, contains('WITH (UPDLOCK, HOLDLOCK)'));
    final version = versions[key(arguments!)];
    return version == null
        ? []
        : [
            {'SnapshotVersion': version},
          ];
  }

  @override
  Future<int> insert(String table, Map<String, dynamic> values) async {
    if (failCursorWrite) throw StateError('cursor unavailable');
    versions[key([
          values['TableId'],
          values['SourceTermId'],
          values['SourceRuntimeId'],
        ])] =
        values['SnapshotVersion'] as int;
    events.add('cursor');
    return 1;
  }

  @override
  Future<int> update(
    String table,
    Map<String, dynamic> values, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    if (failCursorWrite) throw StateError('cursor unavailable');
    final identity = key(whereArgs!);
    if (!versions.containsKey(identity)) return 0;
    versions[identity] = values['SnapshotVersion'] as int;
    events.add('cursor');
    return 1;
  }

  @override
  Future<T> withTransaction<T>(Future<T> Function() action) async {
    final oldVersions = Map<String, int>.from(versions);
    final oldIds = List<int>.from(articleIds);
    events.add('begin');
    try {
      final result = await action();
      events.add('commit');
      return result;
    } catch (_) {
      versions
        ..clear()
        ..addAll(oldVersions);
      articleIds = oldIds;
      events.add('rollback');
      rethrow;
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CentralTableSnapshotCursor? _cursor(
  int version, {
  int tableId = 1,
  String term = 'term-a',
  String runtime = 'runtime-a',
}) => CentralTableSnapshotCursor.fromMessage(tableId, {
  'fromTermId': term,
  'sourceRuntimeId': runtime,
  'snapshotVersion': version,
  'snapshotClock': '2026-09-07T13:45:00Z',
});

void main() {
  test('versioned snapshot retries reach durable commit after transport failure',
      () {
    expect(
      shouldApplyTransportMessageDeduplication(
        messageType: 'table_state_changed',
        requestId: null,
        hasDurableSnapshotCursor: true,
      ),
      isFalse,
    );
    expect(
      shouldApplyTransportMessageDeduplication(
        messageType: 'table_state_changed',
        requestId: null,
      ),
      isTrue,
    );
  });

  test(
    'durable cursor rejects stale clear and duplicate after Central restart',
    () async {
      final db = _CursorDb();
      final first = CentralTableSnapshotCommitter(db);
      expect(
        await first.commit(
          cursor: _cursor(10),
          persistSnapshot: () async => true,
        ),
        isTrue,
      );
      final restarted = CentralTableSnapshotCommitter(db);
      for (final version in [9, 10]) {
        expect(
          await restarted.commit(
            cursor: _cursor(version),
            persistSnapshot: () async {
              db.articleIds.clear();
              return true;
            },
          ),
          isFalse,
        );
        expect(db.articleIds, [100, 101]);
      }
    },
  );

  test(
    'newer clear commits and older replacement cannot resurrect rows',
    () async {
      final db = _CursorDb();
      final committer = CentralTableSnapshotCommitter(db);
      final cleared = await committer.commit(
        cursor: _cursor(11),
        persistSnapshot: () async {
          db.events.add('clear');
          db.articleIds.clear();
          return true;
        },
      );
      if (cleared) db.events.add('broadcast');
      expect(db.events, ['begin', 'clear', 'cursor', 'commit', 'broadcast']);
      expect(
        await committer.commit(
          cursor: _cursor(10),
          persistSnapshot: () async {
            db.articleIds = [100, 101];
            return true;
          },
        ),
        isFalse,
      );
      expect(db.articleIds, isEmpty);
    },
  );

  test('failed persistence does not advance the cursor or broadcast', () async {
    final db = _CursorDb();
    final committer = CentralTableSnapshotCommitter(db);
    await expectLater(
      committer.commit(
        cursor: _cursor(12),
        persistSnapshot: () async {
          db.articleIds.clear();
          throw StateError('article insert failed');
        },
      ),
      throwsStateError,
    );
    expect(db.articleIds, [100, 101]);
    expect(db.versions, isEmpty);
    expect(db.events.last, 'rollback');
    expect(
      await committer.commit(
        cursor: _cursor(12),
        persistSnapshot: () async => true,
      ),
      isTrue,
    );
  });

  test('cursor write failure rolls the snapshot back', () async {
    final db = _CursorDb()..failCursorWrite = true;
    await expectLater(
      CentralTableSnapshotCommitter(db).commit(
        cursor: _cursor(12),
        persistSnapshot: () async {
          db.articleIds.clear();
          return true;
        },
      ),
      throwsStateError,
    );
    expect(db.articleIds, [100, 101]);
    expect(db.versions, isEmpty);
  });

  test(
    'runtime terminal table and source-store scopes remain independent',
    () async {
      final db = _CursorDb();
      final committer = CentralTableSnapshotCommitter(db);
      for (final cursor in [
        _cursor(100),
        _cursor(1, runtime: 'runtime-b'),
        _cursor(1, term: 'term-b'),
        _cursor(1, tableId: 2),
      ]) {
        expect(
          await committer.commit(
            cursor: cursor,
            persistSnapshot: () async => true,
          ),
          isTrue,
        );
      }
      expect(db.versions, hasLength(4));
      expect(
        await CentralTableSnapshotCommitter(
          _CursorDb(),
        ).commit(cursor: _cursor(1), persistSnapshot: () async => true),
        isTrue,
      );
    },
  );

  test('legacy missing version or term is accepted without a cursor', () async {
    final db = _CursorDb();
    final committer = CentralTableSnapshotCommitter(db);
    for (final message in <Map<String, dynamic>>[
      {},
      {'fromTermId': 'term-a', 'snapshotVersion': 'not-a-version'},
      {'fromTermId': '', 'snapshotVersion': 1},
    ]) {
      final cursor = CentralTableSnapshotCursor.fromMessage(1, message);
      expect(cursor, isNull);
      expect(
        await committer.commit(
          cursor: cursor,
          persistSnapshot: () async => true,
        ),
        isTrue,
      );
    }
    expect(db.versions, isEmpty);
  });

  test('rejects fractional and noncanonical snapshot versions', () {
    for (final version in [
      11.9,
      -1,
      '011',
      '+11',
      '11.0',
      '1e1',
    ]) {
      expect(
        CentralTableSnapshotCursor.fromMessage(1, {
          'fromTermId': 'term-a',
          'snapshotVersion': version,
        }),
        isNull,
      );
    }
    expect(
      CentralTableSnapshotCursor.fromMessage(1, {
        'fromTermId': 'term-a',
        'snapshotVersion': 11.0,
      })?.version,
      11,
    );
    expect(
      CentralTableSnapshotCursor.fromMessage(1, {
        'fromTermId': 'term-a',
        'snapshotVersion': '11',
      })?.version,
      11,
    );
  });
}
