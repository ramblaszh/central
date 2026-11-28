import 'package:flutter_test/flutter_test.dart';
import 'package:central/services/central_server_manager.dart';

void main() {
  test(
    'central consistency checksum honors request metadata and canonical values',
    () {
      const requestEntry = <String, dynamic>{
        'columns': ['ID', 'Description', 'ModifiedSince', 'Inactive'],
        'ignoredColumns': ['ModifiedSince'],
        'nullEquivalentDefaults': {'Inactive': 0},
      };

      final localChecksum = centralChecksumForConsistencyRows(
        const [
          {
            'ID': 1,
            'Description': 'Mesa',
            'ModifiedSince': '2026-05-25T12:34:32.817',
            'Inactive': 0,
            'LocalOnly': 'client',
          },
        ],
        requestEntry,
      );

      final centralChecksum = centralChecksumForConsistencyRows(
        const [
          {
            'ID': '1',
            'Description': 'Mesa',
            'ModifiedSince': '2026-05-25T12:30:00.000',
            'Inactive': null,
            'ServerOnly': 'central',
          },
        ],
        requestEntry,
      );

      expect(centralChecksum.rowCount, localChecksum.rowCount);
      expect(centralChecksum.checksum, localChecksum.checksum);
    },
  );

  test(
    'central consistency delta plan isolates changed and deleted rows',
    () {
      final requestEntry = <String, dynamic>{
        'columns': ['ID', 'Description', 'Inactive'],
        'ignoredColumns': ['ModifiedSince'],
        'nullEquivalentDefaults': {'Inactive': 0},
        'primaryKeyColumns': ['ID'],
      };

      final clientRows = [
        {
          'ID': 1,
          'Description': 'Mesa',
          'Inactive': 0,
          'ModifiedSince': '2026-05-25T12:34:32.817',
        },
        {
          'ID': 2,
          'Description': 'Old only on client',
          'Inactive': 0,
        },
      ];
      requestEntry['rowFingerprints'] = clientRows
          .map(
            (row) => {
              'key': {'ID': row['ID']},
              'rowHash': centralChecksumForConsistencyRows([row], requestEntry)
                  .checksum,
            },
          )
          .toList(growable: false);

      final plan = planConsistencyTableDelta(
        centralRows: const [
          {
            'ID': 1,
            'Description': 'Mesa renovada',
            'Inactive': null,
            'ModifiedSince': '2026-06-18T15:00:00.000',
          },
          {
            'ID': 3,
            'Description': 'New only on central',
            'Inactive': 0,
          },
        ],
        requestEntry: requestEntry,
      );

      expect(plan.useDelta, isTrue);
      expect(plan.mode, 'delta');
      expect(plan.primaryKeyColumns, ['ID']);
      expect(
        plan.upsertRows.map((row) => row['ID']).toList(growable: false),
        [1, 3],
      );
      expect(plan.deletedKeys, [
        {'ID': 2},
      ]);
    },
  );

  test(
    'central consistency delta plan matches numeric and string primary key identities',
    () {
      final requestEntry = <String, dynamic>{
        'columns': ['ID', 'Description'],
        'primaryKeyColumns': ['ID'],
        'rowFingerprints': [
          {
            'key': {'ID': '1'},
            'rowHash': centralChecksumForConsistencyRows(
              const [
                {'ID': '1', 'Description': 'Mesa'},
              ],
              const {
                'columns': ['ID', 'Description'],
              },
            ).checksum,
          },
        ],
      };

      final plan = planConsistencyTableDelta(
        centralRows: const [
          {
            'ID': 1,
            'Description': 'Mesa',
          },
        ],
        requestEntry: requestEntry,
      );

      expect(plan.useDelta, isFalse);
      expect(plan.reason, 'row_fingerprints_match_but_table_checksum_differs');
      expect(plan.upsertRows, isEmpty);
      expect(plan.deletedKeys, isEmpty);
    },
  );
}