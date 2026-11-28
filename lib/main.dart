import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';

import 'data/mssql_provider.dart';
import 'repositories/client_repository.dart';
import 'repositories/connection_api_key_repository.dart';
import 'repositories/rest_api_key_repository.dart';
import 'screens/admin_screen.dart';
import 'services/central_server_manager.dart';
import 'services/database_manager.dart';
import 'services/remote_tpv_auth_service.dart';
import 'utils/logging_util.dart';

/// Central Server – Entry point
///
/// This app manages multiple TPV clients, creating a separate database and
/// WebSocket sync server for each registered client.
///
/// Configuration is read from CentralConfiguration.ini alongside the
/// executable (or project root in debug mode).

Future<void> main() async {
  await runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      await LoggingUtil.initialize();

      FlutterError.onError = (details) {
        FlutterError.presentError(details);
        logError(
          'Flutter framework error',
          error: details.exception,
          stackTrace: details.stack,
        );
      };

      PlatformDispatcher.instance.onError = (error, stackTrace) {
        logError(
          'Unhandled platform error',
          error: error,
          stackTrace: stackTrace,
        );
        return true;
      };

      runApp(const CentralApp());
    },
    (error, stackTrace) {
      logError(
        'Unhandled zone error',
        error: error,
        stackTrace: stackTrace,
      );
    },
    zoneSpecification: ZoneSpecification(
      print: (self, parent, zone, line) {
        logInfo(line);
      },
    ),
  );
}

class CentralApp extends StatelessWidget {
  const CentralApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Central Server',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.blueGrey,
        brightness: Brightness.light,
        useMaterial3: true,
      ),
      home: const CentralBootstrap(),
    );
  }
}

/// Bootstrap widget that initialises the database connection and shows the
/// admin screen once ready.
class CentralBootstrap extends StatefulWidget {
  const CentralBootstrap({super.key});

  @override
  State<CentralBootstrap> createState() => _CentralBootstrapState();
}

class _CentralBootstrapState extends State<CentralBootstrap> {
  bool _isLoading = true;
  String? _error;
  CentralServerManager? _serverManager;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  /// Fallback connection strings tried in order when CONNECTION_STRING is not
  /// configured or fails to connect.
  static const _fallbackConnectionStrings = [
    "Integrated Security=SSPI;Pooling=false;Data Source=.\\sqlexpress;Initial Catalog=madisatpv-central;TrustServerCertificate=True",
    "Integrated Security=SSPI;Pooling=false;Data Source=localhost;Initial Catalog=madisatpv-central;TrustServerCertificate=True",
    "Integrated Security=SSPI;Pooling=false;Data Source=localhost;Initial Catalog=madisatpv-central;User Id=root;Password=mymadisa;TrustServerCertificate=True",
  ];

