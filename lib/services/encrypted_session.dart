/// Server-side encryption session for Central ↔ TPV WebSocket communication.
///
/// Uses X25519 key exchange + HKDF-SHA256 key derivation + AES-256-GCM
/// authenticated encryption (mirroring the client's native CryptoSession).
///
/// Protocol:
///   1. Client sends `client_hello` JSON (public key, nonce, app_secret_hash)
///   2. Server validates secret hash, generates keypair, derives session key
///   3. Server sends `server_hello` JSON (public key, nonce, app_secret_hash)
///   4. All subsequent traffic is binary: nonce(12) || ciphertext || tag(16)
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random;
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../utils/logging_util.dart';

// ── Crypto primitives ────────────────────────────────────────────────

final _x25519 = X25519();
final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
final _aesGcm = AesGcm.with256bits(nonceLength: 12);

// ── Embedded Application Secret ──────────────────────────────────────
// This MUST match the secret compiled into the native DLL (app_secret.h).
// If you regenerate the DLL secret, update this list to match.
const List<int> appSecret = [
  0x4c, 0xca, 0xc0, 0x40, 0xa2, 0xc8, 0x46, 0x28,
  0x8f, 0x85, 0x83, 0xf2, 0xaa, 0x6e, 0x9a, 0x83,
  0x37, 0x12, 0x83, 0x0c, 0x7e, 0xea, 0x27, 0x01,
  0x70, 0xf0, 0x01, 0x41, 0x1f, 0x95, 0xf1, 0xbd,
];

/// Compute SHA-256 of the embedded secret for handshake verification.
Future<Uint8List> _computeAppSecretHash() async {
  final sha256 = Sha256();
  final hash = await sha256.hash(appSecret);
  return Uint8List.fromList(hash.bytes);
}

/// Fill a buffer with cryptographically secure random bytes.
void _fillRandom(Uint8List buf) {
  final rng = Random.secure();
  for (var i = 0; i < buf.length; i++) {
    buf[i] = rng.nextInt(256);
  }
}

/// A server-side encryption session mirroring the client's CryptoSession.
///
/// Created via [handshake], which performs the full X25519 key exchange.
/// Then use [encrypt] / [decrypt] for all subsequent WebSocket traffic.
/// Call [close] when the connection ends to destroy the session key.
class ServerCryptoSession {
  final SecretKey _sessionKey;
  bool _closed = false;

  ServerCryptoSession._(this._sessionKey);

