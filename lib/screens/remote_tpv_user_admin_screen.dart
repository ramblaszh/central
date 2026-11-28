import 'package:flutter/material.dart';

import '../models/central_client.dart';
import '../models/remote_tpv_user.dart';
import '../services/central_server_manager.dart';

class RemoteTpvUserAdminScreen extends StatefulWidget {
  final CentralServerManager serverManager;
  final CentralClient client;

  const RemoteTpvUserAdminScreen({
    super.key,
    required this.serverManager,
    required this.client,
  });

  @override
  State<RemoteTpvUserAdminScreen> createState() =>
      _RemoteTpvUserAdminScreenState();
}

class _RemoteTpvUserAdminScreenState extends State<RemoteTpvUserAdminScreen> {
  List<RemoteTpvUser> _users = const <RemoteTpvUser>[];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final users = await widget.serverManager.getRemoteTpvUsers(
        widget.client.clientId,
      );
      if (!mounted) return;
      setState(() {
        _users = users;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _openUserDialog([RemoteTpvUser? user]) async {
    final result = await showDialog<_RemoteTpvUserFormData>(
      context: context,
      builder: (_) => _RemoteTpvUserDialog(
        client: widget.client,
        user: user,
      ),
    );
    if (result == null || !mounted) return;

    try {
      if (user == null) {
        await widget.serverManager.createRemoteTpvUser(
          username: result.username,
          displayName: result.displayName,
          password: result.password!,
          clientId: widget.client.clientId,
          storeIds: result.storeIds,
          permissions: result.permissions,
          isActive: result.isActive,
        );
      } else {
        await widget.serverManager.updateRemoteTpvUser(
          userId: user.userId,
          username: result.username,
          displayName: result.displayName,
          password: result.password,
          clientId: widget.client.clientId,
          storeIds: result.storeIds,
          permissions: result.permissions,
          isActive: result.isActive,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(user == null ? 'User created.' : 'User updated.'),
        ),
      );
      await _loadUsers();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final clientName = widget.client.displayName?.trim().isNotEmpty == true
        ? widget.client.displayName!.trim()
        : widget.client.clientId;
    return Scaffold(
      appBar: AppBar(
        title: Text('Remote TPV users · $clientName'),
        actions: [
          IconButton(
            onPressed: _loading ? null : _loadUsers,
            tooltip: 'Refresh users',
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            onPressed: () => _openUserDialog(),
            tooltip: 'Create user',
            icon: const Icon(Icons.person_add_alt_1),
          ),
        ],
      ),
      body: _buildBody(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openUserDialog(),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('New user'),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 56,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(_error!),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _loadUsers,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    if (_users.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.manage_accounts_outlined,
              size: 64,
              color: Colors.blueGrey.shade300,
            ),
            const SizedBox(height: 12),
            const Text('No Remote TPV users for this client.'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _openUserDialog(),
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Create the first user'),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadUsers,
      child: ListView.separated(
        padding: const EdgeInsets.all(20),
        itemCount: _users.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) => _buildUserCard(_users[index]),
      ),
    );
  }

  Widget _buildUserCard(RemoteTpvUser user) {
    final statusColor = user.isActive ? Colors.green : Colors.blueGrey;
    final lastLogin = user.lastLoginAt == null
        ? 'Never signed in'
        : 'Last sign-in: ${_formatDateTime(user.lastLoginAt!)}';
    return Card(
      elevation: 1,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: statusColor.withValues(alpha: 0.12),
          foregroundColor: statusColor.shade700,
          child: const Icon(Icons.person_outline),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                user.displayName,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Chip(
              label: Text(user.isActive ? 'Active' : 'Inactive'),
              avatar: Icon(Icons.circle, size: 10, color: statusColor.shade700),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              Text('@${user.username}'),
              Text(
                user.storeIds.isEmpty
                    ? 'No store access in this client'
                    : '${user.storeIds.length} store(s)',
              ),
              Text('${user.permissions.length} permission(s)'),
              Text(lastLogin),
            ],
          ),
        ),
        trailing: IconButton(
          onPressed: () => _openUserDialog(user),
          tooltip: 'Edit user',
          icon: const Icon(Icons.edit_outlined),
        ),
      ),
    );
  }

  String _formatDateTime(DateTime value) {
    final local = value.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}

class _RemoteTpvUserDialog extends StatefulWidget {
  final CentralClient client;
  final RemoteTpvUser? user;

  const _RemoteTpvUserDialog({
    required this.client,
    required this.user,
  });

  @override
  State<_RemoteTpvUserDialog> createState() => _RemoteTpvUserDialogState();
}

class _RemoteTpvUserDialogState extends State<_RemoteTpvUserDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _usernameController;
  late final TextEditingController _displayNameController;
  late final TextEditingController _passwordController;
  late final TextEditingController _storeIdsController;
  late bool _isActive;
  late Set<String> _permissions;

  bool get _isEditing => widget.user != null;

  @override
  void initState() {
    super.initState();
    final user = widget.user;
    _usernameController = TextEditingController(text: user?.username ?? '');
    _displayNameController =
        TextEditingController(text: user?.displayName ?? '');
    _passwordController = TextEditingController();
    _storeIdsController = TextEditingController(
      text: user?.storeIds.join(', ') ??
          (widget.client.storeId?.trim().isNotEmpty == true
              ? widget.client.storeId!.trim()
              : ''),
    );
    _isActive = user?.isActive ?? true;
    _permissions =
        user == null ? <String>{'remote_tpv.access'} : user.permissions.toSet();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _displayNameController.dispose();
    _passwordController.dispose();
    _storeIdsController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final storeIds = _parseStoreIds(_storeIdsController.text);
    Navigator.of(context).pop(
      _RemoteTpvUserFormData(
        username: _usernameController.text.trim(),
        displayName: _displayNameController.text.trim(),
        password:
            _passwordController.text.isEmpty ? null : _passwordController.text,
        storeIds: storeIds,
        permissions: _permissions.toList(growable: false),
        isActive: _isActive,
      ),
    );
  }

  List<String> _parseStoreIds(String value) {
    return value
        .split(RegExp(r'[\s,;]+'))
        .map((storeId) => storeId.trim())
        .where((storeId) => storeId.isNotEmpty)
        .toSet()
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title:
          Text(_isEditing ? 'Edit Remote TPV user' : 'Create Remote TPV user'),
      content: SizedBox(
        width: 650,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _usernameController,
                  autofocus: !_isEditing,
                  decoration: const InputDecoration(
                    labelText: 'Username',
                    prefixIcon: Icon(Icons.person_outline),
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Username is required.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _displayNameController,
                  decoration: const InputDecoration(
                    labelText: 'Display name',
                    prefixIcon: Icon(Icons.badge_outlined),
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Display name is required.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText:
                        _isEditing ? 'New password (optional)' : 'Password',
                    helperText: 'At least 8 characters.',
                    prefixIcon: const Icon(Icons.lock_outline),
                    border: const OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (_isEditing && (value == null || value.isEmpty)) {
                      return null;
                    }
                    if (value == null || value.length < 8) {
                      return 'Password must contain at least 8 characters.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _storeIdsController,
                  decoration: const InputDecoration(
                    labelText: 'Store IDs',
                    helperText:
                        'Separate multiple store IDs with commas or spaces.',
                    prefixIcon: Icon(Icons.store_outlined),
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => _parseStoreIds(value ?? '').isEmpty
                      ? 'At least one store ID is required.'
                      : null,
                ),
                const SizedBox(height: 4),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Account active'),
                  subtitle: const Text('Inactive users cannot sign in.'),
                  value: _isActive,
                  onChanged: (value) => setState(() => _isActive = value),
                ),
                const SizedBox(height: 4),
                Text(
                  'Permissions',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Permissions apply to this user across all assigned clients.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                ..._permissionOptions.map(
                  (option) => CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: _permissions.contains(option.permission),
                    title: Text(option.label),
                    subtitle: Text(option.permission),
                    onChanged: (selected) {
                      setState(() {
                        if (selected == true) {
                          _permissions.add(option.permission);
                        } else {
                          _permissions.remove(option.permission);
                        }
                      });
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _submit,
          icon: Icon(_isEditing ? Icons.save_outlined : Icons.person_add_alt_1),
          label: Text(_isEditing ? 'Save changes' : 'Create user'),
        ),
      ],
    );
  }
}

class _RemoteTpvUserFormData {
  final String username;
  final String displayName;
  final String? password;
  final List<String> storeIds;
  final List<String> permissions;
  final bool isActive;

  const _RemoteTpvUserFormData({
    required this.username,
    required this.displayName,
    required this.password,
    required this.storeIds,
    required this.permissions,
    required this.isActive,
  });
}

class _RemoteTpvPermissionOption {
  final String permission;
  final String label;

  const _RemoteTpvPermissionOption(this.permission, this.label);
}

const _permissionOptions = <_RemoteTpvPermissionOption>[
  _RemoteTpvPermissionOption('remote_tpv.access', 'Remote TPV access'),
  _RemoteTpvPermissionOption('tables.read', 'View tables'),
  _RemoteTpvPermissionOption('orders.read', 'View orders'),
  _RemoteTpvPermissionOption('invoices.read', 'View invoices'),
  _RemoteTpvPermissionOption('reports.read', 'View reports'),
  _RemoteTpvPermissionOption('sales.read', 'View sales'),
  _RemoteTpvPermissionOption('dashboard.read', 'View dashboard'),
  _RemoteTpvPermissionOption('catalog.read', 'View catalog'),
  _RemoteTpvPermissionOption('catalog.write', 'Manage catalog'),
  _RemoteTpvPermissionOption(
    'catalog.articles.read',
    'View articles only',
  ),
  _RemoteTpvPermissionOption(
    'catalog.articles.write',
    'Manage articles only',
  ),
  _RemoteTpvPermissionOption('catalog.menus.read', 'View menus only'),
  _RemoteTpvPermissionOption('catalog.menus.write', 'Manage menus only'),
  _RemoteTpvPermissionOption(
    'catalog.modifiers.read',
    'View modifier groups only',
  ),
  _RemoteTpvPermissionOption(
    'catalog.modifiers.write',
    'Manage modifier groups only',
  ),
  _RemoteTpvPermissionOption(
    'catalog.departments.write',
    'Manage departments only',
  ),
];