  Future<void> _initialize() async {
    try {
      final config = _readConfiguration();
      var connectionString = config['CONNECTION_STRING'] ?? '';

      MsSqlProvider? centralDb;

      if (connectionString.isNotEmpty) {
        // Try the configured connection string first
        try{
          await _ensureDatabaseExists(connectionString);
          centralDb = MsSqlProvider(connectionString);
          await centralDb.init();
          print('[Central] Connected using configured CONNECTION_STRING.');
        } catch (e) {
          print('[Central] Configured CONNECTION_STRING failed: $e');
          centralDb = null;
        }
      }

      // If no configured connection or it failed, try fallbacks in order
      if (centralDb == null) {
        for (final fallback in _fallbackConnectionStrings) {
          try {
            await _ensureDatabaseExists(fallback);
            centralDb = MsSqlProvider(fallback);
            await centralDb.init();
            connectionString = fallback;
            print('[Central] Connected using fallback: $fallback');
            break;
          } catch (e) {
            print('[Central] Fallback connection failed ($fallback): $e');
            centralDb = null;
          }
        }
      }

      if (centralDb == null) {
        throw Exception(
          'Could not connect to SQL Server.\n'
          'Tried configured CONNECTION_STRING and all fallback connections.\n'
          'Set CONNECTION_STRING in CentralConfiguration.ini or ensure SQL Server is running.',
        );
      }

      final clientRepo = ClientRepository(centralDb);
      final restApiKeyRepo = RestApiKeyRepository(centralDb);
      final connectionApiKeyRepo = ConnectionApiKeyRepository(centralDb);
      final remoteTpvAuthService = RemoteTpvAuthService(centralDb);
      final dbManager = DatabaseManager(
        baseConnectionString: connectionString,
        schemaFilePath: config['SCHEMA_FILE_PATH'],
      );

      final serverManager = CentralServerManager(
        centralDb: centralDb,
        clientRepo: clientRepo,
        dbManager: dbManager,
        restApiKeyRepo: restApiKeyRepo,
        connectionApiKeyRepo: connectionApiKeyRepo,
        remoteTpvAuthService: remoteTpvAuthService,
        baseConnectionString: connectionString,
      );

      // Ensure central tables exist
      await serverManager.initialize();
      await remoteTpvAuthService.ensureBootstrapAdmin(
        username: config['REMOTE_TPV_ADMIN_USERNAME'] ?? '',
        password: config['REMOTE_TPV_ADMIN_PASSWORD'] ?? '',
      );

      // Start sync servers for all active clients
      await serverManager.startAllSyncServers();

      if (!mounted) return;
      setState(() {
        _serverManager = serverManager;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  /// Extracts the database name from a connection string and connects to
  /// `master` to create it if it does not already exist.
  Future<void> _ensureDatabaseExists(String connectionString) async {
    final match = RegExp(r'Initial Catalog=([^;]+)', caseSensitive: false)
        .firstMatch(connectionString);
    if (match == null) return;
    final dbName = match.group(1)!;

    final masterConn = connectionString.replaceFirst(
        RegExp(r'Initial Catalog=[^;]+'), 'Initial Catalog=master');
    final masterProvider = MsSqlProvider(masterConn);
    try {
      await masterProvider.init();
      await masterProvider
          .execute("IF DB_ID('$dbName') IS NULL CREATE DATABASE [$dbName];");
      print('[Central] Ensured database exists: $dbName');
    } finally {
      await masterProvider.dispose();
    }
  }

  /// Reads configuration from CentralConfiguration.ini
  Map<String, String> _readConfiguration() {
    final config = <String, String>{};

    // Search in common locations
    final candidates = [
      File('CentralConfiguration.ini'),
      File('${Platform.resolvedExecutable.replaceAll(RegExp(r'[/\\][^/\\]+$'), '')}/CentralConfiguration.ini'),
    ];

    File? iniFile;
    for (final f in candidates) {
      if (f.existsSync()) {
        iniFile = f;
        break;
      }
    }

    if (iniFile == null) {
      print('[Central] CentralConfiguration.ini not found, using defaults.');
      // Return defaults for development
      config['CONNECTION_STRING'] =
          'Data Source=.;Initial Catalog=madisatpv-central;Integrated Security=SSPI;TrustServerCertificate=True';
      return config;
    }

    final lines = iniFile.readAsLinesSync();
    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
      final idx = trimmed.indexOf('=');
      if (idx > 0) {
        final key = trimmed.substring(0, idx).trim();
        final value = trimmed.substring(idx + 1).trim();
        config[key] = value;
      }
    }

    return config;
  }

  @override
  void dispose() {
    _serverManager?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Starting Central Server...'),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, size: 64, color: Colors.red.shade300),
                const SizedBox(height: 16),
                const Text(
                  'Failed to start Central Server',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                SelectableText(
                  _error!,
                  style: TextStyle(color: Colors.red.shade300),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () {
                    setState(() {
                      _isLoading = true;
                      _error = null;
                    });
                    _initialize();
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return AdminScreen(serverManager: _serverManager!);
  }
}
