import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Remote Support Relay — relays WebSocket traffic between Android and PC.
///
/// This is an opaque relay: it NEVER decrypts payloads. E2E encryption is
/// between the Android device and the PC using CryptoSession.
///
/// Endpoints:
///   /ws/remote-support-register — Android device registers a session (PIN).
///   /ws/remote-support-connect  — PC connects using a session PIN.
///
/// Once paired, all messages are forwarded bidirectionally.
class RemoteSupportRelay {
  HttpServer? _httpServer;
  int? _boundPort;
  Timer? _cleanupTimer;

  /// Active sessions: PIN → session data.
  final Map<String, _RelaySession> _sessions = {};

  /// Port range to scan.
  static const int _portStart = 9999;
  static const int _portEnd = 9900;

  /// Max concurrent sessions.
  static const int maxSessions = 50;

  /// Session expiry when waiting for PC (no pair yet).
  static const Duration unpairExpiry = Duration(minutes: 10);

  /// Max session duration once paired.
  static const Duration maxSessionDuration = Duration(hours: 2);

  bool get isRunning => _httpServer != null;
  int? get port => _boundPort;
  int get activeSessions =>
      _sessions.values.where((s) => s.pcSocket != null).length;
  int get waitingSessions =>
      _sessions.values.where((s) => s.pcSocket == null).length;

