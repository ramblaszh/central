import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../models/central_client.dart';
import '../models/connection_api_key.dart';
import '../models/rest_api_key.dart';
import '../services/central_server_manager.dart';
import 'remote_tpv_screen.dart';
import 'remote_tpv_user_admin_screen.dart';
import '../widgets/key_permission_dialog.dart';

/// Admin dashboard screen for managing Central server clients.
class AdminScreen extends StatefulWidget {
  final CentralServerManager serverManager;

  const AdminScreen({super.key, required this.serverManager});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  List<CentralClient> _clients = [];
  Map<String, int> _connectionKeyCounts = {};
  Map<String, int> _restApiKeyCounts = {};
  Map<String, ClientMigrationStatus> _migrationStatuses = {};
  bool _isLoading = true;
  String? _error;
  Timer? _connectionTimer;

  @override
  void initState() {
    super.initState();
    _loadClients();
    _connectionTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _refreshConnectionCounts(),
    );
  }

  @override
  void dispose() {
    _connectionTimer?.cancel();
    super.dispose();
  }

  void _refreshConnectionCounts() {
    if (!mounted || _clients.isEmpty) return;
    setState(() {});
  }

  Future<void> _showApiKeyQrDialog(
    BuildContext context, {
    required String title,
    required String apiKey,
  }) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: QrImageView(
                    data: apiKey,
                    version: QrVersions.auto,
                    size: 220,
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SelectableText(
                apiKey,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: apiKey));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('API key copied')),
              );
            },
            child: const Text('Copy key'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _loadClients() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final clients = await widget.serverManager.getClients();
      final counts = <String, int>{};
      final restCounts = <String, int>{};
      for (final c in clients) {
        final keys = await widget.serverManager.getConnectionApiKeys(c.clientId);
        counts[c.clientId] = keys.where((k) => k.isActive).length;
        final restKeys = await widget.serverManager.getRestApiKeysForClient(c.clientId);
        restCounts[c.clientId] = restKeys.where((k) => k.isActive).length;
      }
      final migrationStatuses = await widget.serverManager.getMigrationStatusSummaries(
        clientIds: clients.map((client) => client.clientId).toList(growable: false),
      );
      if (!mounted) return;
      setState(() {
        _clients = clients;
        _connectionKeyCounts = counts;
        _restApiKeyCounts = restCounts;
        _migrationStatuses = migrationStatuses;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Central Server – Dashboard'),
        backgroundColor: Colors.blueGrey.shade800,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.point_of_sale),
            tooltip: 'Remote TPV',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => RemoteTpvScreen(
                    serverManager: widget.serverManager,
                  ),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _loadClients,
          ),
        ],
      ),
      body: Stack(
        children: [
          _buildBody(),
          Positioned(
            left: 12,
            bottom: 8,
            child: FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (context, snapshot) {
                final version = snapshot.hasData
                    ? 'v${snapshot.data!.version}+${snapshot.data!.buildNumber}'
                    : '';
                return Text(
                  version,
                  style: TextStyle(color: Colors.grey.shade400, fontSize: 11),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddClientDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Add Client'),
        backgroundColor: Colors.blueGrey.shade700,
        foregroundColor: Colors.white,
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 64, color: Colors.red.shade300),
            const SizedBox(height: 16),
            Text('Error: $_error',
                style: TextStyle(color: Colors.red.shade300)),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadClients,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    if (_clients.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.dns_outlined, size: 80, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'No clients registered',
              style: TextStyle(
                fontSize: 20,
                color: Colors.grey.shade500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Click "Add Client" to register a new TPV client.',
              style: TextStyle(color: Colors.grey.shade500),
            ),
          ],
        ),
      );
    }
    return _buildClientList();
  }

  Widget _buildClientList() {
    final statuses = widget.serverManager.getSyncServerStatuses();

    return Column(
      children: [
        // Remote Support Relay status banner
        _buildRelayStatusBanner(),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _clients.length,
            itemBuilder: (context, index) {
        final client = _clients[index];
        final isServerRunning = statuses[client.clientId] ?? false;
        final connectedDevices =
            widget.serverManager.getConnectedDeviceCount(client.clientId);
        final migrationStatus = _migrationStatuses[client.clientId];

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 2,
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: _buildStatusIcon(client, isServerRunning),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    client.displayName ?? client.clientId,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                if (connectedDevices > 0)
                  Chip(
                    label: Text('$connectedDevices connected'),
                    backgroundColor: Colors.green.shade100,
                    labelStyle: TextStyle(
                      color: Colors.green.shade800,
                      fontSize: 12,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                Builder(builder: (_) {
                  final keyCount = _connectionKeyCounts[client.clientId] ?? 0;
                  return Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Chip(
                      avatar: Icon(Icons.sync_lock, size: 14,
                          color: keyCount > 0 ? Colors.deepPurple.shade700 : Colors.grey.shade600),
                      label: Text('$keyCount sync key${keyCount == 1 ? '' : 's'}'),
                      backgroundColor: keyCount > 0
                          ? Colors.deepPurple.shade50
                          : Colors.grey.shade100,
                      labelStyle: TextStyle(
                        color: keyCount > 0 ? Colors.deepPurple.shade700 : Colors.grey.shade600,
                        fontSize: 12,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  );
                }),
                Builder(builder: (_) {
                  final restCount = _restApiKeyCounts[client.clientId] ?? 0;
                  return Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Chip(
                      avatar: Icon(Icons.vpn_key, size: 14,
                          color: restCount > 0 ? Colors.blueGrey.shade700 : Colors.grey.shade600),
                      label: Text('$restCount REST key${restCount == 1 ? '' : 's'}'),
                      backgroundColor: restCount > 0
                          ? Colors.blueGrey.shade50
                          : Colors.grey.shade100,
                      labelStyle: TextStyle(
                        color: restCount > 0 ? Colors.blueGrey.shade700 : Colors.grey.shade600,
                        fontSize: 12,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  );
                }),
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: _buildMigrationChip(migrationStatus),
                ),
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Row(
                  children: [
                    _infoChip(Icons.badge, 'ID: ${client.clientId}'),
                    const SizedBox(width: 8),
                    _infoChip(Icons.lan, 'Port: ${client.port}'),
                    const SizedBox(width: 8),
                    _infoChip(Icons.storage, 'DB: ${client.databaseName}'),
                  ],
                ),
                const SizedBox(height: 4),
                if (client.lastConnectedAt != null)
                  Text(
                    'Last connected: ${_formatDateTime(client.lastConnectedAt!)}',
                    style: TextStyle(
                        color: Colors.grey.shade600, fontSize: 12),
                  ),
                if (client.lastSyncAt != null)
                  Text(
                    'Last sync: ${_formatDateTime(client.lastSyncAt!)}',
                    style: TextStyle(
                        color: Colors.grey.shade600, fontSize: 12),
                  ),
                if (migrationStatus != null && migrationStatus.hasCachedMigrations)
                  Text(
                    'Cached migrations: v${migrationStatus.latestVersion} · '
                    '${migrationStatus.migrationCount} item(s)'
                    '${migrationStatus.updatedAt != null ? ' · updated ${_formatDateTime(migrationStatus.updatedAt!)}' : ''}',
                    style: TextStyle(
                      color: Colors.teal.shade700,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
            trailing: PopupMenuButton<String>(
              onSelected: (value) =>
                  _handleClientAction(value, client),
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                    leading: Icon(Icons.edit),
                    title: Text('Edit'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                PopupMenuItem(
                  value: client.isActive ? 'deactivate' : 'activate',
                  child: ListTile(
                    leading: Icon(client.isActive
                        ? Icons.pause_circle
                        : Icons.play_circle),
                    title: Text(client.isActive ? 'Deactivate' : 'Activate'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem(
                  value: 'remote_tpv_users',
                  child: ListTile(
                    leading: Icon(Icons.manage_accounts_outlined),
                    title: Text('Remote TPV users'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    leading: Icon(Icons.delete, color: Colors.red),
                    title: Text('Delete',
                        style: TextStyle(color: Colors.red)),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
        ), // Expanded
      ], // Column children
    ); // Column
  }

  Widget _buildRelayStatusBanner() {
    final isRunning = widget.serverManager.isRelayRunning;
    final port = widget.serverManager.relayPort;
    final active = widget.serverManager.relayActiveSessions;
    final waiting = widget.serverManager.relayWaitingSessions;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: isRunning ? Colors.green.shade50 : Colors.orange.shade50,
      child: Row(
        children: [
          Icon(
            isRunning ? Icons.cast_connected : Icons.cast,
            size: 18,
            color: isRunning ? Colors.green.shade700 : Colors.orange.shade700,
          ),
          const SizedBox(width: 8),
          Text(
            isRunning
                ? 'Remote Support Relay: port $port'
                : 'Remote Support Relay: not running',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: isRunning ? Colors.green.shade800 : Colors.orange.shade800,
            ),
          ),
          if (isRunning) ...[
            const SizedBox(width: 16),
            Text(
              '$active active, $waiting waiting',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusIcon(CentralClient client, bool isServerRunning) {
    Color color;
    IconData icon;
    String tooltip;

    if (!client.isActive) {
      color = Colors.grey;
      icon = Icons.stop_circle;
      tooltip = 'Inactive';
    } else if (isServerRunning) {
      color = Colors.green;
      icon = Icons.check_circle;
      tooltip = 'Running';
    } else {
      color = Colors.orange;
      icon = Icons.warning_amber_rounded;
      tooltip = 'Active but not running';
    }

    return Tooltip(
      message: tooltip,
      child: Icon(icon, color: color, size: 36),
    );
  }

  Widget _infoChip(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.grey.shade600),
        const SizedBox(width: 2),
        Text(
          text,
          style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildMigrationChip(ClientMigrationStatus? status) {
    final hasCached = status?.hasCachedMigrations ?? false;
    final backgroundColor = hasCached ? Colors.teal.shade50 : Colors.orange.shade50;
    final foregroundColor = hasCached ? Colors.teal.shade700 : Colors.orange.shade800;
    final label = hasCached
        ? 'Mig v${status!.latestVersion} (${status.migrationCount})'
        : 'No migrations';

    return Chip(
      avatar: Icon(
        hasCached ? Icons.schema : Icons.warning_amber_rounded,
        size: 14,
        color: foregroundColor,
      ),
      label: Text(label),
      backgroundColor: backgroundColor,
      labelStyle: TextStyle(
        color: foregroundColor,
        fontSize: 12,
      ),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _buildMigrationStatusCard(ClientMigrationStatus? status) {
    final cachedStatus = status?.hasCachedMigrations == true ? status! : null;
    final hasCached = cachedStatus != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: hasCached ? Colors.teal.shade50 : Colors.orange.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: hasCached ? Colors.teal.shade100 : Colors.orange.shade100,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                hasCached ? Icons.schema : Icons.warning_amber_rounded,
                size: 18,
                color: hasCached ? Colors.teal.shade700 : Colors.orange.shade800,
              ),
              const SizedBox(width: 8),
              Text(
                'Migration Cache',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: hasCached ? Colors.teal.shade900 : Colors.orange.shade900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            hasCached
                ? 'Latest cached version: v${cachedStatus.latestVersion} (${cachedStatus.migrationCount} item(s))'
                : 'No cached migration catalog received yet for this client.',
            style: TextStyle(
              color: hasCached ? Colors.teal.shade900 : Colors.orange.shade900,
            ),
          ),
          if (cachedStatus != null && cachedStatus.latestDescription.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Latest description: ${cachedStatus.latestDescription}',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
            ),
          ],
          if (cachedStatus?.updatedAt != null) ...[
            const SizedBox(height: 4),
            Text(
              'Last updated: ${_formatDateTime(cachedStatus!.updatedAt!)}',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  String _formatDateTime(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/'
        '${dt.month.toString().padLeft(2, '0')}/'
        '${dt.year} '
        '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }

  // ─── Actions ──────────────────────────────────────────────────────

  Future<void> _handleClientAction(String action, CentralClient client) async {
    switch (action) {
      case 'edit':
        await _showEditClientDialog(context, client);
        break;
      case 'activate':
        client.isActive = true;
        await widget.serverManager.updateClient(client);
        await _loadClients();
        break;
      case 'deactivate':
        client.isActive = false;
        await widget.serverManager.updateClient(client);
        await _loadClients();
        break;
      case 'remote_tpv_users':
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => RemoteTpvUserAdminScreen(
              serverManager: widget.serverManager,
              client: client,
            ),
          ),
        );
        break;
      case 'delete':
        await _confirmDelete(client);
        break;
    }
  }

  Future<void> _showAddClientDialog(BuildContext context) async {
    final clientIdCtrl = TextEditingController();
    final portCtrl = TextEditingController();
    final displayNameCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Register New Client'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: clientIdCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Client ID *',
                    hintText: 'e.g. tienda-madrid-01',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.badge),
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Client ID is required'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: portCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Port *',
                    hintText: 'e.g. 5100',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.lan),
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Port is required';
                    final port = int.tryParse(v);
                    if (port == null || port < 1024 || port > 65535) {
                      return 'Port must be between 1024 and 65535';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: displayNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Display Name',
                    hintText: 'e.g. Tienda Madrid Centro',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.label),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Notes',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.notes),
                  ),
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(ctx, true);
              }
            },
            icon: const Icon(Icons.add),
            label: const Text('Register'),
          ),
        ],
      ),
    );

    if (result == true) {
      try {
        final newClient = await widget.serverManager.registerClient(
          clientId: clientIdCtrl.text.trim(),
          port: int.parse(portCtrl.text),
          displayName: displayNameCtrl.text.trim().isEmpty
              ? null
              : displayNameCtrl.text.trim(),
          notes:
              notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
        );

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Client "${newClient.clientId}" registered. Add API keys via Edit dialog.'),
            duration: const Duration(seconds: 5),
          ),
        );
        await _loadClients();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _showEditClientDialog(
      BuildContext context, CentralClient client) async {
    final displayNameCtrl =
        TextEditingController(text: client.displayName ?? '');
    final notesCtrl = TextEditingController(text: client.notes ?? '');
    final formKey = GlobalKey<FormState>();
    bool articlesManagedByCentral = client.articlesManagedByCentral;
    final migrationStatus = _migrationStatuses[client.clientId];

    // Load REST API keys for this client
    List<RestApiKey> clientApiKeys = [];
    bool apiKeysLoading = true;

    // Load connection API keys for this client
    List<ConnectionApiKey> connectionKeys = [];
    bool connectionKeyLoading = true;

    Future<List<RestApiKey>> loadClientApiKeys() async {
      return widget.serverManager.getRestApiKeysForClient(client.clientId);
    }

    Future<List<ConnectionApiKey>> loadConnectionKeys() async {
      return widget.serverManager.getConnectionApiKeys(client.clientId);
    }

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          // Load keys on first build
          if (apiKeysLoading) {
            loadClientApiKeys().then((keys) {
              setDialogState(() {
                clientApiKeys = keys;
                apiKeysLoading = false;
              });
            }).catchError((_) {
              setDialogState(() => apiKeysLoading = false);
            });
          }
          if (connectionKeyLoading) {
            loadConnectionKeys().then((keys) {
              setDialogState(() {
                connectionKeys = keys;
                connectionKeyLoading = false;
              });
            }).catchError((_) {
              setDialogState(() => connectionKeyLoading = false);
            });
          }

          return AlertDialog(
            title: Text('Edit Client: ${client.clientId}'),
            content: SizedBox(
              width: 720,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Client info fields ──
                      TextFormField(
                        initialValue: client.clientId,
                        decoration: const InputDecoration(
                          labelText: 'Client ID',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.badge),
                        ),
                        readOnly: true,
                        enabled: false,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        initialValue: client.port.toString(),
                        decoration: const InputDecoration(
                          labelText: 'Port',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.lan),
                        ),
                        readOnly: true,
                        enabled: false,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: displayNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Display Name',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.label),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: notesCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Notes',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.notes),
                        ),
                        maxLines: 2,
                      ),
                      const SizedBox(height: 16),
                      CheckboxListTile(
                        title:
                            const Text('Artículos gestionados por central'),
                        subtitle: const Text(
                          'Si está activado, los TPV y Servidores Tienda conectados no podrán crear, editar ni eliminar artículos.',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: articlesManagedByCentral,
                        onChanged: (v) {
                          setDialogState(() {
                            articlesManagedByCentral = v ?? false;
                          });
                        },
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                      ),
                      const SizedBox(height: 8),
                      _buildMigrationStatusCard(migrationStatus),

                      // ── Connection API Key section ──
                      const Divider(height: 32),
                      Row(
                        children: [
                          const Icon(Icons.sync_lock,
                              size: 20, color: Colors.deepPurple),
                          const SizedBox(width: 8),
                          Text(
                            'Connection API Keys',
                            style: Theme.of(ctx).textTheme.titleMedium,
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () async {
                              final termIdCtrl = TextEditingController();
                              final storeIdCtrl = TextEditingController();
                              String keyType = 'servidor_tienda';
                              final created = await showDialog<bool>(
                                context: ctx,
                                builder: (dCtx) {
                                  return StatefulBuilder(
                                    builder: (dCtx, setInnerState) => AlertDialog(
                                      title: const Text('Create Connection Key'),
                                      content: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          DropdownButtonFormField<String>(
                                            value: keyType,
                                            decoration: const InputDecoration(
                                              labelText: 'Tipo de clave *',
                                              border: OutlineInputBorder(),
                                              prefixIcon: Icon(Icons.category),
                                            ),
                                            items: const [
                                              DropdownMenuItem(
                                                value: 'servidor_tienda',
                                                child: Text('Servidor tienda'),
                                              ),
                                              DropdownMenuItem(
                                                value: 'aplicacion_control',
                                                child: Text('Aplicación control'),
                                              ),
                                            ],
                                            onChanged: (v) {
                                              if (v != null) {
                                                setInnerState(() => keyType = v);
                                              }
                                            },
                                          ),
                                          const SizedBox(height: 12),
                                          TextFormField(
                                            controller: termIdCtrl,
                                            decoration: const InputDecoration(
                                              labelText: 'TERMId *',
                                              hintText: 'e.g. TERM01',
                                              border: OutlineInputBorder(),
                                              prefixIcon: Icon(Icons.perm_identity),
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          TextFormField(
                                            controller: storeIdCtrl,
                                            decoration: const InputDecoration(
                                              labelText: 'STOREId',
                                              hintText: 'e.g. STORE01',
                                              border: OutlineInputBorder(),
                                              prefixIcon: Icon(Icons.store),
                                            ),
                                          ),
                                        ],
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(dCtx, false),
                                          child: const Text('Cancel'),
                                        ),
                                        FilledButton.icon(
                                          onPressed: () {
                                            if (termIdCtrl.text.trim().isEmpty) {
                                              ScaffoldMessenger.of(dCtx).showSnackBar(
                                                const SnackBar(content: Text('TERMId is required')),
                                              );
                                              return;
                                            }
                                            Navigator.pop(dCtx, true);
                                          },
                                          icon: const Icon(Icons.add),
                                          label: const Text('Create'),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              );
                              if (created == true) {
                                try {
                                  final newKey = await widget.serverManager
                                      .createConnectionApiKey(
                                    clientId: client.clientId,
                                    keyType: keyType,
                                    termId: termIdCtrl.text.trim(),
                                    storeId: storeIdCtrl.text.trim(),
                                  );
                                  final keys = await loadConnectionKeys();
                                  setDialogState(() {
                                    connectionKeys = keys;
                                  });
                                  if (ctx.mounted) {
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(
                                        content: Text('Connection key created: ${newKey.apiKey}'),
                                        duration: const Duration(seconds: 8),
                                        action: SnackBarAction(
                                          label: 'Copy',
                                          onPressed: () => Clipboard.setData(
                                              ClipboardData(text: newKey.apiKey)),
                                        ),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  if (ctx.mounted) {
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(
                                        content: Text('Error: $e'),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                  }
                                }
                              }
                            },
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Add Sync Key'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Keys for TPV sync authentication only. They are not valid for REST API or Swagger. Only one key per TERMId + STOREId combination.',
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                      if (connectionKeyLoading)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: CircularProgressIndicator(),
                          ),
                        )
                      else if (connectionKeys.isEmpty)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              'No connection keys for this client.',
                              style: TextStyle(
                                  color: Colors.grey.shade500, fontSize: 13),
                            ),
                          ),
                        )
                      else
                        ...connectionKeys.map((connKey) {
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: Icon(
                                connKey.isActive
                                    ? Icons.sync_lock
                                    : Icons.lock_open,
                                color: connKey.isActive
                                    ? Colors.deepPurple
                                    : Colors.grey,
                              ),
                              title: Text(
                                connKey.keyTypeLabel,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SelectableText(
                                    connKey.apiKey,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 11,
                                      color: Colors.blueGrey.shade800,
                                    ),
                                  ),
                                  Text(
                                    'TERM: ${connKey.termId}'
                                    '${connKey.storeId.isNotEmpty ? ' · STORE: ${connKey.storeId}' : ''}'
                                    '${connKey.isActive ? '' : ' · DISABLED'}',
                                    style: TextStyle(
                                        color: Colors.grey.shade600,
                                        fontSize: 11),
                                  ),
                                ],
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.copy, size: 18),
                                    tooltip: 'Copy key',
                                    onPressed: () {
                                      Clipboard.setData(ClipboardData(
                                          text: connKey.apiKey));
                                      ScaffoldMessenger.of(ctx).showSnackBar(
                                        const SnackBar(
                                            content:
                                                Text('Connection key copied')),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.qr_code, size: 18),
                                    tooltip: 'Generar QR',
                                    onPressed: () => _showApiKeyQrDialog(
                                      ctx,
                                      title: 'Connection Key QR',
                                      apiKey: connKey.apiKey,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete,
                                        size: 18, color: Colors.red),
                                    tooltip: 'Delete key',
                                    onPressed: () async {
                                      final confirmed =
                                          await showDialog<bool>(
                                        context: ctx,
                                        builder: (dCtx) => AlertDialog(
                                          title: const Text(
                                              'Delete Connection Key?'),
                                          content: const Text(
                                            'TPV devices will no longer '
                                            'be able to connect for sync. Continue?',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(dCtx, false),
                                              child: const Text('Cancel'),
                                            ),
                                            FilledButton(
                                              style: FilledButton.styleFrom(
                                                  backgroundColor:
                                                      Colors.red),
                                              onPressed: () =>
                                                  Navigator.pop(dCtx, true),
                                              child: const Text('Delete'),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (confirmed == true &&
                                          connKey.id != null) {
                                        await widget.serverManager
                                            .deleteConnectionApiKey(
                                                connKey.id!);
                                        final keys = await loadConnectionKeys();
                                        setDialogState(() {
                                          connectionKeys = keys;
                                        });
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),

                      // ── REST API Keys section ──
                      const Divider(height: 32),
                      Row(
                        children: [
                          const Icon(Icons.vpn_key,
                              size: 20, color: Colors.blueGrey),
                          const SizedBox(width: 8),
                          Text(
                            'REST API Keys',
                            style: Theme.of(ctx).textTheme.titleMedium,
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () async {
                              final descCtrl = TextEditingController();
                              final permissions = <String, Set<String>>{};
                              final created = await showDialog<bool>(
                                context: ctx,
                                builder: (_) => KeyPermissionDialog(
                                  title: 'Create REST API Key',
                                  descriptionController: descCtrl,
                                  permissions: permissions,
                                  confirmLabel: 'Create',
                                ),
                              );
                              if (created == true) {
                                try {
                                  final newKey = await widget.serverManager
                                      .createRestApiKey(
                                    clientId: client.clientId,
                                    description: descCtrl.text.trim(),
                                    permissions: permissions,
                                  );
                                  final keys = await loadClientApiKeys();
                                  setDialogState(() {
                                    clientApiKeys = keys;
                                  });
                                  if (ctx.mounted) {
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                            'API key created: ${newKey.key}'),
                                        duration:
                                            const Duration(seconds: 8),
                                        action: SnackBarAction(
                                          label: 'Copy',
                                          onPressed: () =>
                                              Clipboard.setData(
                                                  ClipboardData(
                                                      text: newKey.key)),
                                        ),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  if (ctx.mounted) {
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(
                                        content: Text('Error: $e'),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                  }
                                }
                              }
                            },
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Add API Key'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (apiKeysLoading)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: CircularProgressIndicator(),
                          ),
                        )
                      else if (clientApiKeys.isEmpty)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              'No REST API keys for this client.',
                              style: TextStyle(
                                  color: Colors.grey.shade500,
                                  fontSize: 13),
                            ),
                          ),
                        )
                      else
                        ...clientApiKeys.map((apiKeyItem) {
                          final permCount = apiKeyItem.permissions.values
                              .fold<int>(0, (sum, s) => sum + s.length);
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: Icon(
                                apiKeyItem.isActive
                                    ? Icons.vpn_key
                                    : Icons.vpn_key_off,
                                color: apiKeyItem.isActive
                                    ? Colors.green
                                    : Colors.grey,
                              ),
                              title: Text(
                                apiKeyItem.description.isNotEmpty
                                    ? apiKeyItem.description
                                    : '(no description)',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13),
                              ),
                              subtitle: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  SelectableText(
                                    apiKeyItem.key,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 11,
                                      color: Colors.blueGrey.shade800,
                                    ),
                                  ),
                                  Text(
                                    '$permCount perm(s) · '
                                    '${apiKeyItem.permissions.length} resource(s)'
                                    '${apiKeyItem.isActive ? '' : ' · DISABLED'}',
                                    style: TextStyle(
                                        color: Colors.grey.shade600,
                                        fontSize: 11),
                                  ),
                                ],
                              ),
                              trailing: PopupMenuButton<String>(
                                onSelected: (action) async {
                                  switch (action) {
                                    case 'edit':
                                      final descCtrl =
                                          TextEditingController(
                                              text: apiKeyItem
                                                  .description);
                                      final perms =
                                          <String, Set<String>>{};
                                      for (final e
                                          in apiKeyItem
                                              .permissions.entries) {
                                        perms[e.key] = {...e.value};
                                      }
                                      final edited =
                                          await showDialog<bool>(
                                        context: ctx,
                                        builder: (_) =>
                                            KeyPermissionDialog(
                                          title:
                                              'Edit API Key Permissions',
                                          descriptionController:
                                              descCtrl,
                                          permissions: perms,
                                          confirmLabel: 'Save',
                                          apiKey: apiKeyItem.key,
                                        ),
                                      );
                                      if (edited == true) {
                                        apiKeyItem.description =
                                            descCtrl.text.trim();
                                        apiKeyItem.permissions = perms;
                                        await widget.serverManager
                                            .updateRestApiKey(
                                                apiKeyItem);
                                        final keys =
                                            await loadClientApiKeys();
                                        setDialogState(() {
                                          clientApiKeys = keys;
                                        });
                                      }
                                      break;
                                    case 'copy':
                                      await Clipboard.setData(
                                          ClipboardData(
                                              text: apiKeyItem.key));
                                      if (ctx.mounted) {
                                        ScaffoldMessenger.of(ctx)
                                            .showSnackBar(
                                          const SnackBar(
                                              content: Text(
                                                  'API key copied')),
                                        );
                                      }
                                      break;
                                    case 'qr':
                                      await _showApiKeyQrDialog(
                                        ctx,
                                        title: 'REST API Key QR',
                                        apiKey: apiKeyItem.key,
                                      );
                                      break;
                                    case 'enable':
                                      apiKeyItem.isActive = true;
                                      await widget.serverManager
                                          .updateRestApiKey(apiKeyItem);
                                      final keys =
                                          await loadClientApiKeys();
                                      setDialogState(() {
                                        clientApiKeys = keys;
                                      });
                                      break;
                                    case 'disable':
                                      apiKeyItem.isActive = false;
                                      await widget.serverManager
                                          .updateRestApiKey(apiKeyItem);
                                      final keys =
                                          await loadClientApiKeys();
                                      setDialogState(() {
                                        clientApiKeys = keys;
                                      });
                                      break;
                                    case 'delete':
                                      final confirmed =
                                          await showDialog<bool>(
                                        context: ctx,
                                        builder: (dCtx) => AlertDialog(
                                          title: const Text(
                                              'Delete API Key?'),
                                          content: Text(
                                            'Delete "${apiKeyItem.description.isNotEmpty ? apiKeyItem.description : apiKeyItem.key}"?\n\n'
                                            'Any system using this key will lose access immediately.',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(
                                                      dCtx, false),
                                              child:
                                                  const Text('Cancel'),
                                            ),
                                            FilledButton(
                                              style:
                                                  FilledButton.styleFrom(
                                                      backgroundColor:
                                                          Colors.red),
                                              onPressed: () =>
                                                  Navigator.pop(
                                                      dCtx, true),
                                              child:
                                                  const Text('Delete'),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (confirmed == true &&
                                          apiKeyItem.id != null) {
                                        await widget.serverManager
                                            .deleteRestApiKey(
                                                apiKeyItem.id!);
                                        final keys =
                                            await loadClientApiKeys();
                                        setDialogState(() {
                                          clientApiKeys = keys;
                                        });
                                      }
                                      break;
                                  }
                                },
                                itemBuilder: (_) => [
                                  const PopupMenuItem(
                                    value: 'edit',
                                    child: ListTile(
                                      leading: Icon(Icons.edit),
                                      title:
                                          Text('Edit Permissions'),
                                      dense: true,
                                      contentPadding:
                                          EdgeInsets.zero,
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'copy',
                                    child: ListTile(
                                      leading: Icon(Icons.copy),
                                      title: Text('Copy Key'),
                                      dense: true,
                                      contentPadding:
                                          EdgeInsets.zero,
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'qr',
                                    child: ListTile(
                                      leading: Icon(Icons.qr_code),
                                      title: Text('Generar QR'),
                                      dense: true,
                                      contentPadding:
                                          EdgeInsets.zero,
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: apiKeyItem.isActive
                                        ? 'disable'
                                        : 'enable',
                                    child: ListTile(
                                      leading: Icon(
                                          apiKeyItem.isActive
                                              ? Icons.toggle_off
                                              : Icons.toggle_on),
                                      title: Text(
                                          apiKeyItem.isActive
                                              ? 'Disable'
                                              : 'Enable'),
                                      dense: true,
                                      contentPadding:
                                          EdgeInsets.zero,
                                    ),
                                  ),
                                  const PopupMenuDivider(),
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: ListTile(
                                      leading: Icon(Icons.delete,
                                          color: Colors.red),
                                      title: Text('Delete',
                                          style: TextStyle(
                                              color: Colors.red)),
                                      dense: true,
                                      contentPadding:
                                          EdgeInsets.zero,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );

    if (result == true) {
      try {
        final previousArticlesManaged = client.articlesManagedByCentral;
        client.displayName = displayNameCtrl.text.trim().isEmpty
            ? null
            : displayNameCtrl.text.trim();
        client.notes =
            notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim();
        client.articlesManagedByCentral = articlesManagedByCentral;
        await widget.serverManager.updateClient(client);

        // If the flag changed, broadcast to connected devices
        if (previousArticlesManaged != articlesManagedByCentral) {
          widget.serverManager.broadcastConfigToClient(
            client.clientId,
            'articles_managed_by_central',
            {'articlesManagedByCentral': articlesManagedByCentral},
          );
        }

        await _loadClients();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }



  Future<void> _confirmDelete(CentralClient client) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Client?'),
        content: Text(
          'This will permanently delete client "${client.clientId}" '
          'and stop its sync server.\n\n'
          'The client database "${client.databaseName}" will NOT be deleted.\n\n'
          'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && client.id != null) {
      try {
        await widget.serverManager.deleteClient(client.id!);
        await _loadClients();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}
