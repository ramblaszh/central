import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Shared gzip compression utilities for WebSocket wire messages.
///
/// Messages below [compressionThreshold] bytes are sent as-is (the overhead
/// of gzip headers would exceed the savings). Larger payloads are compressed
/// and prefixed with a 4-byte magic header so the receiver can detect
/// compressed frames without out-of-band signalling.
///
/// Format:
///   Uncompressed: raw UTF-8 JSON bytes  (or raw JSON string on plain WS)
///   Compressed:   [0x1F, 0x8B, ...] gzip stream (starts with gzip magic bytes)
///
/// The receiver checks the first two bytes: if they are 0x1F 0x8B (the
/// standard gzip magic number), it decompresses first; otherwise it treats the
/// payload as plain UTF-8 JSON.
class WireCompression {
  /// Payloads smaller than this (in bytes) are not compressed.
  static const int compressionThreshold = 1024; // 1 KB

  // Gzip magic bytes (RFC 1952)
  static const int _gzipMagic1 = 0x1F;
  static const int _gzipMagic2 = 0x8B;

  /// Compress a JSON map for sending over the wire.
  ///
  /// Returns a [Uint8List] that is either:
  /// - Raw UTF-8 JSON (if payload < threshold)
  /// - Gzip-compressed UTF-8 JSON (if payload >= threshold)
  static Uint8List compressMessage(Map<String, dynamic> message) {
    final jsonBytes = Uint8List.fromList(utf8.encode(jsonEncode(message)));
    if (jsonBytes.length < compressionThreshold) {
      return jsonBytes;
    }
    return Uint8List.fromList(gzip.encode(jsonBytes));
  }

  /// Decompress an incoming wire payload back to a JSON map.
  ///
  /// Automatically detects whether the payload is gzip-compressed by checking
  /// the magic bytes.
  static Map<String, dynamic>? decompressMessage(List<int> data) {
    if (data.isEmpty) return null;
    List<int> jsonBytes;
    if (data.length >= 2 && data[0] == _gzipMagic1 && data[1] == _gzipMagic2) {
      jsonBytes = gzip.decode(data);
    } else {
      jsonBytes = data;
    }
    final decoded = jsonDecode(utf8.decode(jsonBytes));
    return decoded is Map<String, dynamic> ? decoded : null;
  }

  /// Compress raw bytes (for use with the encrypted Central channel where
  /// the caller controls the byte pipeline).
  ///
  /// Returns compressed bytes if above threshold, otherwise returns [data] unchanged.
  static Uint8List compressBytes(Uint8List data) {
    if (data.length < compressionThreshold) return data;
    return Uint8List.fromList(gzip.encode(data));
  }

  /// Decompress raw bytes. Auto-detects gzip via magic bytes.
  static Uint8List decompressBytes(Uint8List data) {
    if (data.length >= 2 && data[0] == _gzipMagic1 && data[1] == _gzipMagic2) {
      return Uint8List.fromList(gzip.decode(data));
    }
    return data;
  }

  /// Check if data appears to be gzip compressed.
  static bool isCompressed(List<int> data) {
    return data.length >= 2 && data[0] == _gzipMagic1 && data[1] == _gzipMagic2;
  }
}
