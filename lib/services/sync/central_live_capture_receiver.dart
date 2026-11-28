import 'live_state_capture_protocol.dart';

class CaptureAuthority {
  const CaptureAuthority(this.deviceId, this.databaseId, this.revision);
  final String deviceId;
  final String databaseId;
  final int revision;
}

abstract class LiveCaptureStore {
  Future<void> ensureSchema();
  Future<T> transaction<T>(Future<T> Function() action);
  Future<CaptureAuthority?> authority();
  Future<LiveCaptureDescriptor?> receipt(String databaseId, int revision);
  Future<LiveCaptureDescriptor?> receiptForRequest(String requestId);
  Future<bool> databaseSeen(String databaseId);
  Future<bool> databaseRetired(String databaseId);
  Future<bool> resetAuthorized(String deviceId, CaptureAuthority authority);
  Future<void> authorizeReset(String deviceId);
  Future<LiveCaptureDescriptor?> stage();
  Future<void> createStage(String deviceId, LiveCaptureDescriptor descriptor);
  Future<bool> stageOwnedBy(String deviceId);
  Future<String?> chunkHash(int number);
  Future<void> saveChunk(int number, String table, String hash, List<Map<String, dynamic>> rows);
  Future<void> applyGraph(LiveCaptureDescriptor descriptor);
  Future<void> commitReceipt(String deviceId, LiveCaptureDescriptor descriptor);
  Future<void> clearStage({bool abandon = false});
}

class CentralLiveCaptureReceiver {
  CentralLiveCaptureReceiver(this.store);
  final LiveCaptureStore store;

  Future<bool> get active async {
    await store.ensureSchema();
    return await store.authority() != null;
  }

  Future<bool> blocksLegacyWrites(Iterable<String> tables) async =>
      tables.any(liveCaptureTables.contains) && await active;

  Future<void> authorizeReset(String deviceId) async {
    await store.ensureSchema();
    await store.transaction(() => store.authorizeReset(deviceId));
  }

  Future<({bool captureReset, List<String> legacyTables})> prepareOverwrite(
    String deviceId, List<String> tables, {bool liveStateCaptureReset = false}
  ) async {
    if (!liveStateCaptureReset && !tables.any(liveCaptureTables.contains)) {
      return (captureReset: false, legacyTables: tables);
    }
    await store.ensureSchema();
    return store.transaction(() async {
      final captureReset = liveStateCaptureReset ||
          await store.authority() != null || await store.stage() != null;
      if (captureReset && !liveCaptureTables.every(tables.contains)) {
        captureError('incomplete_reset_scope', 'Capture reset requires all four protected tables');
      }
      if (captureReset) await store.authorizeReset(deviceId);
      return (
        captureReset: captureReset,
        legacyTables: captureReset
            ? tables.where((table) => !liveCaptureTables.contains(table)).toList()
            : tables,
      );
    });
  }

