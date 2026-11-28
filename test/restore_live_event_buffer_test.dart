import 'dart:async';

import 'package:central/services/sync/restore_live_event_buffer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'drains mixed events and arrivals during replay in FIFO order',
    () async {
      final buffer = RestoreLiveEventBuffer();
      buffer.add({'eventType': 'data_sync', 'sequence': 1});
      buffer.add({'eventType': 'table_state_changed', 'sequence': 2});
      final sending = Completer<void>();
      final release = Completer<void>();
      final delivered = <int>[];
      var active = true;
      final drained = buffer.drain(
        isCurrent: () => active,
        send: (event) async {
          delivered.add(event['sequence'] as int);
          if (delivered.length == 1) {
            sending.complete();
            await release.future;
          }
        },
        onDrained: () => active = false,
      );
      await sending.future;
      buffer.add({'eventType': 'data_sync', 'sequence': 3});
      expect(active, isTrue);
      release.complete();
      await drained;
      expect(delivered, [1, 2, 3]);
      expect(active, isFalse);
      expect(buffer.length, 0);
    },
  );

  test('captures immutable signed/menu/kitchen payloads', () async {
    final buffer = RestoreLiveEventBuffer();
    final article = <String, dynamic>{
      'ID': 101,
      'Quantity': -2,
      'KitchenTicketPrinted': true,
      'KitchenTicketPrintedQuantity': 2,
      'MenuDetailsJson': '{"PlateStatuses":{"1":"done"}}',
    };
    buffer.add({
      'data': {
        'ordersIntent': 'replace',
        'snapshotVersion': 9,
        'sourceRuntimeId': 'runtime-a',
        'articles': [article],
      },
    });
    article['Quantity'] = 8;
    Map<String, dynamic>? received;
    await buffer.drain(
      isCurrent: () => true,
      send: (event) async => received = event,
      onDrained: () {},
    );
    expect(received!['data']['articles'][0]['Quantity'], -2);
    expect(received!['data']['articles'][0]['ID'], 101);
    expect(received!['data']['articles'][0]['KitchenTicketPrinted'], isTrue);
    expect(received!['data']['sourceRuntimeId'], 'runtime-a');
  });

  test('supersession leaves unsent events for the next restore', () async {
    final buffer = RestoreLiveEventBuffer();
    buffer.add({'sequence': 1});
    buffer.add({'sequence': 2});
    var current = true;
    var oldFinalized = false;
    final delivered = <int>[];
    await buffer.drain(
      isCurrent: () => current,
      send: (event) async {
        delivered.add(event['sequence'] as int);
        current = false;
      },
      onDrained: () => oldFinalized = true,
    );
    expect(oldFinalized, isFalse);
    expect(buffer.length, 1);
    buffer.add({'sequence': 3});
    await buffer.drain(
      isCurrent: () => true,
      send: (event) async => delivered.add(event['sequence'] as int),
      onDrained: () {},
    );
    expect(delivered, [1, 2, 3]);
  });

  test('send failure does not finalize a successful restore', () async {
    final buffer = RestoreLiveEventBuffer()..add({'sequence': 1});
    var finalized = false;
    await expectLater(
      buffer.drain(
        isCurrent: () => true,
        send: (_) async => throw StateError('socket closed'),
        onDrained: () => finalized = true,
      ),
      throwsStateError,
    );
    expect(finalized, isFalse);
  });

  test(
    'count and byte limits reject overflow without dropping older events',
    () {
      final countLimited = RestoreLiveEventBuffer(maxEvents: 1);
      countLimited.add({'sequence': 1});
      expect(() => countLimited.add({'sequence': 2}), throwsStateError);
      expect(countLimited.length, 1);
      final byteLimited = RestoreLiveEventBuffer(maxBytes: 10);
      expect(() => byteLimited.add({'payload': 'too large'}), throwsStateError);
      expect(byteLimited.length, 0);
    },
  );
}