  /// Start the relay server, scanning ports 9999 down to 9900.
  Future<void> start() async {
    if (_httpServer != null) return;

    for (var port = _portStart; port >= _portEnd; port--) {
      try {
        _httpServer = await HttpServer.bind('0.0.0.0', port);
        _boundPort = port;
        print('[RemoteSupportRelay] Listening on port $port');
        break;
      } on SocketException {
        // Port occupied, try next.
        continue;
      }
    }

    if (_httpServer == null) {
      throw Exception(
          'Could not bind to any port in range $_portEnd–$_portStart');
    }

    _httpServer!.listen(_handleRequest);

    // Periodic cleanup of expired sessions
    _cleanupTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _cleanupExpiredSessions(),
    );
  }

  /// Stop the relay and close all sessions.
  Future<void> stop() async {
    _cleanupTimer?.cancel();
    _cleanupTimer = null;

    for (final session in _sessions.values) {
      await _closeSession(session);
    }
    _sessions.clear();

    await _httpServer?.close(force: true);
    _httpServer = null;
    _boundPort = null;
    print('[RemoteSupportRelay] Stopped');
  }

  void _handleRequest(HttpRequest request) async {
    final path = request.uri.path;

    if (path == '/ws/remote-support-register' &&
        WebSocketTransformer.isUpgradeRequest(request)) {
      await _handleRegister(request);
    } else if (path == '/ws/remote-support-connect' &&
        WebSocketTransformer.isUpgradeRequest(request)) {
      await _handleConnect(request);
    } else {
      request.response
        ..statusCode = HttpStatus.notFound
        ..write('Not Found')
        ..close();
    }
  }

  /// Android device registers a session with a PIN.
  Future<void> _handleRegister(HttpRequest request) async {
    final ws = await WebSocketTransformer.upgrade(request);
    final wsBroadcast = ws.asBroadcastStream();

    try {
      // Wait for register message
      final raw = await wsBroadcast.first
          .timeout(const Duration(seconds: 15));
      final msg = jsonDecode(raw as String) as Map<String, dynamic>;

      if (msg['type'] != 'register') {
        ws.add(jsonEncode({'type': 'relay_error', 'reason': 'Expected register message'}));
        await ws.close();
        return;
      }

      final pin = msg['sessionPin'] as String?;
      if (pin == null || pin.length != 6) {
        ws.add(jsonEncode({'type': 'relay_error', 'reason': 'Invalid PIN format'}));
        await ws.close();
        return;
      }

      // Check for capacity
      if (_sessions.length >= maxSessions) {
        ws.add(jsonEncode({'type': 'relay_error', 'reason': 'Relay at capacity'}));
        await ws.close();
        return;
      }

      // Check for PIN collision
      if (_sessions.containsKey(pin)) {
        ws.add(jsonEncode({'type': 'relay_error', 'reason': 'PIN already in use'}));
        await ws.close();
        return;
      }

      final session = _RelaySession(
        pin: pin,
        androidSocket: ws,
        androidStream: wsBroadcast,
        deviceInfo: msg['deviceInfo'] as Map<String, dynamic>? ?? {},
        registeredAt: DateTime.now(),
      );
      _sessions[pin] = session;

      // Send confirmation
      ws.add(jsonEncode({'type': 'registered'}));

      print('[RemoteSupportRelay] Session registered: PIN=$pin '
          '(${_sessions.length} total)');

      // Listen for disconnect
      wsBroadcast.listen(
        null, // Messages are forwarded once paired
        onDone: () {
          print('[RemoteSupportRelay] Android disconnected, PIN=$pin');
          _removeSession(pin);
        },
        onError: (_) => _removeSession(pin),
      );
    } catch (e) {
      print('[RemoteSupportRelay] Registration error: $e');
      try {
        await ws.close();
      } catch (_) {}
    }
  }

  /// PC connects to an existing session using a PIN.
  Future<void> _handleConnect(HttpRequest request) async {
    final ws = await WebSocketTransformer.upgrade(request);
    final wsBroadcast = ws.asBroadcastStream();

    try {
      // Wait for connect message
      final raw = await wsBroadcast.first
          .timeout(const Duration(seconds: 15));
      final msg = jsonDecode(raw as String) as Map<String, dynamic>;

      if (msg['type'] != 'connect') {
        ws.add(jsonEncode({'type': 'relay_error', 'reason': 'Expected connect message'}));
        await ws.close();
        return;
      }

      final pin = msg['sessionPin'] as String?;
      final session = pin != null ? _sessions[pin] : null;

      if (session == null) {
        ws.add(jsonEncode({'type': 'relay_error', 'reason': 'Session not found'}));
        await ws.close();
        return;
      }

      if (session.pcSocket != null) {
        ws.add(jsonEncode({'type': 'relay_error', 'reason': 'Session already has a viewer'}));
        await ws.close();
        return;
      }

      // Pair the sockets
      session.pcSocket = ws;
      session.pcStream = wsBroadcast;
      session.pairedAt = DateTime.now();

      // Notify both sides
      ws.add(jsonEncode({'type': 'paired'}));
      session.androidSocket.add(jsonEncode({'type': 'paired'}));

      print('[RemoteSupportRelay] Session paired: PIN=$pin');

      // Start relaying: Android → PC
      session.androidSubscription = session.androidStream!.listen(
        (data) {
          try {
            session.pcSocket?.add(data);
            session.bytesRelayed += _dataLength(data);
          } catch (_) {
            _removeSession(pin!);
          }
        },
        onDone: () => _removeSession(pin!),
        onError: (_) => _removeSession(pin!),
      );

      // Start relaying: PC → Android
      session.pcSubscription = wsBroadcast.listen(
        (data) {
          try {
            session.androidSocket.add(data);
            session.bytesRelayed += _dataLength(data);
          } catch (_) {
            _removeSession(pin!);
          }
        },
        onDone: () => _removeSession(pin!),
        onError: (_) => _removeSession(pin!),
      );
    } catch (e) {
      print('[RemoteSupportRelay] Connect error: $e');
      try {
        await ws.close();
      } catch (_) {}
    }
  }

  int _dataLength(dynamic data) {
    if (data is List<int>) return data.length;
    if (data is String) return data.length;
    return 0;
  }

  void _removeSession(String pin) {
    final session = _sessions.remove(pin);
    if (session != null) {
      _closeSession(session);
      final duration = session.pairedAt != null
          ? DateTime.now().difference(session.pairedAt!)
          : DateTime.now().difference(session.registeredAt);
      print('[RemoteSupportRelay] Session ended: PIN=$pin '
          'duration=${duration.inSeconds}s '
          'bytes=${session.bytesRelayed}');
    }
  }

  Future<void> _closeSession(_RelaySession session) async {
    session.androidSubscription?.cancel();
    session.pcSubscription?.cancel();
    try {
      await session.androidSocket.close();
    } catch (_) {}
    try {
      await session.pcSocket?.close();
    } catch (_) {}
  }

  void _cleanupExpiredSessions() {
    final now = DateTime.now();
    final toRemove = <String>[];

    for (final entry in _sessions.entries) {
      final session = entry.value;
      if (session.pcSocket == null) {
        // Unpaired — check registration expiry
        if (now.difference(session.registeredAt) > unpairExpiry) {
          toRemove.add(entry.key);
        }
      } else if (session.pairedAt != null) {
        // Paired — check max duration
        if (now.difference(session.pairedAt!) > maxSessionDuration) {
          toRemove.add(entry.key);
        }
      }
    }

    for (final pin in toRemove) {
      print('[RemoteSupportRelay] Expiring session: PIN=$pin');
      _removeSession(pin);
    }
  }
}

class _RelaySession {
  final String pin;
  final WebSocket androidSocket;
  final Stream<dynamic>? androidStream;
  final Map<String, dynamic> deviceInfo;
  final DateTime registeredAt;

  WebSocket? pcSocket;
  Stream<dynamic>? pcStream;
  DateTime? pairedAt;
  int bytesRelayed = 0;

  StreamSubscription? androidSubscription;
  StreamSubscription? pcSubscription;

  _RelaySession({
    required this.pin,
    required this.androidSocket,
    required this.androidStream,
    required this.deviceInfo,
    required this.registeredAt,
  });
}