  Future<Map<String, dynamic>> receive(String deviceId, Map<String, dynamic> message) async {
    final identity = LiveCaptureIdentity.fromMap(message);
    await store.ensureSchema();
    return store.transaction(() async {
      final authority = await store.authority();
      if (await store.databaseRetired(identity.databaseId)) {
        captureError('authority_conflict', 'Database identity is retired', rebootstrap: true);
      }
      final receipt = await store.receipt(identity.databaseId, identity.revision);
      final requestReceipt = await store.receiptForRequest(identity.requestId);
      if (requestReceipt != null && !requestReceipt.identity.sameAs(identity)) {
        captureError('request_conflict', 'Capture UUID was already used', rebootstrap: true);
      }
      if (authority != null &&
          (authority.deviceId != deviceId || authority.databaseId != identity.databaseId)) {
        final allowed = await store.resetAuthorized(deviceId, authority);
        if (!allowed || identity.databaseId == authority.databaseId ||
            await store.databaseSeen(identity.databaseId)) {
          captureError('authority_conflict', 'Explicit reset and a new database ID are required',
              rebootstrap: true);
        }
      }
      if (receipt != null) {
        if (!receipt.identity.sameAs(identity)) {
          captureError('revision_conflict', 'Revision identity differs from durable receipt',
              rebootstrap: true);
        }
        _verifyReplay(receipt, message);
        return _ack(receipt, message, duplicate: true,
            committedRevision: receipt.identity.revision);
      }

      final type = message['type'];
      if (type == 'live_state_capture_begin') {
        final descriptor = LiveCaptureDescriptor.fromBegin(message);
        _validateChain(authority, descriptor, deviceId);
        final existing = await store.stage();
        if (existing != null) {
          if (!existing.identity.sameAs(identity) || existing.payloadHash != descriptor.payloadHash ||
              !await store.stageOwnedBy(deviceId)) {
            // A manual reset can abandon an incomplete previous generation.
            final resetScope = authority ??
                CaptureAuthority(deviceId, existing.identity.databaseId, 0);
            if (!await store.resetAuthorized(deviceId, resetScope) ||
                descriptor.scope != 'store' ||
                descriptor.identity.databaseId == resetScope.databaseId) {
              throw const LiveCaptureError('capture_in_progress', 'Another immutable capture is staged',
                  retryable: true);
            }
            await store.clearStage(abandon: true);
            await store.createStage(deviceId, descriptor);
          }
        } else {
          await store.createStage(deviceId, descriptor);
        }
        return _ack(descriptor, message, duplicate: false);
      }

      final descriptor = await store.stage();
      if (descriptor == null) {
        throw const LiveCaptureError('begin_required', 'Send BEGIN before chunks or COMMIT', retryable: true);
      }
      if (!descriptor.identity.sameAs(identity) || !await store.stageOwnedBy(deviceId)) {
        captureError('identity_conflict', 'Message does not belong to the staged capture');
      }
      _validateChain(authority, descriptor, deviceId);
      if (type == 'live_state_capture_chunk') {
        final rows = descriptor.validateChunk(message);
        final number = message['chunkNumber'] as int;
        final hash = message['sha256'] as String;
        final previousHash = await store.chunkHash(number);
        if (previousHash != null && previousHash != hash) {
          captureError('chunk_conflict', 'Chunk number was already used');
        }
        if (previousHash == null) {
          await store.saveChunk(number, descriptor.manifest[number - 1]['tableName'] as String, hash, rows);
        }
        return _ack(descriptor, message, duplicate: previousHash != null);
      }
      if (type != 'live_state_capture_commit') {
        captureError('unsupported_message', 'Unknown capture message type');
      }
      if (message['payloadHash'] != descriptor.payloadHash) {
        captureError('payload_hash_mismatch', 'COMMIT differs from BEGIN');
      }
      for (final chunk in descriptor.manifest) {
        if (await store.chunkHash(chunk['chunkNumber'] as int) != chunk['sha256']) {
          throw const LiveCaptureError('chunks_missing', 'Not all manifest chunks are durable', retryable: true);
        }
      }
      await store.applyGraph(descriptor);
      await store.commitReceipt(deviceId, descriptor);
      await store.clearStage();
      return _ack(descriptor, message, duplicate: false,
          committedRevision: identity.revision);
    });
  }

  void _validateChain(CaptureAuthority? authority, LiveCaptureDescriptor descriptor, String deviceId) {
    final identity = descriptor.identity;
    if (authority == null || authority.databaseId != identity.databaseId || authority.deviceId != deviceId) {
      if (descriptor.scope != 'store' || identity.previous != 0) {
        captureError('baseline_required', 'A complete store baseline with previousRevision 0 is required',
            rebootstrap: true);
      }
    } else if (identity.previous != authority.revision) {
      captureError('chain_mismatch', 'Expected previousRevision ${authority.revision}',
          rebootstrap: true);
    }
  }

  void _verifyReplay(LiveCaptureDescriptor receipt, Map<String, dynamic> message) {
    if (message['type'] == 'live_state_capture_chunk') {
      receipt.validateChunk(message);
    } else if (message['type'] == 'live_state_capture_begin') {
      if (LiveCaptureDescriptor.fromBegin(message).payloadHash != receipt.payloadHash) {
        captureError('revision_conflict', 'BEGIN differs from durable receipt', rebootstrap: true);
      }
    } else if (message['type'] != 'live_state_capture_commit' ||
        message['payloadHash'] != receipt.payloadHash) {
      captureError('revision_conflict', 'COMMIT differs from durable receipt', rebootstrap: true);
    }
  }

  Map<String, dynamic> _ack(LiveCaptureDescriptor descriptor, Map<String, dynamic> message, {
    required bool duplicate, int? committedRevision,
  }) => {
    ...descriptor.identity.json,
    'type': message['type'] == 'live_state_capture_commit'
        ? 'live_state_capture_ack' : '${message['type']}_ack',
    'payloadHash': descriptor.payloadHash,
    'status': duplicate ? 'duplicate' :
        message['type'] == 'live_state_capture_commit' ? 'committed' : 'staged',
    if (message['type'] == 'live_state_capture_chunk') ...{
      'chunkNumber': message['chunkNumber'], 'sha256': message['sha256'],
    },
    if (committedRevision != null) 'committedRevision': committedRevision.toString(),
  };
}
