import 'dart:async';
import 'dart:io';

class LoggingUtil {
  static const String _windowsLogDir = r'C:\ProgramData\central\logs';
  static const String _currentLogFileName = 'central_current.log';
  static const String _currentLogDateFileName = 'central_current.date';
  static const String _consoleLoggingEnvVar = 'CENTRAL_ENABLE_CONSOLE_LOG';

  static RandomAccessFile? _logFile;
  static Future<void> _pendingWrites = Future<void>.value();
  static Timer? _flushTimer;
  static String? _currentLogFilePath;
  static bool _initialized = false;
  static bool _mirrorStdout = false;
  static bool _mirrorStderr = false;

  static Future<void> initialize() async {
    _setupLogFile();
    info('==============================================================');
    info('Central logging initialized: $_currentLogFilePath');
  }

  static String? get currentLogFilePath => _currentLogFilePath;

  static void debug(Object? message, {Object? error, StackTrace? stackTrace}) {
    _write('D', message, error: error, stackTrace: stackTrace);
  }

  static void info(Object? message, {Object? error, StackTrace? stackTrace}) {
    _write('I', message, error: error, stackTrace: stackTrace);
  }

  static void warning(
    Object? message, {
    Object? error,
    StackTrace? stackTrace,
  }) {
    _write('W', message, error: error, stackTrace: stackTrace);
  }

  static void error(Object? message, {Object? error, StackTrace? stackTrace}) {
    _write('E', message, error: error, stackTrace: stackTrace);
  }

  static Future<void> flush() {
    final logFile = _logFile;
    if (logFile == null) return _pendingWrites;
    _pendingWrites = _pendingWrites.then((_) async {
      try {
        await logFile.flush();
      } catch (_) {}
    });
    return _pendingWrites;
  }

  static Future<String> readCurrentLogFile() async {
    await flush();
    final filePath = _currentLogFilePath;
    if (filePath == null) return '';
    final file = File(filePath);
    if (!file.existsSync()) return '';
    return file.readAsString();
  }

  static void dispose() {
    _flushTimer?.cancel();
    _flushTimer = null;
    final logFile = _logFile;
    _logFile = null;
    _initialized = false;
    if (logFile == null) return;
    _pendingWrites = _pendingWrites.then((_) async {
      try {
        await logFile.flush();
        await logFile.close();
      } catch (e) {
        _tryMirrorConsole('Error closing Central log file: $e', preferStderr: true);
      }
    });
  }

  static void _write(
    String level,
    Object? message, {
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (!_initialized) {
      _setupLogFile();
    }

    final timestamp = DateTime.now().toIso8601String();
    final buffer = StringBuffer('[$level] TIME: $timestamp $message');
    if (error != null) {
      buffer.write(' | error: $error');
    }
    if (stackTrace != null) {
      buffer.write('\n$stackTrace');
    }

    final line = buffer.toString();
    try {
      if ((level == 'E' || level == 'W') && _mirrorStderr) {
        stderr.writeln(line);
      } else if (_mirrorStdout) {
        stdout.writeln(line);
      }
    } catch (_) {}

    final logFile = _logFile;
    if (logFile != null) {
      _pendingWrites = _pendingWrites.then((_) async {
        try {
          await logFile.writeString('$line\n');
        } catch (e) {
          _tryMirrorConsole('Error writing Central log file: $e', preferStderr: true);
        }
      });
    }
  }

  static void _setupLogFile() {
    if (_initialized) return;

    try {
      final dir = Directory(_windowsLogDir);
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }

      final today = DateTime.now().toIso8601String().substring(0, 10);
      final file = File('$_windowsLogDir\\$_currentLogFileName');
      final dateFile = File('$_windowsLogDir\\$_currentLogDateFileName');
      final previousDate = dateFile.existsSync()
          ? dateFile.readAsStringSync().trim()
          : null;
      final shouldRotate =
          !file.existsSync() || previousDate == null || previousDate != today;

      if (shouldRotate) {
        if (file.existsSync() &&
            previousDate != null &&
            previousDate != today) {
          final archivedFile = File(
            '$_windowsLogDir\\central_$previousDate.log',
          );
          try {
            file.copySync(archivedFile.path);
          } catch (e) {
            _tryMirrorConsole('Failed to archive Central log: $e', preferStderr: true);
          }
        }

        file.writeAsStringSync('');
        dateFile.writeAsStringSync(today);
        _purgeOldLogs(dir);
      }

      _logFile = file.openSync(mode: FileMode.append);
      _currentLogFilePath = file.path;
      _mirrorStdout = _canMirrorToConsole(stdout);
      _mirrorStderr = _canMirrorToConsole(stderr);
      _initialized = true;
      _flushTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
        unawaited(flush());
      });
    } catch (e, stackTrace) {
      _initialized = true;
      _tryMirrorConsole(
        'Failed to initialize Central logging: $e\n$stackTrace',
        preferStderr: true,
      );
    }
  }

  static void _purgeOldLogs(Directory logDir) {
    try {
      final cutoff = DateTime.now().subtract(const Duration(days: 30));
      final datePattern = RegExp(r'central_(\d{4}-\d{2}-\d{2})\.log$');
      for (final entity in logDir.listSync()) {
        if (entity is! File) continue;
        final match = datePattern.firstMatch(_basename(entity.path));
        if (match == null) continue;
        final fileDate = DateTime.tryParse(match.group(1)!);
        if (fileDate != null && fileDate.isBefore(cutoff)) {
          entity.deleteSync();
        }
      }
    } catch (e) {
      _tryMirrorConsole('Failed to purge Central logs: $e', preferStderr: true);
    }
  }

  static String _basename(String filePath) {
    final normalized = filePath.replaceAll('\\', '/');
    final index = normalized.lastIndexOf('/');
    return index == -1 ? normalized : normalized.substring(index + 1);
  }

  static bool _canMirrorToConsole(Stdout sink) {
    final allowConsoleLogging =
        Platform.environment[_consoleLoggingEnvVar] == '1';
    if (Platform.isWindows && !allowConsoleLogging) {
      return false;
    }
    try {
      return sink.hasTerminal;
    } catch (_) {
      return false;
    }
  }

  static void _tryMirrorConsole(
    String line, {
    required bool preferStderr,
  }) {
    try {
      if (preferStderr && _mirrorStderr) {
        stderr.writeln(line);
      } else if (!preferStderr && _mirrorStdout) {
        stdout.writeln(line);
      }
    } catch (_) {}
  }
}

void logDebug(Object? message, {Object? error, StackTrace? stackTrace}) {
  LoggingUtil.debug(message, error: error, stackTrace: stackTrace);
}

void logInfo(Object? message, {Object? error, StackTrace? stackTrace}) {
  LoggingUtil.info(message, error: error, stackTrace: stackTrace);
}

void logWarning(Object? message, {Object? error, StackTrace? stackTrace}) {
  LoggingUtil.warning(message, error: error, stackTrace: stackTrace);
}

void logError(Object? message, {Object? error, StackTrace? stackTrace}) {
  LoggingUtil.error(message, error: error, stackTrace: stackTrace);
}
