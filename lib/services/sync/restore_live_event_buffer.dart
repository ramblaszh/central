import 'dart:collection';
import 'dart:convert';

/// Keeps the complete post-start live stream until restore transfer finishes.
/// Overflow is an explicit restore failure, never permission to drop an event.
class RestoreLiveEventBuffer {
  RestoreLiveEventBuffer({
    this.maxEvents = 1000,
    this.maxBytes = 8 * 1024 * 1024,
  });

  final int maxEvents;
  final int maxBytes;
  final Queue<({String json, int bytes, int sequence})> _pending = Queue();
  int _bytes = 0;
  int _sequence = 0;

  int get length => _pending.length;
  int get sequence => _sequence;

  void add(Map<String, dynamic> message) {
    final json = jsonEncode(message);
    final bytes = utf8.encode(json).length;
    if (_pending.length >= maxEvents || _bytes + bytes > maxBytes) {
      throw StateError('Restore live-event buffer exceeded its limit');
    }
    _pending.add((json: json, bytes: bytes, sequence: ++_sequence));
    _bytes += bytes;
  }

  void discardCovered({
    required int throughSequence,
    required Set<String> tables,
    required bool includesTableSnapshots,
  }) {
    _pending.removeWhere((entry) {
      if (entry.sequence > throughSequence) return false;
      final message = jsonDecode(entry.json) as Map;
      final data = message['data'];
      final covered = (message['eventType'] == 'table_state_changed' &&
              includesTableSnapshots) ||
          (message['eventType'] == 'data_sync' &&
              data is Map &&
              tables.contains(data['tableName']));
      if (covered) _bytes -= entry.bytes;
      return covered;
    });
  }

  Future<void> drain({
    required bool Function() isCurrent,
    required Future<void> Function(Map<String, dynamic>) send,
    required void Function() onDrained,
  }) async {
    while (isCurrent()) {
      if (_pending.isEmpty) {
        // Clear the restore flag synchronously with the empty check so arrivals
        // cannot become stranded between the final send and session teardown.
        onDrained();
        return;
      }
      final entry = _pending.removeFirst();
      _bytes -= entry.bytes;
      await send(Map<String, dynamic>.from(jsonDecode(entry.json) as Map));
    }
  }
}