  /// Perform the key-exchange handshake with a connected client.
  ///
  /// 1. Receives `client_hello` with `client_public_key`, `client_nonce`,
  ///    `app_secret_hash`, and optionally `api_key_hash`.
  /// 2. Validates the client's app secret hash against ours.
  /// 3. If [expectedApiKeyHash] is provided, validates the client's
  ///    `api_key_hash` matches — proving the client knows the registered apiKey.
  /// 4. Generates server X25519 keypair and `server_nonce`.
  /// 5. Computes shared secret and derives session key via HKDF.
  /// 6. Sends `server_hello` back.
  ///
  /// After this returns, all subsequent messages on [ws] will be binary
  /// encrypted frames. Use `ws.listen(...)` to receive them.
  static Future<ServerCryptoSession> handshake(
    WebSocket ws, {
    Stream<dynamic>? messageStream,
    String? expectedApiKeyHash,
  }) async {
    // 1. Receive client_hello (first message on the socket)
    final raw = await (messageStream ?? ws).first;
    final clientHello = jsonDecode(raw as String) as Map<String, dynamic>;
    LoggingUtil.info(
      '[ServerCryptoSession] Received handshake payload '
      'type=${clientHello['type']} '
      'apiKeyHashPresent=${clientHello['api_key_hash'] != null}',
    );

    if (clientHello['type'] != 'client_hello') {
      throw StateError('Expected client_hello, got ${clientHello['type']}');
    }

    final clientPublicKeyBytes =
        base64Decode(clientHello['client_public_key'] as String);
    final clientNonceBytes =
        base64Decode(clientHello['client_nonce'] as String);

    // 1b. Verify client's app secret hash matches ours
    final clientSecretHash = clientHello['app_secret_hash'] as String?;
    final serverSecretHashBytes = await _computeAppSecretHash();
    final serverSecretHashB64 = base64Encode(serverSecretHashBytes);

    if (clientSecretHash == null) {
      ws.add(jsonEncode({
        'type': 'error',
        'message': 'Missing app_secret_hash — client DLL version mismatch',
      }));
      throw StateError('Client did not send app_secret_hash');
    }
    if (clientSecretHash != serverSecretHashB64) {
      ws.add(jsonEncode({
        'type': 'error',
        'message': 'app_secret_hash mismatch — DLL version mismatch',
      }));
      throw StateError('Client app_secret_hash mismatch');
    }

    // 1c. Verify client's API key hash (proves client knows the registered apiKey)
    if (expectedApiKeyHash != null) {
      final clientApiKeyHash = clientHello['api_key_hash'] as String?;
      if (clientApiKeyHash == null) {
        ws.add(jsonEncode({
          'type': 'error',
          'message': 'Missing api_key_hash — client must send SHA256(apiKey)',
        }));
        throw StateError('Client did not send api_key_hash');
      }
      if (clientApiKeyHash != expectedApiKeyHash) {
        ws.add(jsonEncode({
          'type': 'error',
          'message': 'api_key_hash mismatch — invalid API key',
        }));
        throw StateError('Client api_key_hash mismatch');
      }
    }

    // 2. Generate server keypair + nonce
    final serverKeyPair = await _x25519.newKeyPair();
    final serverNonceBytes = Uint8List(32);
    _fillRandom(serverNonceBytes);

    // 3. Compute shared secret
    final clientPublicKey = SimplePublicKey(
      clientPublicKeyBytes,
      type: KeyPairType.x25519,
    );
    final sharedSecretResult = await _x25519.sharedSecretKey(
      keyPair: serverKeyPair,
      remotePublicKey: clientPublicKey,
    );

    // 4. Derive session key via HKDF
    //    salt  = client_nonce(32) || server_nonce(32)
    //    info  = appSecret(32)  || "ws-session-key"(14)
    final salt = Uint8List(64);
    salt.setAll(0, clientNonceBytes);
    salt.setAll(32, serverNonceBytes);

    final hkdfInfo = Uint8List(appSecret.length + 14);
    hkdfInfo.setAll(0, appSecret);
    hkdfInfo.setAll(appSecret.length, utf8.encode('ws-session-key'));

    final sessionKey = await _hkdf.deriveKey(
      secretKey: sharedSecretResult,
      nonce: salt,
      info: hkdfInfo,
    );

    // 5. Send server_hello
    final serverPublicKey = await serverKeyPair.extractPublicKey();
    ws.add(jsonEncode({
      'type': 'server_hello',
      'server_public_key': base64Encode(serverPublicKey.bytes),
      'server_nonce': base64Encode(serverNonceBytes),
      'app_secret_hash': serverSecretHashB64,
    }));

    LoggingUtil.info(
      '[ServerCryptoSession] Handshake completed successfully',
    );
    return ServerCryptoSession._(sessionKey);
  }

  /// Encrypt [plaintext] → `nonce(12) || ciphertext || tag(16)`.
  Future<Uint8List> encrypt(Uint8List plaintext) async {
    _ensureOpen();
    final secretBox = await _aesGcm.encrypt(
      plaintext,
      secretKey: _sessionKey,
    );

    // Pack: nonce(12) || ciphertext || tag(16)
    final output = Uint8List(12 + secretBox.cipherText.length + 16);
    output.setAll(0, secretBox.nonce);
    output.setAll(12, secretBox.cipherText);
    output.setAll(12 + secretBox.cipherText.length, secretBox.mac.bytes);
    return output;
  }

  /// Decrypt `nonce(12) || ciphertext || tag(16)` → plaintext.
  Future<Uint8List> decrypt(Uint8List message) async {
    _ensureOpen();

    final nonce = message.sublist(0, 12);
    final ciphertextAndTag = message.sublist(12);
    final ciphertext =
        ciphertextAndTag.sublist(0, ciphertextAndTag.length - 16);
    final mac = Mac(ciphertextAndTag.sublist(ciphertextAndTag.length - 16));

    final secretBox = SecretBox(
      ciphertext,
      nonce: nonce,
      mac: mac,
    );

    final plaintext = await _aesGcm.decrypt(
      secretBox,
      secretKey: _sessionKey,
    );
    return Uint8List.fromList(plaintext);
  }

  /// Whether this session has been closed.
  bool get isClosed => _closed;

  /// Destroy the session key and mark this session as closed.
  void close() {
    if (_closed) return;
    _closed = true;
    _sessionKey.destroy();
  }

  void _ensureOpen() {
    if (_closed) throw StateError('ServerCryptoSession is closed');
  }
}
