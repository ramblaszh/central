import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/central_client.dart';
import '../services/central_server_manager.dart';
import '../services/remote_tpv_api_client.dart';

/// Central's first Remote TPV workspace. Authentication and data remain
/// scoped to the selected client and store for the lifetime of this screen.
class RemoteTpvScreen extends StatefulWidget {
  final CentralServerManager serverManager;

  const RemoteTpvScreen({
    super.key,
    required this.serverManager,
  });

  @override
  State<RemoteTpvScreen> createState() => _RemoteTpvScreenState();
}

class _RemoteTpvScreenState extends State<RemoteTpvScreen> {
  static const _sections = <String, String>{
    'departments': 'Departments',
    'articles': 'Articles',
    'menus': 'Menus',
    'modifiers': 'Grupos de modificadores',
    'modifier-items': 'Modificadores',
    'table-state': 'Tables',
    'invoices': 'Invoices',
    'reports': 'Reports',
  };

  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _invoiceNumberController = TextEditingController();
  final _reportTurnController = TextEditingController();
  final _reportTerminalController = TextEditingController();
  final _reportOperatorController = TextEditingController();

  List<CentralClient> _clients = <CentralClient>[];
  CentralClient? _selectedClient;
  RemoteTpvApiClient? _api;
  Map<String, dynamic>? _bootstrap;
  Map<String, List<Map<String, dynamic>>> _collections =
      <String, List<Map<String, dynamic>>>{};
  List<String> _storeOptions = <String>[];
  String? _storeId;
  Map<String, dynamic>? _tableState;
  Map<String, dynamic>? _invoiceResult;
  Map<String, dynamic>? _reportResult;
  DateTime _invoiceStartDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime _invoiceEndDate = DateTime.now();
  DateTime _reportStartDate = DateTime.now();
  DateTime _reportEndDate = DateTime.now();
  String _invoiceStatus = '';
  String _invoicePaymentMethod = '';
  String _reportType = 'x';
  int? _tableAreaId;
  String? _error;
  String? _loginError;
  bool _loadingClients = true;
  bool _loggingIn = false;
  final Set<String> _loadingSections = <String>{};
  String _selectedSection = 'departments';

  @override
  void initState() {
    super.initState();
    _loadClients();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _invoiceNumberController.dispose();
    _reportTurnController.dispose();
    _reportTerminalController.dispose();
    _reportOperatorController.dispose();
    _api?.dispose();
    super.dispose();
  }

  Future<void> _loadClients() async {
    setState(() {
      _loadingClients = true;
      _error = null;
    });
    try {
      final clients = (await widget.serverManager.getClients())
          .where((client) => client.isActive && client.port > 0)
          .toList(growable: false);
      if (!mounted) return;
      setState(() {
        _clients = clients;
        _loadingClients = false;
      });
      if (clients.isNotEmpty) {
        _selectClient(_selectedClient == null
            ? clients.first
            : clients.firstWhere(
                (client) => client.clientId == _selectedClient!.clientId,
                orElse: () => clients.first,
              ));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loadingClients = false;
      });
    }
  }

  void _selectClient(CentralClient client) {
    _api?.dispose();
    setState(() {
      _selectedClient = client;
      _api = RemoteTpvApiClient(
        port: client.port,
        clientAlias: client.clientId,
      );
      _bootstrap = null;
      _collections = <String, List<Map<String, dynamic>>>{};
      _tableState = null;
      _invoiceResult = null;
      _reportResult = null;
      _storeOptions = <String>[];
      _storeId = client.storeId;
      _tableAreaId = null;
      _loginError = null;
      _selectedSection = 'departments';
    });
  }

  Future<void> _login() async {
    final api = _api;
    final client = _selectedClient;
    if (api == null || client == null) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loggingIn = true;
      _loginError = null;
    });
    try {
      final login = await api.login(
        username: _usernameController.text.trim(),
        password: _passwordController.text,
        storeId: _storeId,
      );
      if (!login.isSuccess) {
        final stores = _storeIdsFrom(login.jsonMap?['stores']);
        if (!mounted) return;
        setState(() {
          _storeOptions = stores;
          _loginError = _responseMessage(login, 'Unable to sign in.');
          _loggingIn = false;
        });
        return;
      }

      final storeId = login.jsonMap?['storeId']?.toString().trim();
      final bootstrap = await api.bootstrap();
      if (!bootstrap.isSuccess) {
        throw StateError(_responseMessage(
          bootstrap,
          'The store could not be loaded after sign-in.',
        ));
      }
      if (!mounted) return;
      setState(() {
        _storeId = storeId?.isNotEmpty == true ? storeId : _storeId;
        _bootstrap = bootstrap.jsonMap;
        _loggingIn = false;
      });
      await _loadSection('departments');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loginError = error.toString();
        _loggingIn = false;
      });
    }
  }

  Future<void> _logout() async {
    final api = _api;
    if (api != null) {
      try {
        await api.logout();
      } catch (_) {
        // Local state is still cleared when the relay is unavailable.
      }
    }
    if (!mounted) return;
    setState(() {
      _bootstrap = null;
      _collections = <String, List<Map<String, dynamic>>>{};
      _tableState = null;
      _invoiceResult = null;
      _reportResult = null;
      _loginError = null;
    });
  }

  Future<void> _loadSection(String section) async {
    final api = _api;
    if (api == null || _bootstrap == null || _loadingSections.contains(section)) {
      return;
    }
    if (section == 'modifiers') {
      return _loadModifierGroups();
    }
    if (section == 'table-state') {
      return _loadTableState();
    }
    if (section == 'invoices') {
      return _loadInvoices();
    }
    if (section == 'reports') {
      return _loadReport();
    }
    if (section == 'modifier-items') {
      return _loadModifierItems();
    }
    setState(() => _loadingSections.add(section));
    try {
      final response = await api.get('/$section');
      if (!mounted) return;
      if (response.isNotModified) return;
      if (!response.isSuccess) {
        throw StateError(_responseMessage(response, 'Unable to load $section.'));
      }
      final rows = response.jsonMap?['data'];
      if (rows is! List) {
        throw const FormatException('The store returned an invalid collection.');
      }
      setState(() {
        _collections[section] = rows
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList(growable: false);
      });
    } catch (error) {
      if (!mounted) return;
      _showError(error.toString());
    } finally {
      if (mounted) setState(() => _loadingSections.remove(section));
    }
  }

  Future<void> _loadModifierGroups() async {
    final api = _api;
    if (api == null || !_canRead('modifiers') || _loadingSections.contains('modifiers')) {
      return;
    }
    setState(() => _loadingSections.add('modifiers'));
    try {
      final response = await api.get(
        '/modifiers',
        queryParameters: const <String, String>{'includeInactive': 'true'},
        useCachedEtag: false,
      );
      if (!mounted) return;
      if (!response.isSuccess) {
        throw StateError(_responseMessage(response, 'Unable to load modifier groups.'));
      }
      final rows = response.jsonMap?['data'];
      if (rows is! List) {
        throw const FormatException('The store returned invalid modifier groups.');
      }
      setState(() {
        _collections['modifiers'] = rows
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList(growable: false);
      });
    } catch (error) {
      if (mounted) _showError(error.toString());
    } finally {
      if (mounted) setState(() => _loadingSections.remove('modifiers'));
    }
  }

  Future<void> _loadModifierItems() async {
    final api = _api;
    if (api == null || !_canRead('modifier-items') || _loadingSections.contains('modifier-items')) {
      return;
    }
    setState(() => _loadingSections.add('modifier-items'));
    try {
      final groupsResponse = await api.get(
        '/modifiers',
        queryParameters: const <String, String>{'includeInactive': 'true'},
        useCachedEtag: false,
      );
      if (!groupsResponse.isSuccess) {
        throw StateError(_responseMessage(groupsResponse, 'Unable to load modifier groups.'));
      }
      final rawGroups = groupsResponse.jsonMap?['data'];
      if (rawGroups is! List) {
        throw const FormatException('The store returned invalid modifier groups.');
      }
      final groups = rawGroups
          .whereType<Map>()
          .map((group) => Map<String, dynamic>.from(group))
          .toList(growable: false);
      final groupedItems = await Future.wait(groups.map((group) async {
        final groupId = group['id'] ?? group['ID'];
        if (groupId == null) return const <Map<String, dynamic>>[];
        final response = await api.get(
          '/modifiers/${Uri.encodeComponent(groupId.toString())}/items',
          queryParameters: const <String, String>{'includeInactive': 'true'},
          useCachedEtag: false,
        );
        if (!response.isSuccess) {
          throw StateError(_responseMessage(response, 'Unable to load modifier items.'));
        }
        final rawItems = response.jsonMap?['data'];
        if (rawItems is! List) return const <Map<String, dynamic>>[];
        return rawItems.whereType<Map>().map((item) {
          return <String, dynamic>{
            ...Map<String, dynamic>.from(item),
            'groupDescription': group['description'] ?? group['Description'],
            'groupNo': group['groupNo'] ?? group['GroupNo'],
          };
        }).toList(growable: false);
      }));
      if (!mounted) return;
      setState(() {
        _collections['modifier-items'] = groupedItems
            .expand((items) => items)
            .toList(growable: false);
      });
    } catch (error) {
      if (mounted) _showError(error.toString());
    } finally {
      if (mounted) setState(() => _loadingSections.remove('modifier-items'));
    }
  }

  Future<void> _loadTableState() async {
    final api = _api;
    if (api == null || !_canRead('table-state') || _loadingSections.contains('table-state')) {
      return;
    }
    setState(() => _loadingSections.add('table-state'));
    try {
      final response = await api.get(
        '/table-state',
        queryParameters: _tableAreaId == null
            ? null
            : <String, String>{'areaId': _tableAreaId.toString()},
        useCachedEtag: false,
      );
      if (!mounted) return;
      if (!response.isSuccess) {
        throw StateError(_responseMessage(response, 'Unable to load table state.'));
      }
      setState(() => _tableState = response.jsonMap);
    } catch (error) {
      if (mounted) _showError(error.toString());
    } finally {
      if (mounted) setState(() => _loadingSections.remove('table-state'));
    }
  }

  Future<void> _loadInvoices() async {
    final api = _api;
    if (api == null || !_canRead('invoices') || _loadingSections.contains('invoices')) {
      return;
    }
    setState(() => _loadingSections.add('invoices'));
    try {
      final query = <String, String>{
        'startDate': _dateQuery(_invoiceStartDate),
        'endDate': _dateQuery(_invoiceEndDate),
      };
      if (_invoiceStatus.isNotEmpty) query['status'] = _invoiceStatus;
      if (_invoicePaymentMethod.isNotEmpty) query['paymentMethod'] = _invoicePaymentMethod;
      if (_invoiceNumberController.text.trim().isNotEmpty) {
        query['invoiceNumber'] = _invoiceNumberController.text.trim();
      }
      final response = await api.get('/invoices', queryParameters: query, useCachedEtag: false);
      if (!mounted) return;
      if (!response.isSuccess) {
        throw StateError(_responseMessage(response, 'Unable to load invoices.'));
      }
      setState(() => _invoiceResult = response.jsonMap);
    } catch (error) {
      if (mounted) _showError(error.toString());
    } finally {
      if (mounted) setState(() => _loadingSections.remove('invoices'));
    }
  }

  Future<void> _loadReport() async {
    final api = _api;
    if (api == null || !_canRead('reports') || _loadingSections.contains('reports')) {
      return;
    }
    setState(() => _loadingSections.add('reports'));
    try {
      final query = <String, String>{
        'startDate': _dateQuery(_reportStartDate),
        'endDate': _dateQuery(_reportEndDate),
      };
      final turn = _reportTurnController.text.trim();
      final terminalId = _reportTerminalController.text.trim();
      final operatorId = _reportOperatorController.text.trim();
      if (turn.isNotEmpty) query['turn'] = turn;
      if (terminalId.isNotEmpty) query['terminalId'] = terminalId;
      if (operatorId.isNotEmpty) query['operatorId'] = operatorId;
      final response = await api.get('/reports/$_reportType', queryParameters: query, useCachedEtag: false);
      if (!mounted) return;
      if (!response.isSuccess) {
        throw StateError(_responseMessage(response, 'Unable to load the report.'));
      }
      setState(() => _reportResult = response.jsonMap);
    } catch (error) {
      if (mounted) _showError(error.toString());
    } finally {
      if (mounted) setState(() => _loadingSections.remove('reports'));
    }
  }

  Future<void> _pickDate({
    required bool invoice,
    required bool start,
  }) async {
    final current = invoice
        ? (start ? _invoiceStartDate : _invoiceEndDate)
        : (start ? _reportStartDate : _reportEndDate);
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (invoice) {
        if (start) {
          _invoiceStartDate = picked;
          if (_invoiceEndDate.isBefore(picked)) _invoiceEndDate = picked;
        } else {
          _invoiceEndDate = picked;
          if (_invoiceStartDate.isAfter(picked)) _invoiceStartDate = picked;
        }
      } else if (start) {
        _reportStartDate = picked;
        if (_reportEndDate.isBefore(picked)) _reportEndDate = picked;
      } else {
        _reportEndDate = picked;
        if (_reportStartDate.isAfter(picked)) _reportStartDate = picked;
      }
    });
  }

  Widget _buildTableStateSection() {
    if (!_canRead('table-state')) {
      return _buildMessageState(
        icon: Icons.table_restaurant_outlined,
        title: 'Table access unavailable',
        message: 'This Remote TPV account does not have permission to read table state.',
      );
    }
    final response = _tableState;
    final rawAreas = response?['diningAreas'];
    final areas = rawAreas is List
        ? rawAreas.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList(growable: false)
        : const <Map<String, dynamic>>[];
    final rawTables = response?['data'];
    final tables = rawTables is List
        ? rawTables.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList(growable: false)
        : const <Map<String, dynamic>>[];
    final isLoading = _loadingSections.contains('table-state');
    return RefreshIndicator(
      onRefresh: _loadTableState,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Tables', style: Theme.of(context).textTheme.titleLarge),
              ),
              IconButton(
                onPressed: isLoading ? null : _loadTableState,
                tooltip: 'Refresh tables',
                icon: const Icon(Icons.refresh),
              ),
              Text(
                '${response?['totalCount'] ?? tables.length} tables',
                style: TextStyle(color: Colors.blueGrey.shade600),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              DropdownButton<int>(
                value: areas.any((area) => _intValue(area['ID'] ?? area['id']) == _tableAreaId)
                    ? _tableAreaId
                    : null,
                hint: const Text('All dining areas'),
                items: areas.map((area) {
                  final id = _intValue(area['ID'] ?? area['id']);
                  return DropdownMenuItem<int>(
                    value: id,
                    child: Text(_firstValue(area, const ['Description', 'description', 'Name', 'name']).isEmpty
                        ? 'Area ${id ?? '?'}'
                        : _firstValue(area, const ['Description', 'description', 'Name', 'name'])),
                  );
                }).where((item) => item.value != null).toList(growable: false),
                onChanged: (value) {
                  setState(() => _tableAreaId = value);
                  _loadTableState();
                },
              ),
              if (_tableAreaId != null)
                TextButton(
                  onPressed: () {
                    setState(() => _tableAreaId = null);
                    _loadTableState();
                  },
                  child: const Text('Show all areas'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (isLoading) const LinearProgressIndicator(),
          if (!isLoading && response == null)
            _buildEmptyCollection('tables')
          else if (!isLoading && tables.isEmpty)
            _buildEmptyCollection('tables')
          else if (tables.isNotEmpty)
            _buildTableCards(tables),
        ],
      ),
    );
  }

  Widget _buildTableCards(List<Map<String, dynamic>> tables) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1100
            ? 4
            : constraints.maxWidth >= 760
            ? 3
            : constraints.maxWidth >= 480
            ? 2
            : 1;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: columns == 1 ? 2.4 : columns == 2 ? 1.15 : 0.95,
          ),
          itemCount: tables.length,
          itemBuilder: (context, index) => _buildTableCard(tables[index]),
        );
      },
    );
  }

  String _tableStatus(Map<String, dynamic> table) {
    final rawStatus = table['Status'] ?? table['status'];
    if (rawStatus is num) {
      return switch (rawStatus.toInt()) {
        1 => 'occupied',
        2 => 'reserved',
        3 => 'dirty',
        4 => 'outOfService',
        5 => 'beingPrepared',
        _ => 'available',
      };
    }
    final numericStatus = int.tryParse(rawStatus?.toString().trim() ?? '');
    if (numericStatus != null) {
      return switch (numericStatus) {
        1 => 'occupied',
        2 => 'reserved',
        3 => 'dirty',
        4 => 'outOfService',
        5 => 'beingPrepared',
        _ => 'available',
      };
    }
    final normalized = rawStatus?.toString().trim().toLowerCase() ?? '';
    return switch (normalized) {
      'occupied' || 'busy' || 'ocuppied' => 'occupied',
      'reserved' || 'reservation' => 'reserved',
      'dirty' || 'pending_cleaning' => 'dirty',
      'outofservice' || 'out_of_service' || 'out of service' => 'outOfService',
      'beingprepared' || 'being_prepared' || 'being prepared' => 'beingPrepared',
      'available' || 'free' || 'empty' => 'available',
      _ => 'available',
    };
  }

  bool _tableBool(Object? value, {bool defaultValue = false}) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    final normalized = value?.toString().trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) return defaultValue;
    return switch (normalized) {
      'true' || '1' || 'yes' || 'occupied' => true,
      'false' || '0' || 'no' || 'available' => false,
      _ => defaultValue,
    };
  }

  Widget _buildTableCard(Map<String, dynamic> entry) {
    final table = entry['table'] is Map ? Map<String, dynamic>.from(entry['table']) : <String, dynamic>{};
    final area = entry['diningArea'] is Map ? Map<String, dynamic>.from(entry['diningArea']) : null;
    final order = entry['currentOrder'] is Map ? Map<String, dynamic>.from(entry['currentOrder']) : null;
    final rawArticles = entry['orderArticles'];
    final articles = rawArticles is List
      ? rawArticles
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false)
      : const <Map<String, dynamic>>[];
    final tableName = _firstValue(table, const ['Description', 'description', 'Name', 'name', 'TableNo', 'Number']);
    final areaName = area == null ? '' : _firstValue(area, const ['Description', 'description', 'Name', 'name']);
    final currentOrderId = _intValue(table['CurrentOrder'] ?? table['CurrentOrderId']);
    final hasOrderReference = currentOrderId != null && currentOrderId != 0;
    final hasActiveOrder = order != null || hasOrderReference || _tableBool(table['HasActiveOrder']);
    var status = _tableStatus(table);
    if (status == 'available' && hasActiveOrder) status = 'occupied';
    if (status == 'available' && _tableBool(table['IsAvailable'], defaultValue: true) == false) status = 'occupied';
    final statusLabel = switch (status) {
      'occupied' => 'Ocupada',
      'reserved' => 'Reservada',
      'dirty' => 'Pendiente',
      'outOfService' => 'Fuera de servicio',
      'beingPrepared' => 'Preparándose',
      _ => 'Libre',
    };
    final statusColor = switch (status) {
      'occupied' => Colors.red,
      'reserved' => Colors.orange,
      'dirty' => Colors.blue,
      'outOfService' => Colors.red.shade700,
      'beingPrepared' => Colors.amber.shade900,
      _ => Colors.green,
    };
    final tableNumber = _firstValue(table, const ['TableNumber', 'tableNumber', 'TableNo', 'Number']);
    final billAmount = _firstValue(order ?? table, const ['TotalAmount', 'BillAmount', 'Total', 'Amount']);
    final guestCount = _firstValue(table, const ['CurrentGuests', 'currentGuests']);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: Color.alphaBlend(statusColor.withValues(alpha: 0.08), Theme.of(context).colorScheme.surface),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  switch (status) {
                    'occupied' => Icons.event_seat,
                    'reserved' => Icons.bookmark_border,
                    'dirty' => Icons.cleaning_services_outlined,
                    'outOfService' => Icons.block_outlined,
                    'beingPrepared' => Icons.pending_outlined,
                    _ => Icons.check_circle_outline,
                  },
                  color: statusColor,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(tableName.isEmpty ? (tableNumber.isEmpty ? 'Mesa' : 'Mesa $tableNumber') : tableName, style: const TextStyle(fontWeight: FontWeight.w600))),
                Text(statusLabel, style: TextStyle(color: statusColor, fontSize: 12, fontWeight: FontWeight.w600)),
              ],
            ),
            if (areaName.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(areaName, style: TextStyle(color: Colors.blueGrey.shade700, fontSize: 12)),
            ],
            if (hasActiveOrder) ...[
              const SizedBox(height: 10),
              Text(
                '${order == null ? 'Pedido activo' : _firstValue(order, const ['Description', 'description', 'OrderNo', 'OrderNumber', 'Number', 'ID'])}  ·  ${articles.length} artículo(s)${billAmount.isEmpty ? '' : '  ·  $billAmount'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.blueGrey.shade800),
              ),
              if (articles.isNotEmpty) ...[
                const SizedBox(height: 6),
                Expanded(
                  child: ListView.separated(
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: articles.length > 4 ? 4 : articles.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 4),
                    itemBuilder: (context, index) => _buildTableArticleRow(articles[index]),
                  ),
                ),
                if (articles.length > 4)
                  Text(
                    '+ ${articles.length - 4} artículo(s) más',
                    style: TextStyle(color: Colors.blueGrey.shade600, fontSize: 11),
                  ),
              ] else
                const Spacer(),
            ] else
              Expanded(
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: Text(
                    guestCount.isEmpty ? 'Sin pedido abierto' : '$guestCount comensales · sin pedido',
                    style: TextStyle(color: Colors.blueGrey.shade600),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTableArticleRow(Map<String, dynamic> article) {
    final name = _firstValue(article, const [
      'ArticleName',
      'articleName',
      'Description',
      'description',
      'ArticleDescription',
      'ProductDescription',
      'ProductName',
      'Name',
    ]);
    final quantity = _numericValue(article, const ['Quantity', 'quantity', 'Units', 'units']);
    final normalizedQuantity = quantity == 0 ? 1.0 : quantity;
    final unitPriceKeys = const ['UnitPrice', 'unitPrice', 'Price', 'price'];
    final totalKeys = const ['TotalAmount', 'totalAmount', 'Total', 'total', 'Amount', 'amount', 'LineTotal', 'lineTotal'];
    final unitPrice = _numericValue(article, unitPriceKeys);
    final total = _hasAnyValue(article, totalKeys)
      ? _numericValue(article, totalKeys)
        : normalizedQuantity * unitPrice;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 34,
          child: Text(
            _formatTableQuantity(normalizedQuantity),
            style: TextStyle(color: Colors.blueGrey.shade600, fontSize: 12),
          ),
        ),
        Expanded(
          child: Text(
            name.isEmpty ? 'Artículo' : name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(_formatAmount(total), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            if (_hasAnyValue(article, unitPriceKeys))
              Text('${_formatAmount(unitPrice)} / ud', style: TextStyle(color: Colors.blueGrey.shade600, fontSize: 10)),
          ],
        ),
      ],
    );
  }

  String _formatTableQuantity(double quantity) =>
      quantity == quantity.roundToDouble() ? '${quantity.toInt()}x' : '${quantity.toStringAsFixed(2)}x';

  Widget _buildInvoicesSection() {
    if (!_canRead('invoices')) {
      return _buildMessageState(
        icon: Icons.receipt_long_outlined,
        title: 'Invoice access unavailable',
        message: 'This Remote TPV account does not have permission to read invoices.',
      );
    }
    final response = _invoiceResult;
    final rawRows = response?['data'];
    final rows = rawRows is List
        ? rawRows.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList(growable: false)
        : const <Map<String, dynamic>>[];
    final isLoading = _loadingSections.contains('invoices');
    final totalAmount = rows.fold<double>(
      0,
      (sum, row) => sum + _numericValue(row, const ['Total', 'TotalAmount', 'Amount', 'total']),
    );
    return RefreshIndicator(
      onRefresh: _loadInvoices,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          Row(
            children: [
              Expanded(child: Text('Facturas', style: Theme.of(context).textTheme.titleLarge)),
              IconButton(
                onPressed: isLoading ? null : _loadInvoices,
                tooltip: 'Actualizar facturas',
                icon: const Icon(Icons.refresh),
              ),
              Text('${response?['totalCount'] ?? rows.length} resultados', style: TextStyle(color: Colors.blueGrey.shade600)),
            ],
          ),
          const SizedBox(height: 14),
          _buildInvoiceFilters(),
          const SizedBox(height: 14),
          _buildInvoiceSummary(rows.length, totalAmount),
          const SizedBox(height: 14),
          if (isLoading) const LinearProgressIndicator(),
          if (!isLoading && response == null) _buildEmptyCollection('facturas'),
          if (!isLoading && response != null && rows.isEmpty) _buildEmptyCollection('facturas'),
          if (rows.isNotEmpty) _buildInvoiceRows(rows),
        ],
      ),
    );
  }

  Widget _buildInvoiceSummary(int count, double totalAmount) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.42),
        border: Border.all(color: colorScheme.primary.withValues(alpha: 0.18)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.receipt_long_outlined, color: colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '$count ${count == 1 ? 'factura' : 'facturas'} en la página',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('Total mostrado', style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 12)),
              Text(_formatAmount(totalAmount), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInvoiceFilters() {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _dateButton('Desde', _invoiceStartDate, () => _pickDate(invoice: true, start: true)),
        _dateButton('Hasta', _invoiceEndDate, () => _pickDate(invoice: true, start: false)),
        SizedBox(
          width: 190,
          child: TextField(
            controller: _invoiceNumberController,
            decoration: const InputDecoration(labelText: 'Número de factura', border: OutlineInputBorder(), isDense: true),
            onSubmitted: (_) => _loadInvoices(),
          ),
        ),
        DropdownButton<String>(
          value: _invoiceStatus,
          hint: const Text('Estado'),
          items: const [
            DropdownMenuItem(value: '', child: Text('Todos los estados')),
            DropdownMenuItem(value: 'proforma', child: Text('Proforma')),
            DropdownMenuItem(value: 'issued', child: Text('Emitida')),
            DropdownMenuItem(value: 'paid', child: Text('Cobrada')),
            DropdownMenuItem(value: 'refunded', child: Text('Devuelta')),
            DropdownMenuItem(value: 'annulled', child: Text('Anulada')),
          ],
          onChanged: (value) {
            if (value == null) return;
            setState(() => _invoiceStatus = value);
          },
        ),
        DropdownButton<String>(
          value: _invoicePaymentMethod,
          hint: const Text('Forma de pago'),
          items: const [
            DropdownMenuItem(value: '', child: Text('Todas las formas')),
            DropdownMenuItem(value: 'cash', child: Text('Efectivo')),
            DropdownMenuItem(value: 'card', child: Text('Tarjeta')),
            DropdownMenuItem(value: 'transfer', child: Text('Transferencia')),
            DropdownMenuItem(value: 'check', child: Text('Cheque')),
          ],
          onChanged: (value) {
            if (value == null) return;
            setState(() => _invoicePaymentMethod = value);
          },
        ),
        FilledButton.icon(onPressed: _loadInvoices, icon: const Icon(Icons.search), label: const Text('Aplicar')),
      ],
    );
  }

  Widget _buildInvoiceRows(List<Map<String, dynamic>> rows) {
    return DecoratedBox(
      decoration: BoxDecoration(border: Border.all(color: Colors.blueGrey.shade100), borderRadius: BorderRadius.circular(8)),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: Colors.blueGrey.shade50,
            child: Text('Listado de facturas', style: TextStyle(color: Colors.blueGrey.shade700, fontWeight: FontWeight.w600)),
          ),
          for (var index = 0; index < rows.length; index++) ...[
            if (index > 0) const Divider(height: 1),
            _buildInvoiceRow(rows[index]),
          ],
        ],
      ),
    );
  }

  Widget _buildInvoiceRow(Map<String, dynamic> row) {
    final id = row['ID'] ?? row['id'] ?? row['InvoiceId'] ?? row['invoiceId'];
    final number = _firstValue(row, const ['InvoiceNumber', 'invoiceNumber', 'Number', 'number', 'ID', 'id']);
    final date = _firstValue(row, const ['IssueDate', 'issueDate', 'AccountDate', 'accountDate']);
    final status = _invoiceStatusLabel(_firstValue(row, const ['InvoiceStatusDescription', 'StatusDescription', 'InvoiceStatus', 'status']));
    final total = _numericValue(row, const ['Total', 'TotalAmount', 'Amount', 'total']);
    final statusColor = _invoiceStatusColor(status);
    return ListTile(
      dense: true,
      leading: CircleAvatar(
        backgroundColor: statusColor.withValues(alpha: 0.14),
        foregroundColor: statusColor,
        child: const Icon(Icons.receipt_long, size: 18),
      ),
      title: Text(number.isEmpty ? 'Invoice' : number),
      subtitle: Row(
        children: [
          if (date.isNotEmpty) Flexible(child: Text(date, overflow: TextOverflow.ellipsis)),
          if (date.isNotEmpty && status.isNotEmpty) const Text('  ·  '),
          if (status.isNotEmpty)
            Flexible(
              child: Text(status, overflow: TextOverflow.ellipsis, style: TextStyle(color: statusColor, fontWeight: FontWeight.w600)),
            ),
        ],
      ),
      trailing: Text(_formatAmount(total), style: const TextStyle(fontWeight: FontWeight.w700)),
      onTap: id == null ? null : () => _showInvoiceDetail(id),
    );
  }

  Future<void> _showInvoiceDetail(dynamic rawId) async {
    final api = _api;
    final id = rawId?.toString().trim() ?? '';
    if (api == null || id.isEmpty) return;
    try {
      final response = await api.get('/invoices/${Uri.encodeComponent(id)}', useCachedEtag: false);
      if (!mounted) return;
      if (!response.isSuccess || response.jsonMap == null) {
        _showError(_responseMessage(response, 'Unable to load the invoice.'));
        return;
      }
      final invoice = response.jsonMap!['invoice'];
      final title = invoice is Map
          ? _firstValue(Map<String, dynamic>.from(invoice), const ['InvoiceNumber', 'invoiceNumber', 'Number', 'ID', 'id'])
          : id;
      await showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Close invoice detail',
        barrierColor: Colors.transparent,
        transitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (dialogContext, animation, secondaryAnimation) {
          return Material(
            color: Colors.transparent,
            child: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(onTap: () => Navigator.of(dialogContext).pop()),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(
                    width: MediaQuery.sizeOf(dialogContext).width < 700
                        ? MediaQuery.sizeOf(dialogContext).width
                        : 760,
                    height: MediaQuery.sizeOf(dialogContext).height,
                    child: _buildInvoiceDetailPanel(
                      Map<String, dynamic>.from(response.jsonMap!),
                      title.isEmpty ? id : title,
                      dialogContext,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
        transitionBuilder: (dialogContext, animation, secondaryAnimation, child) {
          final curve = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curve,
            child: SlideTransition(
              position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero).animate(curve),
              child: child,
            ),
          );
        },
      );
    } catch (error) {
      if (mounted) _showError(error.toString());
    }
  }

  Widget _buildInvoiceDetailPanel(
    Map<String, dynamic> payload,
    String title,
    BuildContext dialogContext,
  ) {
    final invoice = _mapValue(payload['invoice']);
    final items = _mapListValue(payload, const ['items']);
    final taxes = _mapListValue(payload, const ['taxes']);
    final payments = _mapListValue(payload, const ['payments']);
    final relations = _mapListValue(payload, const ['relations']);
    final status = _invoiceStatusLabel(_firstValue(invoice, const ['InvoiceStatus', 'Status', 'status']));
    return Material(
      color: Theme.of(context).colorScheme.surface,
      elevation: 12,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 16, 18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Factura $title', style: Theme.of(context).textTheme.headlineSmall),
                      if (status.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(status, style: TextStyle(color: _invoiceStatusColor(status), fontWeight: FontWeight.w600)),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  tooltip: 'Cerrar',
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildInvoiceDetailSection(
                    'Información general',
                    Icons.info_outline,
                    _buildInvoiceFieldRows(invoice, const [
                      ('Número', ['InvoiceNumber', 'invoiceNumber', 'Number', 'ID']),
                      ('Tipo', ['InvoiceTypeDescription', 'InvoiceType', 'Type']),
                      ('Serie', ['Series', 'series']),
                      ('Estado', ['InvoiceStatusDescription', 'StatusDescription', 'InvoiceStatus', 'Status']),
                      ('Fecha emisión', ['IssueDate', 'issueDate']),
                      ('Fecha fiscal', ['TaxDate', 'taxDate']),
                      ('Método de pago', ['PaymentMethodDescription', 'PaymentMethod', 'paymentMethod']),
                      ('Descripción', ['Description', 'description']),
                      ('Comentarios', ['Comments', 'comments']),
                    ]),
                  ),
                  if (_hasAnyValue(invoice, const ['CompanyName', 'CompanyLegalName', 'CompanyVATNumber', 'CompanyAddress'])) ...[
                    const SizedBox(height: 24),
                    _buildInvoiceDetailSection(
                      'Información de la empresa',
                      Icons.business_outlined,
                      _buildInvoiceFieldRows(invoice, const [
                        ('Empresa', ['CompanyLegalName', 'CompanyName']),
                        ('NIF', ['CompanyVATNumber', 'CompanyTaxId']),
                        ('Dirección', ['CompanyAddress', 'Address']),
                        ('Punto de venta', ['PointOfSalesName', 'PointOfSalesId', 'TERMId']),
                      ]),
                    ),
                  ],
                  if (_hasAnyValue(invoice, const ['ClientName', 'ClientVATNumber', 'ClientAddress', 'CustomerName'])) ...[
                    const SizedBox(height: 24),
                    _buildInvoiceDetailSection(
                      'Información del cliente',
                      Icons.person_outline,
                      _buildInvoiceFieldRows(invoice, const [
                        ('Nombre', ['ClientName', 'CustomerName']),
                        ('NIF', ['ClientVATNumber', 'ClientTaxId']),
                        ('Dirección', ['ClientAddress', 'CustomerAddress']),
                      ]),
                    ),
                  ],
                  if (items.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _buildInvoiceDetailSection('Artículos', Icons.shopping_cart_outlined, _buildInvoiceItems(items)),
                  ],
                  if (taxes.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _buildInvoiceDetailSection('Desglose de impuestos', Icons.account_balance_outlined, _buildInvoiceTaxes(taxes)),
                  ],
                  if (payments.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _buildInvoiceDetailSection('Pagos', Icons.payments_outlined, _buildInvoicePayments(payments)),
                  ],
                  const SizedBox(height: 24),
                  _buildInvoiceDetailSection('Totales', Icons.summarize_outlined, _buildInvoiceTotals(invoice)),
                  if (relations.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _buildInvoiceDetailSection('Relaciones', Icons.link_outlined, _buildInvoiceRelations(relations)),
                  ],
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: () => Navigator.of(dialogContext).pop(),
                icon: const Icon(Icons.close),
                label: const Text('Cerrar'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInvoiceDetailSection(String title, IconData icon, Widget child) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 10),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.blueGrey.shade100),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Padding(padding: const EdgeInsets.all(14), child: child),
        ),
      ],
    );
  }

  Widget _buildInvoiceFieldRows(
    Map<String, dynamic> invoice,
    List<(String, List<String>)> fields,
  ) {
    return Column(
      children: [
        for (final field in fields)
          if (_firstValue(invoice, field.$2).isNotEmpty)
            _buildInvoiceKeyValue(field.$1, _firstValue(invoice, field.$2)),
      ],
    );
  }

  Widget _buildInvoiceItems(List<Map<String, dynamic>> rows) {
    return Column(
      children: [
        for (var index = 0; index < rows.length; index++) ...[
          if (index > 0) const Divider(height: 20),
          _buildInvoiceItem(rows[index]),
        ],
      ],
    );
  }

  Widget _buildInvoiceItem(Map<String, dynamic> row) {
    final item = _mapValue(row['item']);
    final modifiers = _mapListValue(row, const ['modifiers']);
    final quantity = _numericValue(item, const ['Quantity', 'quantity', 'Units']);
    final description = _firstValue(item, const ['Description', 'description', 'ArticleDescription', 'ProductDescription']);
    final amount = _numericValue(item, const ['Total', 'TotalAmount', 'Amount']);
    final unitPrice = _numericValue(item, const ['UnitPrice', 'Price', 'SalePrice']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(quantity == quantity.roundToDouble() ? quantity.toInt().toString() : quantity.toStringAsFixed(2)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(description.isEmpty ? 'Artículo' : description, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text('${_formatAmount(unitPrice)} / ud', style: TextStyle(color: Colors.blueGrey.shade600, fontSize: 12)),
                ],
              ),
            ),
            Text(_formatAmount(amount), style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
        for (final modifier in modifiers)
          Padding(
            padding: const EdgeInsets.only(left: 44, top: 5),
            child: Text(
              '+ ${_firstValue(modifier, const ['Description', 'description', 'ModifierDescription'])} (${_formatAmount(_numericValue(modifier, const ['ExtraPrice', 'extraPrice', 'Amount']))})',
              style: TextStyle(color: Colors.blueGrey.shade700, fontStyle: FontStyle.italic, fontSize: 12),
            ),
          ),
      ],
    );
  }

  Widget _buildInvoiceTaxes(List<Map<String, dynamic>> rows) {
    return Column(
      children: [
        for (var index = 0; index < rows.length; index++) ...[
          if (index > 0) const Divider(height: 20),
          _buildInvoiceKeyValue(
            _firstValue(rows[index], const ['TaxType', 'TaxTypeDescription', 'Type', 'TaxRate']),
            'Base ${_formatAmount(_numericValue(rows[index], const ['TaxBase', 'Base']))} · Cuota ${_formatAmount(_numericValue(rows[index], const ['TaxAmount', 'Amount']))} · Total ${_formatAmount(_numericValue(rows[index], const ['Total', 'TotalAmount']))}',
          ),
        ],
      ],
    );
  }

  Widget _buildInvoicePayments(List<Map<String, dynamic>> rows) {
    return Column(
      children: [
        for (var index = 0; index < rows.length; index++) ...[
          if (index > 0) const Divider(height: 20),
          _buildInvoiceKeyValue(
            _firstValue(rows[index], const ['PaymentMethodDescription', 'PaymentMethod', 'PaymentMethodType', 'Type']),
            _formatAmount(_numericValue(rows[index], const ['Amount', 'TotalAmount'])),
          ),
        ],
      ],
    );
  }

  Widget _buildInvoiceTotals(Map<String, dynamic> invoice) {
    final rows = <Widget>[];
    for (final field in const [
      ('Subtotal', ['Subtotal', 'SubTotal']),
      ('Descuentos', ['Discounts', 'DiscountAmount']),
      ('Base imponible', ['TaxableBase', 'TaxBase']),
      ('Impuestos', ['Taxes', 'TaxAmount', 'TotalTax']),
      ('TOTAL', ['Total', 'TotalAmount', 'Amount']),
    ]) {
      final raw = _firstValue(invoice, field.$2);
      if (raw.isNotEmpty) {
        rows.add(_buildInvoiceKeyValue(field.$1, _formatAmount(_numericValue(invoice, field.$2)), emphasized: field.$1 == 'TOTAL'));
      }
    }
    return Column(children: rows);
  }

  Widget _buildInvoiceRelations(List<Map<String, dynamic>> rows) {
    return Column(
      children: [
        for (var index = 0; index < rows.length; index++) ...[
          if (index > 0) const Divider(height: 20),
          _buildInvoiceFieldRows(rows[index], const [
            ('Tipo', ['RelationType', 'Type', 'Description']),
            ('Factura relacionada', ['RelatedInvoice', 'RelatedInvoiceId', 'InvoiceId']),
          ]),
        ],
      ],
    );
  }

  Widget _buildInvoiceKeyValue(String label, String value, {bool emphasized = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 150, child: Text(label, style: TextStyle(color: Colors.blueGrey.shade600, fontWeight: emphasized ? FontWeight.w700 : FontWeight.w500))),
          const SizedBox(width: 12),
          Expanded(child: Text(value, style: TextStyle(fontWeight: emphasized ? FontWeight.w700 : FontWeight.normal, fontSize: emphasized ? 16 : null))),
        ],
      ),
    );
  }

  Map<String, dynamic> _mapValue(Object? value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  bool _hasAnyValue(Map<String, dynamic> row, List<String> keys) => _firstValue(row, keys).isNotEmpty;

  Widget _buildReportsSection() {
    if (!_canRead('reports')) {
      return _buildMessageState(
        icon: Icons.analytics_outlined,
        title: 'Report access unavailable',
        message: 'This Remote TPV account does not have permission to read reports.',
      );
    }
    final response = _reportResult;
    final isLoading = _loadingSections.contains('reports');
    final report = response?['report'];
    return RefreshIndicator(
      onRefresh: _loadReport,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          Row(
            children: [
              Expanded(child: Text('Informes', style: Theme.of(context).textTheme.titleLarge)),
              IconButton(
                onPressed: isLoading ? null : _loadReport,
                tooltip: 'Actualizar informe',
                icon: const Icon(Icons.refresh),
              ),
              if (response != null) Text('Informe ${response['reportType'] ?? _reportType.toUpperCase()}', style: TextStyle(color: Colors.blueGrey.shade600)),
            ],
          ),
          const SizedBox(height: 14),
          _buildReportFilters(),
          const SizedBox(height: 14),
          if (isLoading) const LinearProgressIndicator(),
          if (!isLoading && response == null) _buildEmptyCollection('informes'),
          if (report is Map) _buildReportContent(Map<String, dynamic>.from(report)),
        ],
      ),
    );
  }

  Widget _buildReportContent(Map<String, dynamic> report) {
    final payments = _mapListValue(report, const ['paymentMethodBreakdown', 'paymentMethods']);
    final operators = _mapListValue(report, const ['operatorProduction']);
    final taxes = _reportTaxRows(report);
    final cashArqueo = _mapListValue(report, const ['cashArqueo']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildReportMetrics(report),
        const SizedBox(height: 18),
        _buildInvoiceDetailSection(
          'Detalle completo',
          Icons.receipt_long_outlined,
          _buildReportOverview(report),
        ),
        const SizedBox(height: 18),
        _buildInvoiceDetailSection(
          'Ventas',
          Icons.analytics_outlined,
          _buildReportSales(report),
        ),
        const SizedBox(height: 18),
        _buildInvoiceDetailSection(
          'Cobros y caja',
          Icons.payments_outlined,
          _buildReportPayments(report, payments),
        ),
        const SizedBox(height: 18),
        _buildInvoiceDetailSection(
          'Fiscal',
          Icons.account_balance_outlined,
          _buildReportTaxes(report, taxes),
        ),
        if (operators.isNotEmpty) ...[
          const SizedBox(height: 18),
          _buildInvoiceDetailSection(
            'Producción por operario',
            Icons.person_outline,
            _buildReportOperators(operators, report['operatorProductionTotals']),
          ),
        ],
        if (cashArqueo.isNotEmpty) ...[
          const SizedBox(height: 18),
          _buildInvoiceDetailSection(
            'Arqueo de caja',
            Icons.point_of_sale_outlined,
            _buildReportCashArqueo(cashArqueo),
          ),
        ],
      ],
    );
  }

  Widget _buildReportOverview(Map<String, dynamic> report) {
    return _buildReportFieldRows(report, const [
      ('Informe', ['reportNumber', 'ReportNumber'], false),
      ('Tipo', ['reportType', 'ReportType'], false),
      ('Fecha contable', ['accountDate', 'AccountDate'], false),
      ('Periodo desde', ['periodStart', 'PeriodStart'], false),
      ('Periodo hasta', ['periodEnd', 'PeriodEnd'], false),
      ('Turno', ['turn', 'Turn'], false),
      ('Terminal', ['terminalName', 'TerminalName', 'terminalId', 'TerminalId'], false),
      ('Punto de venta', ['pointOfSalesName', 'PointOfSalesName'], false),
      ('Operario', ['operatorName', 'OperatorName', 'operatorId', 'OperatorId'], false),
      ('Empresa', ['companyName', 'CompanyName'], false),
      ('Dirección', ['companyAddress', 'CompanyAddress'], false),
      ('NIF', ['companyTaxId', 'CompanyTaxId'], false),
      ('Primer ticket', ['firstTicketNumber', 'FirstTicketNumber'], false),
      ('Último ticket', ['lastTicketNumber', 'LastTicketNumber'], false),
    ]);
  }

  Widget _buildReportSales(Map<String, dynamic> report) {
    return _buildReportFieldRows(report, const [
      ('Ventas totales', ['totalSales', 'TotalSales'], true),
      ('Ventas netas', ['netSales', 'NetSales'], true),
      ('Base imponible', ['totalTaxableBase', 'TotalTaxableBase'], true),
      ('Impuestos', ['totalTaxes', 'TotalTaxes'], true),
      ('Descuentos', ['totalDiscounts', 'TotalDiscounts'], true),
      ('Importe devoluciones', ['totalRefundAmount', 'TotalRefundAmount'], true),
      ('Tickets totales', ['totalTickets', 'TotalTickets'], false),
      ('Tickets cobrados', ['totalTicketsPaid', 'TotalTicketsPaid'], false),
      ('Tickets anulados', ['totalTicketsVoided', 'TotalTicketsVoided'], false),
      ('Devoluciones', ['totalRefundTickets', 'TotalRefundTickets', 'totalRefunds', 'TotalRefunds'], false),
      ('Artículos vendidos', ['totalItemsSold', 'TotalItemsSold'], false),
      ('Ticket medio', ['averageTicketValue', 'AverageTicketValue'], true),
    ]);
  }

  Widget _buildReportPayments(Map<String, dynamic> report, List<Map<String, dynamic>> payments) {
    return Column(
      children: [
        _buildReportFieldRows(report, const [
          ('Efectivo', ['totalCash', 'TotalCash'], true),
          ('Tarjeta', ['totalCard', 'TotalCard'], true),
          ('Otros pagos', ['totalOtherPayments', 'TotalOtherPayments'], true),
          ('Total cobrado', ['totalPayments', 'TotalPayments'], true),
        ]),
        const Divider(height: 20),
        for (var index = 0; index < payments.length; index++) ...[
          if (index > 0) const Divider(height: 16),
          _buildReportNamedAmountRow(
            _firstValue(payments[index], const ['paymentMethod', 'name', 'label']),
            _numericValue(payments[index], const ['totalAmount', 'amount', 'totalSales']),
            _firstValue(payments[index], const ['transactionCount', 'count']),
          ),
        ],
      ],
    );
  }

  Widget _buildReportTaxes(Map<String, dynamic> report, List<Map<String, dynamic>> taxes) {
    return Column(
      children: [
        _buildReportFieldRows(report, const [
          ('Base imponible', ['totalTaxableBase', 'TotalTaxableBase'], true),
          ('Impuestos', ['totalTaxes', 'TotalTaxes'], true),
        ]),
        const Divider(height: 20),
        for (var index = 0; index < taxes.length; index++) ...[
          if (index > 0) const Divider(height: 16),
          _buildReportNamedAmountRow(
            _firstValue(taxes[index], const ['Type', 'TaxType', 'TaxRate']),
            _numericValue(taxes[index], const ['Total', 'TotalAmount']),
            'Base ${_formatAmount(_numericValue(taxes[index], const ['TaxBase', 'Base']))} · Cuota ${_formatAmount(_numericValue(taxes[index], const ['TaxAmount', 'Amount']))}',
          ),
        ],
      ],
    );
  }

  Widget _buildReportOperators(List<Map<String, dynamic>> operators, Object? rawTotals) {
    final totals = _mapValue(rawTotals);
    return Column(
      children: [
        for (var index = 0; index < operators.length; index++) ...[
          if (index > 0) const Divider(height: 16),
          _buildReportNamedAmountRow(
            _firstValue(operators[index], const ['operatorName', 'name', 'label']),
            _numericValue(operators[index], const ['amount', 'totalAmount']),
            'Unidades ${_firstValue(operators[index], const ['units', 'itemCount'])}',
          ),
        ],
        if (totals.isNotEmpty) ...[
          const Divider(height: 20),
          _buildReportNamedAmountRow(
            _firstValue(totals, const ['label', 'description']).isEmpty ? 'Totales' : _firstValue(totals, const ['label', 'description']),
            _numericValue(totals, const ['amount', 'totalAmount']),
            'Unidades ${_firstValue(totals, const ['units', 'itemCount'])}',
          ),
        ],
      ],
    );
  }

  Widget _buildReportCashArqueo(List<Map<String, dynamic>> rows) {
    return Column(
      children: [
        for (var index = 0; index < rows.length; index++) ...[
          if (index > 0) const Divider(height: 16),
          _buildReportNamedAmountRow(
            _firstValue(rows[index], const ['Description', 'description', 'label']),
            _numericValue(rows[index], const ['Amount', 'amount', 'TotalAmount']),
            _firstValue(rows[index], const ['Number', 'number', 'count']),
          ),
        ],
      ],
    );
  }

  Widget _buildReportFieldRows(
    Map<String, dynamic> report,
    List<(String, List<String>, bool)> fields,
  ) {
    return Column(
      children: [
        for (final field in fields)
          if (_firstValue(report, field.$2).isNotEmpty)
            _buildInvoiceKeyValue(
              field.$1,
              field.$3
                  ? _formatAmount(_numericValue(report, field.$2))
                  : _firstValue(report, field.$2),
              emphasized: field.$1 == 'Ventas netas',
            ),
      ],
    );
  }

  Widget _buildReportNamedAmountRow(String label, double amount, String detail) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label.isEmpty ? 'Sin descripción' : label, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (detail.isNotEmpty) Text(detail, style: TextStyle(color: Colors.blueGrey.shade600, fontSize: 12)),
            ],
          ),
        ),
        Text(_formatAmount(amount), style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    );
  }

  List<Map<String, dynamic>> _reportTaxRows(Map<String, dynamic> report) {
    final directRows = _mapListValue(report, const ['taxBreakdown', 'taxesBreakdown']);
    if (directRows.isNotEmpty) return directRows;
    final raw = report['taxBreakdownJson'];
    if (raw is! String || raw.trim().isEmpty) return const <Map<String, dynamic>>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const <Map<String, dynamic>>[];
      return decoded.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList(growable: false);
    } catch (_) {
      return const <Map<String, dynamic>>[];
    }
  }

  Widget _buildReportMetrics(Map<String, dynamic> report) {
    final metrics = [
      ('Ventas netas', _formatAmount(_numericValue(report, const ['netSales', 'totalSales'])), Icons.point_of_sale_outlined, Colors.green.shade700),
      ('Tickets cobrados', _firstValue(report, const ['totalTicketsPaid', 'totalTickets']), Icons.receipt_long_outlined, Colors.blue.shade700),
      ('Artículos', _firstValue(report, const ['totalItemsSold', 'totalDinners']), Icons.shopping_basket_outlined, Colors.orange.shade700),
      ('Devoluciones', _formatAmount(_numericValue(report, const ['totalRefundAmount'])), Icons.undo_outlined, Colors.deepOrange.shade700),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 950 ? 4 : constraints.maxWidth >= 600 ? 2 : 1;
        return GridView.count(
          crossAxisCount: columns,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: columns == 1 ? 5.2 : 2.5,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final metric in metrics) _buildReportMetric(metric.$1, metric.$2, metric.$3, metric.$4),
          ],
        );
      },
    );
  }

  Widget _buildReportMetric(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        border: Border.all(color: color.withValues(alpha: 0.2)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: TextStyle(color: Colors.blueGrey.shade700, fontSize: 12))),
          Text(value.isEmpty ? '-' : value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _mapListValue(Map<String, dynamic> row, List<String> keys) {
    for (final key in keys) {
      final value = row[key];
      if (value is List) {
        return value.whereType<Map>().map((entry) => Map<String, dynamic>.from(entry)).toList(growable: false);
      }
    }
    return const <Map<String, dynamic>>[];
  }

  Widget _buildReportFilters() {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'x', label: Text('Informe X')),
            ButtonSegment(value: 'z', label: Text('Informe Z')),
          ],
          selected: <String>{_reportType},
          onSelectionChanged: (selection) => setState(() => _reportType = selection.first),
        ),
        _dateButton('Desde', _reportStartDate, () => _pickDate(invoice: false, start: true)),
        _dateButton('Hasta', _reportEndDate, () => _pickDate(invoice: false, start: false)),
        SizedBox(
          width: 100,
          child: TextField(
            controller: _reportTurnController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Turno', border: OutlineInputBorder(), isDense: true),
          ),
        ),
        SizedBox(
          width: 150,
          child: TextField(
            controller: _reportTerminalController,
            decoration: const InputDecoration(labelText: 'Terminal', border: OutlineInputBorder(), isDense: true),
          ),
        ),
        SizedBox(
          width: 150,
          child: TextField(
            controller: _reportOperatorController,
            decoration: const InputDecoration(labelText: 'Operario', border: OutlineInputBorder(), isDense: true),
          ),
        ),
        FilledButton.icon(onPressed: _loadReport, icon: const Icon(Icons.assessment_outlined), label: const Text('Generar')),
      ],
    );
  }

  Widget _dateButton(String label, DateTime date, VoidCallback onPressed) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.calendar_today_outlined, size: 17),
      label: Text('$label ${_dateQuery(date)}'),
    );
  }

  Future<void> _showResourceDetail(String resource, dynamic rawId) async {
    final api = _api;
    final id = rawId?.toString().trim() ?? '';
    if (api == null || id.isEmpty) return;
    try {
      final response = await api.get(
        '/$resource/${Uri.encodeComponent(id)}',
        useCachedEtag: false,
      );
      if (!mounted) return;
      if (!response.isSuccess) {
        _showError(_responseMessage(response, 'Unable to load details.'));
        return;
      }
      if (resource == 'menus') {
        await _showMenuAssociationEditor(api, id, response.jsonMap!);
        return;
      }
      if (resource == 'modifiers') {
        await _showModifierItemsEditor(api, id, response.jsonMap!);
        return;
      }
      if (_canWrite(resource)) {
        await _showResourceEditor(resource, id, response.jsonMap!, response.etag);
        return;
      }
      final formatted = const JsonEncoder.withIndent('  ').convert(response.json);
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('${_sections[resource] ?? resource} $id'),
          content: SizedBox(
            width: 720,
            child: SingleChildScrollView(
              child: SelectableText(
                formatted,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) _showError(error.toString());
    }
  }

  Future<void> _showResourceEditor(
    String resource,
    String id,
    Map<String, dynamic> detail,
    String? etag,
  ) async {
    final api = _api;
    if (api == null) return;
    Map<String, List<_RemoteTpvFieldOption>> options = const <String, List<_RemoteTpvFieldOption>>{};
    if (resource == 'departments' || resource == 'articles') {
      try {
        options = await _loadCatalogOptions(api);
      } catch (error) {
        if (mounted) _showError(error.toString());
        return;
      }
    }
    if (!mounted) return;
    final fields = _editorFields(resource, detail, options);
    if (fields.isEmpty) return;
    final payload = await _showRemoteTpvForm(
      context,
      title: 'Edit ${_sections[resource] ?? resource}',
      fields: fields,
    );
    if (payload == null || !mounted) return;
    try {
      final response = await api.request(
        'PUT',
        '/$resource/${Uri.encodeComponent(id)}',
        body: payload,
        ifMatch: etag,
      );
      if (!mounted) return;
      if (!response.isSuccess) {
        _showError(_responseMessage(response, 'Unable to save the item.'));
        return;
      }
      await _loadSection(resource);
      if (!mounted) return;
      _showError('${_sections[resource] ?? resource} updated.');
      if (resource == 'menus' || resource == 'modifiers') {
        final refreshed = await api.get('/$resource/${Uri.encodeComponent(id)}', useCachedEtag: false);
        if (!mounted || !refreshed.isSuccess || refreshed.jsonMap == null) return;
        if (resource == 'menus') {
          await _showMenuAssociationEditor(api, id, refreshed.jsonMap!);
        } else {
          await _showModifierItemsEditor(api, id, refreshed.jsonMap!);
        }
      }
    } catch (error) {
      if (mounted) _showError(error.toString());
    }
  }

  Future<Map<String, List<_RemoteTpvFieldOption>>> _loadCatalogOptions(
    RemoteTpvApiClient api,
  ) async {
    final response = await api.get('/catalog-options', useCachedEtag: false);
    if (!response.isSuccess || response.jsonMap == null) {
      throw StateError(_responseMessage(response, 'Unable to load catalog options.'));
    }
    final options = <String, List<_RemoteTpvFieldOption>>{};
    for (final key in const ['categories', 'taxTypes', 'taxCategories', 'units', 'modifierGroups']) {
      final rawRows = response.jsonMap![key];
      options[key] = rawRows is List
          ? rawRows.whereType<Map>().map(_catalogOptionFromJson).whereType<_RemoteTpvFieldOption>().toList(growable: false)
          : const <_RemoteTpvFieldOption>[];
    }
    return options;
  }

  _RemoteTpvFieldOption? _catalogOptionFromJson(Map row) {
    final value = _intValue(row['id'] ?? row['ID']);
    if (value == null) return null;
    final values = Map<String, dynamic>.from(row);
    final label = _firstValue(values, const ['label', 'description', 'Description', 'name', 'Name']);
    return _RemoteTpvFieldOption(
      value,
      label.isEmpty ? 'ID $value' : label,
      isActive: row['isActive'] != false,
    );
  }

  List<_RemoteTpvFieldOption> _optionsFor(
    Map<String, List<_RemoteTpvFieldOption>> options,
    String key,
    Object? currentValue, {
    String? currentLabel,
  }) {
    final normalizedCurrentValue = _normalizeOptionValue(currentValue);
    final result = List<_RemoteTpvFieldOption>.from(options[key] ?? const <_RemoteTpvFieldOption>[]);
    if (normalizedCurrentValue != null && !result.any((option) => option.value == normalizedCurrentValue)) {
      result.add(_RemoteTpvFieldOption(
        normalizedCurrentValue,
        currentLabel?.trim().isNotEmpty == true ? currentLabel!.trim() : 'ID $currentValue',
        isActive: false,
      ));
    }
    return result;
  }

  Object? _normalizeOptionValue(Object? value) {
    if (value is num) return value.toInt();
    final text = value?.toString().trim() ?? '';
    return int.tryParse(text) ?? (text.isEmpty ? null : value);
  }

  List<_RemoteTpvFieldOption> _categoryOptionsFor(
    Map<String, List<_RemoteTpvFieldOption>> options,
    Object? currentValue, {
    String? currentLabel,
  }) => _optionsFor(options, 'categories', currentValue, currentLabel: currentLabel);

  List<_RemoteTpvField> _editorFields(
    String resource,
    Map<String, dynamic> detail,
    Map<String, List<_RemoteTpvFieldOption>> options,
  ) {
    if (resource == 'departments') {
      return [
        _RemoteTpvField.text('description', 'Descripción', detail['description']),
        _RemoteTpvField.select('articleType', 'Tipo de artículo', detail['articleType'], const [
          _RemoteTpvFieldOption('Product', 'Producto'),
          _RemoteTpvFieldOption('Service', 'Servicio'),
        ]),
        _RemoteTpvField.select('parentCategoryId', 'Categoría padre', detail['parentCategoryId'], _categoryOptionsFor(
          options,
          detail['parentCategoryId'],
          currentLabel: detail['parentCategoryDescription']?.toString(),
        ), section: 'Básico'),
        _RemoteTpvField.select('categoryType', 'Tipo de categoría', detail['categoryType'], const [
          _RemoteTpvFieldOption(0, 'Departamento'),
          _RemoteTpvFieldOption(1, 'Familia'),
          _RemoteTpvFieldOption(2, 'Subdepartamento'),
        ], section: 'Básico'),
        _RemoteTpvField.select('defaultTaxTypeId', 'Tipo de impuesto', detail['defaultTaxTypeId'], _optionsFor(
          options,
          'taxTypes',
          detail['defaultTaxTypeId'],
          currentLabel: detail['defaultTaxTypeName']?.toString(),
        ), section: 'Impuestos', sectionIcon: Icons.receipt_long_outlined),
        _RemoteTpvField.select('defaultUnitId', 'Unidad por defecto', detail['defaultUnitId'], _optionsFor(
          options,
          'units',
          detail['defaultUnitId'],
          currentLabel: detail['defaultUnitName']?.toString(),
        ), section: 'Impuestos', sectionIcon: Icons.receipt_long_outlined),
        _RemoteTpvField.select('articleGroupModifier', 'Grupo de modificadores libres', detail['articleGroupModifier'], _optionsFor(
          options,
          'modifierGroups',
          detail['articleGroupModifier'],
        ), section: 'Opciones'),
        _RemoteTpvField.boolean('isActive', 'Activo', detail['isActive'] ?? !(detail['inactive'] == true)),
        _RemoteTpvField.boolean('stopSales', 'Detener ventas', detail['stopSales']),
        _RemoteTpvField.boolean('isWeb', 'Visible en web', detail['isWeb']),
        _RemoteTpvField.boolean('suppressKitchenPrint', 'No imprimir en cocina', detail['suppressKitchenPrint'], section: 'Impresión', sectionIcon: Icons.print_outlined),
        _RemoteTpvField.boolean('suppressKitchenMonitor', 'No mostrar en KDS', detail['suppressKitchenMonitor'], section: 'KDS', sectionIcon: Icons.monitor_outlined),
      ];
    }
    if (resource == 'articles') {
      return [
        _RemoteTpvField.text('articleId', 'Código de artículo', detail['articleId']),
        _RemoteTpvField.text('productCode', 'Código de producto', detail['productCode']),
        _RemoteTpvField.text('description', 'Descripción', detail['description']),
        _RemoteTpvField.text('longDescription', 'Descripción larga', detail['longDescription'], multiline: true),
        _RemoteTpvField.text('notes', 'Notas', detail['notes'], multiline: true),
        _RemoteTpvField.select('categoryId', 'Categoría', detail['categoryId'], _categoryOptionsFor(options, detail['categoryId'], currentLabel: detail['categoryDescription']?.toString()), section: 'Clasificación', sectionIcon: Icons.category_outlined),
        _RemoteTpvField.select('familyId', 'Familia', detail['familyId'], _categoryOptionsFor(options, detail['familyId']), section: 'Clasificación', sectionIcon: Icons.category_outlined),
        _RemoteTpvField.select('subFamilyId', 'Subfamilia', detail['subFamilyId'], _categoryOptionsFor(options, detail['subFamilyId']), section: 'Clasificación', sectionIcon: Icons.category_outlined),
        _RemoteTpvField.integer('itemType', 'Tipo de artículo', detail['itemType'], section: 'Clasificación', sectionIcon: Icons.category_outlined),
        _RemoteTpvField.select('taxId', 'Impuesto', detail['taxId'], _optionsFor(options, 'taxTypes', detail['taxId']), section: 'Precio e impuestos', sectionIcon: Icons.euro_outlined),
        _RemoteTpvField.select('taxCategoryId', 'Categoría de impuesto', detail['taxCategoryId'], _optionsFor(options, 'taxCategories', detail['taxCategoryId']), section: 'Precio e impuestos', sectionIcon: Icons.euro_outlined),
        _RemoteTpvField.select('unitsId', 'Unidad', detail['unitsId'], _optionsFor(options, 'units', detail['unitsId']), section: 'Precio e impuestos', sectionIcon: Icons.euro_outlined),
        _RemoteTpvField.decimal('weight', 'Peso', detail['weight'], section: 'Precio e impuestos', sectionIcon: Icons.euro_outlined),
        _RemoteTpvField.decimal('costPrice', 'Coste', detail['costPrice'], section: 'Precio e impuestos', sectionIcon: Icons.euro_outlined),
        _RemoteTpvField.decimal('salePrice', 'Precio de venta', detail['salePrice'], section: 'Precio e impuestos', sectionIcon: Icons.euro_outlined),
        _RemoteTpvField.text('barcode', 'Código de barras', detail['barcode'], section: 'EAN', sectionIcon: Icons.qr_code_2_outlined),
        _RemoteTpvField.boolean('isActive', 'Activo', detail['isActive'] ?? !(detail['inactive'] == true)),
        _RemoteTpvField.boolean('stopSales', 'Detener ventas', detail['stopSales']),
        _RemoteTpvField.boolean('isEditable', 'Editable', detail['isEditable']),
        _RemoteTpvField.boolean('isOpenPrice', 'Precio abierto', detail['isOpenPrice']),
        _RemoteTpvField.boolean('visible', 'Visible', detail['visible']),
        _RemoteTpvField.boolean('favorite', 'Favorito', detail['favorite']),
      ];
    }
    if (resource == 'menus') {
      return [
        _RemoteTpvField.integer('menuNo', 'Número de menú', detail['menuNo']),
        _RemoteTpvField.text('description', 'Descripción', detail['description']),
        _RemoteTpvField.integer('productItemId', 'Artículo de producto', detail['productItemId'], section: 'Básico'),
        _RemoteTpvField.boolean('isActive', 'Activo', detail['isActive']),
      ];
    }
    if (resource == 'modifiers') {
      return [
        _RemoteTpvField.text('description', 'Descripción', detail['description']),
        _RemoteTpvField.text('longDescription', 'Descripción larga', detail['longDescription'], multiline: true),
        _RemoteTpvField.boolean('isMandatory', 'Obligatorio', detail['isMandatory']),
        _RemoteTpvField.boolean('allowMultipleSelection', 'Permitir selección múltiple', detail['allowMultipleSelection']),
        _RemoteTpvField.integer('minimumSelections', 'Selecciones mínimas', detail['minimumSelections'], section: 'Opciones'),
        _RemoteTpvField.integer('maximumSelections', 'Selecciones máximas', detail['maximumSelections'], section: 'Opciones'),
        _RemoteTpvField.integer('displayOrder', 'Orden de visualización', detail['displayOrder'], section: 'Opciones'),
        _RemoteTpvField.boolean('isActive', 'Activo', detail['isActive']),
        _RemoteTpvField.boolean('isFreeModifier', 'Modificador gratuito', detail['isFreeModifier']),
        _RemoteTpvField.text('color', 'Color', detail['color'], section: 'Diseño', sectionIcon: Icons.palette_outlined),
      ];
    }
    return const <_RemoteTpvField>[];
  }

  Future<void> _showModifierItemsEditor(
    RemoteTpvApiClient api,
    String groupId,
    Map<String, dynamic> group,
  ) async {
    var items = group['items'] is List
        ? (group['items'] as List)
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList(growable: false)
        : const <Map<String, dynamic>>[];
    if (items.isEmpty) {
      final response = await api.get(
        '/modifiers/${Uri.encodeComponent(groupId)}/items',
        useCachedEtag: false,
      );
      final rawItems = response.jsonMap?['data'];
      if (response.isSuccess && rawItems is List) {
        items = rawItems
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList(growable: false);
      }
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _ModifierItemsDialog(
        api: api,
        groupId: groupId,
        group: group,
        items: items,
        canWrite: _canWrite('modifiers'),
      ),
    );
    await _loadSection('modifiers');
    await _loadSection('modifier-items');
  }

  Future<void> _showModifierItemsForGroup(dynamic rawGroupId) async {
    final api = _api;
    final groupId = rawGroupId?.toString().trim() ?? '';
    if (api == null || groupId.isEmpty) return;
    final response = await api.get(
      '/modifiers/${Uri.encodeComponent(groupId)}',
      useCachedEtag: false,
    );
    if (!mounted) return;
    if (!response.isSuccess || response.jsonMap == null) {
      _showError(_responseMessage(response, 'Unable to load the modifier group.'));
      return;
    }
    await _showModifierItemsEditor(api, groupId, response.jsonMap!);
  }

  Future<void> _showMenuAssociationEditor(
    RemoteTpvApiClient api,
    String menuId,
    Map<String, dynamic> menu,
  ) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _MenuAssociationDialog(
        api: api,
        menuId: menuId,
        menu: menu,
        canWrite: _canWrite('menus'),
      ),
    );
    await _loadSection('menus');
  }

  Future<void> _createResource(String section) async {
    final api = _api;
    if (api == null || section == 'articles' || !_canWrite(section)) return;
    final title = switch (section) {
      'departments' => 'Nuevo departamento',
      'menus' => 'Nuevo menú',
      'modifiers' => 'Nuevo grupo de modificadores',
      _ => 'Nuevo recurso',
    };
    final fields = switch (section) {
      'departments' => <_RemoteTpvField>[
          _RemoteTpvField.text('description', 'Descripción', null),
          _RemoteTpvField.text('articleType', 'Tipo de artículo', null),
          _RemoteTpvField.integer('parentCategoryId', 'Categoría padre', null, section: 'Básico'),
          _RemoteTpvField.integer('categoryType', 'Tipo de categoría', null, section: 'Básico'),
          _RemoteTpvField.integer('defaultTaxTypeId', 'Tipo de impuesto', null, section: 'Impuestos', sectionIcon: Icons.receipt_long_outlined),
          _RemoteTpvField.integer('defaultUnitId', 'Unidad por defecto', null, section: 'Impuestos', sectionIcon: Icons.receipt_long_outlined),
          _RemoteTpvField.boolean('isActive', 'Activo', true),
        ],
      'menus' => <_RemoteTpvField>[
          _RemoteTpvField.integer('menuNo', 'Número de menú', null),
          _RemoteTpvField.text('description', 'Descripción', null),
          _RemoteTpvField.integer('productItemId', 'Artículo de producto', null, section: 'Básico'),
          _RemoteTpvField.boolean('isActive', 'Activo', true),
        ],
      'modifiers' => <_RemoteTpvField>[
          _RemoteTpvField.text('description', 'Descripción', null),
          _RemoteTpvField.text('longDescription', 'Descripción larga', null, multiline: true),
          _RemoteTpvField.boolean('isMandatory', 'Obligatorio', false),
          _RemoteTpvField.boolean('allowMultipleSelection', 'Permitir selección múltiple', false),
          _RemoteTpvField.integer('minimumSelections', 'Selecciones mínimas', null, section: 'Opciones', sectionIcon: Icons.tune_outlined),
          _RemoteTpvField.integer('maximumSelections', 'Selecciones máximas', null, section: 'Opciones', sectionIcon: Icons.tune_outlined),
          _RemoteTpvField.integer('displayOrder', 'Orden de visualización', null, section: 'Opciones', sectionIcon: Icons.tune_outlined),
          _RemoteTpvField.boolean('isActive', 'Activo', true),
          _RemoteTpvField.text('color', 'Color', null, section: 'Diseño', sectionIcon: Icons.palette_outlined),
        ],
      _ => const <_RemoteTpvField>[],
    };
    final payload = await _showRemoteTpvForm(context, title: title, fields: fields);
    if (payload == null || !mounted) return;

    try {
      final response = await api.request(
        'POST',
        '/$section',
        body: payload,
        idempotencyKey: '$section-${DateTime.now().microsecondsSinceEpoch}',
      );
      if (!mounted) return;
      if (!response.isSuccess) {
        _showError(_responseMessage(response, 'Unable to create the item.'));
        return;
      }
      await _loadSection(section);
      if (mounted) _showError('${_sections[section]} creado.');
    } catch (error) {
      if (mounted) _showError(error.toString());
    }
  }

  Future<void> _deleteResource(String section, Map<String, dynamic> row) async {
    final api = _api;
    final id = row['id'] ?? row['ID'];
    if (api == null || id == null || !_canWrite(section)) return;
    final title = _firstValue(row, const ['description', 'Description']);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Eliminar artículo?'),
        content: Text(
          title.isEmpty ? 'Esta acción no se puede deshacer.' : '¿Eliminar "$title"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final response = await api.request(
        'DELETE',
        '/$section/${Uri.encodeComponent(id.toString())}',
      );
      if (!mounted) return;
      if (!response.isSuccess) {
        _showError(_responseMessage(response, 'Unable to delete the item.'));
        return;
      }
      await _loadSection(section);
      if (mounted) _showError('${_sections[section]} deleted.');
    } catch (error) {
      if (mounted) _showError(error.toString());
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_bootstrap == null ? 'Remote TPV' : 'Remote TPV workspace'),
        actions: [
          if (_bootstrap != null)
            IconButton(
              onPressed: _logout,
              tooltip: 'Sign out',
              icon: const Icon(Icons.logout),
            ),
          IconButton(
            onPressed: _loadClients,
            tooltip: 'Refresh clients',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loadingClients) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return _buildMessageState(
        icon: Icons.error_outline,
        title: 'Central is unavailable',
        message: _error!,
        action: FilledButton.icon(
          onPressed: _loadClients,
          icon: const Icon(Icons.refresh),
          label: const Text('Retry'),
        ),
      );
    }
    if (_clients.isEmpty) {
      return _buildMessageState(
        icon: Icons.store_mall_directory_outlined,
        title: 'No active clients',
        message: 'Register and connect a client before opening Remote TPV.',
      );
    }
    if (_bootstrap == null) return _buildLogin();
    return _buildWorkspace();
  }

  Widget _buildLogin() {
    final selectedClient = _selectedClient;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Card(
            elevation: 0,
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.point_of_sale, size: 34),
                  const SizedBox(height: 16),
                  Text(
                    'Connect to a store',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Choose a client and sign in with a Remote TPV account.',
                    style: TextStyle(color: Colors.blueGrey.shade600),
                  ),
                  const SizedBox(height: 24),
                  DropdownButtonFormField<CentralClient>(
                    initialValue: selectedClient,
                    decoration: const InputDecoration(
                      labelText: 'Client',
                      prefixIcon: Icon(Icons.dns_outlined),
                      border: OutlineInputBorder(),
                    ),
                    items: _clients
                        .map(
                          (client) => DropdownMenuItem(
                            value: client,
                            child: Text(client.displayName?.trim().isNotEmpty == true
                                ? client.displayName!.trim()
                                : client.clientId),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: (client) {
                      if (client != null) _selectClient(client);
                    },
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _usernameController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      prefixIcon: Icon(Icons.person_outline),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _passwordController,
                    obscureText: true,
                    onSubmitted: (_) => _login(),
                    decoration: const InputDecoration(
                      labelText: 'Password',
                      prefixIcon: Icon(Icons.lock_outline),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (_storeOptions.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: _storeId,
                      decoration: const InputDecoration(
                        labelText: 'Store',
                        prefixIcon: Icon(Icons.store_outlined),
                        border: OutlineInputBorder(),
                      ),
                      items: _storeOptions
                          .map((store) => DropdownMenuItem(
                                value: store,
                                child: Text(store),
                              ))
                          .toList(growable: false),
                      onChanged: (store) => setState(() => _storeId = store),
                    ),
                  ],
                  if (_loginError != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _loginError!,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _loggingIn ? null : _login,
                      icon: _loggingIn
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.login),
                      label: Text(_loggingIn ? 'Connecting...' : 'Connect'),
                    ),
                  ),
                  if (selectedClient != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      '${selectedClient.clientId}  ·  port ${selectedClient.port}',
                      style: TextStyle(
                        color: Colors.blueGrey.shade500,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWorkspace() {
    final client = _selectedClient!;
    final storeId = _storeId ?? _bootstrap?['storeId']?.toString() ?? '';
    return DefaultTabController(
      length: _sections.length,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 16),
            color: Colors.blueGrey.shade50,
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _workspaceChip(Icons.dns_outlined, client.clientId),
                _workspaceChip(Icons.store_outlined, storeId),
                _workspaceChip(
                  Icons.verified_user_outlined,
                  _bootstrap?['user']?['displayName']?.toString() ?? 'Signed in',
                ),
              ],
            ),
          ),
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              onTap: (index) {
                final section = _sections.keys.elementAt(index);
                setState(() => _selectedSection = section);
                _loadSection(section);
              },
              tabs: _sections.values.map((title) => Tab(text: title)).toList(),
            ),
          ),
          Expanded(child: _buildSection(_selectedSection)),
        ],
      ),
    );
  }

  Widget _buildSection(String section) {
    if (section == 'table-state') return _buildTableStateSection();
    if (section == 'invoices') return _buildInvoicesSection();
    if (section == 'reports') return _buildReportsSection();
    if (section == 'modifiers') return _buildModifierGroupsSection();
    if (section == 'modifier-items') return _buildModifierItemsSection();
    final rows = _collections[section];
    final isLoading = _loadingSections.contains(section);
    return RefreshIndicator(
      onRefresh: () => _loadSection(section),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _sections[section] ?? section,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (section != 'articles' && _canWrite(section))
                FilledButton.icon(
                  onPressed: () => _createResource(section),
                  icon: const Icon(Icons.add),
                  label: const Text('New'),
                ),
              if (rows != null)
                Text(
                  '${rows.length} loaded',
                  style: TextStyle(color: Colors.blueGrey.shade600),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (isLoading)
            const LinearProgressIndicator()
          else if (rows == null || rows.isEmpty)
            _buildEmptyCollection(section)
          else
            _buildRows(section, rows),
        ],
      ),
    );
  }

  Widget _buildModifierGroupsSection() {
    if (!_canRead('modifiers')) {
      return _buildMessageState(
        icon: Icons.tune_outlined,
        title: 'Acceso a grupos de modificadores no disponible',
        message: 'Esta cuenta de Remote TPV no tiene permiso para consultar grupos de modificadores.',
      );
    }
    final rows = _collections['modifiers'];
    final isLoading = _loadingSections.contains('modifiers');
    return RefreshIndicator(
      onRefresh: _loadModifierGroups,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          Row(
            children: [
              Expanded(child: Text('Grupos de modificadores', style: Theme.of(context).textTheme.titleLarge)),
              IconButton(
                onPressed: isLoading ? null : _loadModifierGroups,
                tooltip: 'Actualizar grupos de modificadores',
                icon: const Icon(Icons.refresh),
              ),
              if (rows != null)
                Text('${rows.length} cargados', style: TextStyle(color: Colors.blueGrey.shade600)),
            ],
          ),
          const SizedBox(height: 14),
          if (isLoading)
            const LinearProgressIndicator()
          else if (rows == null || rows.isEmpty)
            _buildEmptyCollection('modifiers')
          else
            _buildRows('modifiers', rows),
        ],
      ),
    );
  }

  Widget _buildModifierItemsSection() {
    if (!_canRead('modifier-items')) {
      return _buildMessageState(
        icon: Icons.tune_outlined,
        title: 'Acceso a modificadores no disponible',
        message: 'Esta cuenta de Remote TPV no tiene permiso para consultar modificadores.',
      );
    }
    final rows = _collections['modifier-items'];
    final isLoading = _loadingSections.contains('modifier-items');
    return RefreshIndicator(
      onRefresh: _loadModifierItems,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          Row(
            children: [
              Expanded(child: Text('Modificadores', style: Theme.of(context).textTheme.titleLarge)),
              IconButton(
                onPressed: isLoading ? null : _loadModifierItems,
                tooltip: 'Actualizar modificadores',
                icon: const Icon(Icons.refresh),
              ),
              if (rows != null)
                Text('${rows.length} cargados', style: TextStyle(color: Colors.blueGrey.shade600)),
            ],
          ),
          const SizedBox(height: 14),
          if (isLoading)
            const LinearProgressIndicator()
          else if (rows == null || rows.isEmpty)
            _buildEmptyCollection('modifier-items')
          else
            _buildModifierItemRows(rows),
        ],
      ),
    );
  }

  Widget _buildModifierItemRows(List<Map<String, dynamic>> rows) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.blueGrey.shade100),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          for (var index = 0; index < rows.length; index++) ...[
            if (index > 0) const Divider(height: 1),
            _buildModifierItemRow(rows[index]),
          ],
        ],
      ),
    );
  }

  Widget _buildModifierItemRow(Map<String, dynamic> row) {
    final itemId = row['id'] ?? row['ID'];
    final groupId = row['groupId'] ?? row['ArticleGroupModifierId'];
    final description = _firstValue(row, const ['description', 'Description']);
    final groupDescription = _firstValue(row, const ['groupDescription', 'groupName']);
    final groupLabel = groupDescription.isEmpty ? 'Grupo ${groupId ?? '?'}' : groupDescription;
    final active = row['isActive'] != false;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
        child: Text((row['itemNo'] ?? itemId ?? '?').toString()),
      ),
      title: Text(description.isEmpty ? 'Sin descripción' : description),
      subtitle: Text(
        '$groupLabel · Precio extra ${_formatAmount(_numericValue(row, const ['extraPrice', 'ExtraPrice']))} · ${active ? 'Activo' : 'Inactivo'}',
      ),
      trailing: const Icon(Icons.open_in_new),
      onTap: groupId == null ? null : () => _showModifierItemsForGroup(groupId),
    );
  }

  Widget _buildRows(String section, List<Map<String, dynamic>> rows) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.blueGrey.shade100),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          for (var index = 0; index < rows.length; index++) ...[
            if (index > 0) const Divider(height: 1),
            _buildRow(section, rows[index]),
          ],
        ],
      ),
    );
  }

  Widget _buildRow(String section, Map<String, dynamic> row) {
    final id = row['id'] ?? row['ID'];
    final title = _firstValue(row, const [
      'description',
      'Description',
      'name',
      'Name',
      'articleId',
      'ArticleId',
    ]);
    final secondary = _firstValue(row, const [
      'productCode',
      'groupNo',
      'menuNo',
      'categoryDescription',
      'itemCount',
    ]);
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
        child: Text(id?.toString() ?? '?'),
      ),
      title: Text(title.isEmpty ? 'Unnamed item' : title),
      subtitle: secondary.isEmpty ? null : Text(secondary),
      trailing: PopupMenuButton<String>(
        tooltip: 'Resource actions',
        onSelected: (action) {
          if (action == 'delete') {
            _deleteResource(section, row);
          } else if (action == 'edit-parent') {
            if (id != null) _editParentResource(section, id);
          } else if (id != null) {
            _showResourceDetail(section, id);
          }
        },
        itemBuilder: (context) => [
          const PopupMenuItem(
            value: 'view',
            child: ListTile(
              leading: Icon(Icons.open_in_new),
              title: Text('View details'),
              contentPadding: EdgeInsets.zero,
              dense: true,
            ),
          ),
          if ((section == 'menus' || section == 'modifiers') && _canWrite(section))
            PopupMenuItem(
              value: 'edit-parent',
              child: ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: Text(section == 'menus' ? 'Editar menú' : 'Editar grupo'),
                contentPadding: EdgeInsets.zero,
                dense: true,
              ),
            ),
          if (_canWrite(section))
            const PopupMenuItem(
              value: 'delete',
              child: ListTile(
                leading: Icon(Icons.delete_outline),
                title: Text('Delete'),
                contentPadding: EdgeInsets.zero,
                dense: true,
              ),
            ),
        ],
      ),
      onTap: id == null ? null : () => _showResourceDetail(section, id),
    );
  }

  Future<void> _editParentResource(String resource, dynamic rawId) async {
    final api = _api;
    final id = rawId?.toString().trim() ?? '';
    if (api == null || id.isEmpty) return;
    final response = await api.get(
      '/$resource/${Uri.encodeComponent(id)}',
      useCachedEtag: false,
    );
    if (!mounted) return;
    if (!response.isSuccess || response.jsonMap == null) {
      _showError(_responseMessage(response, 'Unable to load details.'));
      return;
    }
    await _showResourceEditor(resource, id, response.jsonMap!, response.etag);
  }

  Widget _buildEmptyCollection(String section) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Icon(Icons.inbox_outlined, size: 48, color: Colors.blueGrey.shade300),
          const SizedBox(height: 12),
          Text('No ${_sections[section]?.toLowerCase() ?? section} found.'),
        ],
      ),
    );
  }

  Widget _buildMessageState({
    required IconData icon,
    required String title,
    required String message,
    Widget? action,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 58, color: Colors.blueGrey.shade300),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.blueGrey.shade600),
            ),
            if (action != null) ...[
              const SizedBox(height: 20),
              action,
            ],
          ],
        ),
      ),
    );
  }

  Widget _workspaceChip(IconData icon, String label) {
    return Chip(
      avatar: Icon(icon, size: 17),
      label: Text(label),
      visualDensity: VisualDensity.compact,
    );
  }

  String _firstValue(Map<String, dynamic> row, List<String> keys) {
    for (final key in keys) {
      final value = row[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  double _numericValue(Map<String, dynamic> row, List<String> keys) {
    for (final key in keys) {
      final value = row[key];
      if (value is num) return value.toDouble();
      final parsed = double.tryParse(value?.toString().trim().replaceAll(',', '.') ?? '');
      if (parsed != null && parsed.isFinite) return parsed;
    }
    return 0;
  }

  String _formatAmount(double amount) => '${amount.toStringAsFixed(2)} €';

  String _invoiceStatusLabel(String value) {
    switch (value.trim().toLowerCase()) {
      case '0':
      case 'proforma':
        return 'Proforma';
      case '1':
      case 'issued':
      case 'emitida':
        return 'Emitida';
      case '2':
      case 'paid':
      case 'paidout':
      case 'cobrada':
        return 'Cobrada';
      case '3':
      case 'refunded':
      case 'devuelta':
        return 'Devuelta';
      case '4':
      case 'anulled':
      case 'annulled':
      case 'anulada':
        return 'Anulada';
      case 'refundpartial':
        return 'Devolución parcial';
      case 'refundtotal':
        return 'Devolución total';
      case 'substituted':
        return 'Sustituida';
      default:
        return value;
    }
  }

  Color _invoiceStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'cobrada':
      case 'emitida':
        return Colors.green.shade700;
      case 'proforma':
        return Colors.blue.shade700;
      case 'devuelta':
      case 'devolución parcial':
      case 'devolución total':
        return Colors.deepOrange.shade700;
      case 'anulada':
        return Colors.red.shade700;
      default:
        return Colors.blueGrey.shade700;
    }
  }

  List<String> _storeIdsFrom(Object? rawStores) {
    if (rawStores is! List) return <String>[];
    return rawStores
        .map((store) {
          if (store is Map) return store['storeId']?.toString().trim() ?? '';
          return store?.toString().trim() ?? '';
        })
        .where((storeId) => storeId.isNotEmpty)
        .toSet()
        .toList(growable: false);
  }

  String _responseMessage(RemoteTpvApiResponse response, String fallback) {
    final error = response.jsonMap?['error'];
    if (error is Map) {
      final message = error['message']?.toString().trim();
      if (message != null && message.isNotEmpty) return message;
    }
    return fallback;
  }

  String _dateQuery(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  int? _intValue(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString().trim() ?? '');
  }

  bool _canRead(String section) {
    final resources = _bootstrap?['capabilities']?['resources'];
    if (resources is! Map) return false;
    final keys = section == 'table-state'
        ? const ['table-state', 'tables']
        : section == 'departments' || section == 'articles'
        ? const ['catalog']
      : section == 'modifier-items'
      ? const ['modifiers']
        : <String>[section];
    for (final key in keys) {
      final actions = resources[key];
      if (actions is List && actions.any((action) => action.toString() == 'read')) {
        return true;
      }
    }
    return false;
  }

  bool _canWrite(String section) {
    final resources = _bootstrap?['capabilities']?['resources'];
    if (resources is! Map) return false;
    final resourceKey = section == 'departments' || section == 'articles'
        ? 'catalog'
      : section == 'modifier-items'
      ? 'modifiers'
        : section;
    final actions = resources[resourceKey];
    return actions is List && actions.any((action) => action.toString() == 'write');
  }
}

enum _RemoteTpvFieldKind { text, integer, decimal, boolean, select }

class _RemoteTpvNoSelection {
  const _RemoteTpvNoSelection();
}

const _remoteTpvNoSelection = _RemoteTpvNoSelection();

class _RemoteTpvFieldOption {
  final Object? value;
  final String label;
  final bool isActive;

  const _RemoteTpvFieldOption(
    this.value,
    this.label, {
    this.isActive = true,
  });
}

class _RemoteTpvField {
  final String key;
  final String label;
  final _RemoteTpvFieldKind kind;
  final Object? initialValue;
  final bool multiline;
  final String section;
  final IconData sectionIcon;
  final List<_RemoteTpvFieldOption> options;
  final bool allowNull;

  const _RemoteTpvField._({
    required this.key,
    required this.label,
    required this.kind,
    this.initialValue,
    this.multiline = false,
    this.section = 'Básico',
    this.sectionIcon = Icons.info_outline,
    this.options = const <_RemoteTpvFieldOption>[],
    this.allowNull = false,
  });

  factory _RemoteTpvField.text(
    String key,
    String label,
    Object? initialValue, {
    bool multiline = false,
    String section = 'Básico',
    IconData sectionIcon = Icons.info_outline,
  }) => _RemoteTpvField._(
    key: key,
    label: label,
    kind: _RemoteTpvFieldKind.text,
    initialValue: initialValue,
    multiline: multiline,
    section: section,
    sectionIcon: sectionIcon,
  );

  factory _RemoteTpvField.integer(
    String key,
    String label,
    Object? initialValue, {
    String section = 'Básico',
    IconData sectionIcon = Icons.info_outline,
  }) => _RemoteTpvField._(
    key: key,
    label: label,
    kind: _RemoteTpvFieldKind.integer,
    initialValue: initialValue,
    section: section,
    sectionIcon: sectionIcon,
  );

  factory _RemoteTpvField.decimal(
    String key,
    String label,
    Object? initialValue, {
    String section = 'Básico',
    IconData sectionIcon = Icons.info_outline,
  }) => _RemoteTpvField._(
    key: key,
    label: label,
    kind: _RemoteTpvFieldKind.decimal,
    initialValue: initialValue,
    section: section,
    sectionIcon: sectionIcon,
  );

  factory _RemoteTpvField.boolean(
    String key,
    String label,
    Object? initialValue, {
    String section = 'Opciones',
    IconData sectionIcon = Icons.toggle_on_outlined,
  }) => _RemoteTpvField._(
    key: key,
    label: label,
    kind: _RemoteTpvFieldKind.boolean,
    initialValue: initialValue,
    section: section,
    sectionIcon: sectionIcon,
  );

  factory _RemoteTpvField.select(
    String key,
    String label,
    Object? initialValue,
    List<_RemoteTpvFieldOption> options, {
    String section = 'Básico',
    IconData sectionIcon = Icons.info_outline,
    bool allowNull = true,
  }) => _RemoteTpvField._(
    key: key,
    label: label,
    kind: _RemoteTpvFieldKind.select,
    initialValue: initialValue,
    section: section,
    sectionIcon: sectionIcon,
    options: options,
    allowNull: allowNull,
  );
}

Future<Map<String, dynamic>?> _showRemoteTpvForm(
  BuildContext context, {
  required String title,
  required List<_RemoteTpvField> fields,
}) {
  return showGeneralDialog<Map<String, dynamic>>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close editor',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (context, animation, secondaryAnimation) =>
        _RemoteTpvFormDialog(title: title, fields: fields),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curve = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return Stack(
        children: [
          FadeTransition(
            opacity: curve,
            child: Container(color: Colors.black.withValues(alpha: 0.4)),
          ),
          SlideTransition(
            position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero).animate(curve),
            child: child,
          ),
        ],
      );
    },
  );
}

class _RemoteTpvFormDialog extends StatefulWidget {
  final String title;
  final List<_RemoteTpvField> fields;

  const _RemoteTpvFormDialog({required this.title, required this.fields});

  @override
  State<_RemoteTpvFormDialog> createState() => _RemoteTpvFormDialogState();
}

class _RemoteTpvFormDialogState extends State<_RemoteTpvFormDialog> {
  final Map<String, TextEditingController> _controllers = <String, TextEditingController>{};
  final Map<String, bool> _booleans = <String, bool>{};
  final Map<String, Object> _selections = <String, Object>{};
  final ScrollController _scrollController = ScrollController();
  final Map<String, GlobalKey> _sectionKeys = <String, GlobalKey>{};
  late final List<String> _sections;
  String? _activeSection;
  String? _error;

  @override
  void initState() {
    super.initState();
    _sections = <String>[];
    for (final field in widget.fields) {
      if (!_sections.contains(field.section)) {
        _sections.add(field.section);
        _sectionKeys[field.section] = GlobalKey();
      }
      if (field.kind == _RemoteTpvFieldKind.boolean) {
        _booleans[field.key] = _asBool(field.initialValue);
      } else if (field.kind == _RemoteTpvFieldKind.select) {
        final initialValue = _asOptionValue(field.initialValue);
        if (initialValue == null && field.allowNull) {
          _selections[field.key] = _remoteTpvNoSelection;
        } else if (initialValue != null) {
          _selections[field.key] = initialValue;
        }
      } else {
        _controllers[field.key] = TextEditingController(text: _asText(field.initialValue));
      }
    }
    _activeSection = _sections.isEmpty ? null : _sections.first;
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToSection(String section) {
    final key = _sectionKeys[section];
    if (key?.currentContext == null) return;
    setState(() => _activeSection = section);
    Scrollable.ensureVisible(
      key!.currentContext!,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _submit() {
    final payload = <String, dynamic>{};
    for (final field in widget.fields) {
      if (field.kind == _RemoteTpvFieldKind.boolean) {
        payload[field.key] = _booleans[field.key] ?? false;
        continue;
      }
      if (field.kind == _RemoteTpvFieldKind.select) {
        final value = _selections[field.key];
        payload[field.key] = identical(value, _remoteTpvNoSelection) ? null : value;
        continue;
      }
      final value = _controllers[field.key]?.text.trim() ?? '';
      if (field.kind == _RemoteTpvFieldKind.text) {
        payload[field.key] = value.isEmpty ? null : value;
      } else if (field.kind == _RemoteTpvFieldKind.integer) {
        if (value.isEmpty) {
          payload[field.key] = null;
        } else {
          final parsed = int.tryParse(value);
          if (parsed == null) {
            setState(() => _error = '${field.label} must be a whole number.');
            return;
          }
          payload[field.key] = parsed;
        }
      } else {
        if (value.isEmpty) {
          payload[field.key] = null;
        } else {
          final parsed = double.tryParse(value.replaceAll(',', '.'));
          if (parsed == null || !parsed.isFinite) {
            setState(() => _error = '${field.label} must be a valid number.');
            return;
          }
          payload[field.key] = parsed;
        }
      }
    }
    final description = payload['description'];
    if (description is String && description.trim().isEmpty) {
      setState(() => _error = 'Description is required.');
      return;
    }
    Navigator.of(context).pop(payload);
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final panelWidth = screenSize.width < 600
        ? screenSize.width
        : screenSize.width > 1200
        ? 620.0
        : screenSize.width * 0.48;
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(onTap: () => Navigator.of(context).pop()),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: EdgeInsets.only(top: topInset),
              child: SizedBox(
                width: panelWidth,
                height: screenSize.height - topInset,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.22),
                        blurRadius: 24,
                        offset: const Offset(-4, 0),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      _buildHeader(colorScheme),
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildSectionRail(colorScheme),
                            Expanded(
                              child: SingleChildScrollView(
                                controller: _scrollController,
                                padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    for (final section in _sections) _buildSection(section, colorScheme),
                                    if (_error != null) ...[
                                      const SizedBox(height: 8),
                                      Text(_error!, style: TextStyle(color: colorScheme.error)),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _buildFooter(colorScheme),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(bottom: BorderSide(color: colorScheme.outlineVariant)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Icon(Icons.edit_outlined, color: colorScheme.primary, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
                      widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            tooltip: 'Cerrar',
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionRail(ColorScheme colorScheme) {
    return Container(
      width: 64,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        border: Border(right: BorderSide(color: colorScheme.outlineVariant)),
      ),
      child: SingleChildScrollView(
        child: Column(
          children: [
            for (final section in _sections)
              InkWell(
                onTap: () => _scrollToSection(section),
                child: Container(
                  width: 64,
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                  decoration: BoxDecoration(
                    color: section == _activeSection ? colorScheme.primary.withValues(alpha: 0.08) : null,
                    border: Border(right: BorderSide(color: section == _activeSection ? colorScheme.primary : Colors.transparent, width: 3)),
                  ),
                  child: Column(
                    children: [
                      Icon(_sectionIcon(section), size: 21, color: section == _activeSection ? colorScheme.primary : colorScheme.onSurfaceVariant),
                      const SizedBox(height: 4),
                      Text(
                        section,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: section == _activeSection ? colorScheme.primary : colorScheme.onSurfaceVariant,
                          fontWeight: section == _activeSection ? FontWeight.w600 : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String section, ColorScheme colorScheme) {
    final fields = widget.fields.where((field) => field.section == section).toList(growable: false);
    return Padding(
      key: _sectionKeys[section],
      padding: const EdgeInsets.only(bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(_sectionIcon(section), size: 20, color: colorScheme.primary),
              const SizedBox(width: 8),
              Text(section, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 16),
          for (final field in fields) _buildField(field, colorScheme),
        ],
      ),
    );
  }

  IconData _sectionIcon(String section) {
    for (final field in widget.fields) {
      if (field.section == section) return field.sectionIcon;
    }
    return Icons.info_outline;
  }

  Widget _buildFooter(ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.save_outlined),
              label: const Text('Guardar'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildField(_RemoteTpvField field, ColorScheme colorScheme) {
    if (field.kind == _RemoteTpvFieldKind.boolean) {
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Row(
          children: [
            Icon(Icons.toggle_on_outlined, size: 20, color: colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(child: Text(field.label, style: const TextStyle(fontWeight: FontWeight.w600))),
            Switch(
              value: _booleans[field.key] ?? false,
              onChanged: (value) => setState(() => _booleans[field.key] = value),
            ),
          ],
        ),
      );
    }
    if (field.kind == _RemoteTpvFieldKind.select) {
      final options = <_RemoteTpvFieldOption>[
        if (field.allowNull)
          const _RemoteTpvFieldOption(_remoteTpvNoSelection, 'Sin asignar'),
        ...field.options,
      ];
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DropdownButtonFormField<Object>(
          initialValue: _selections[field.key],
          items: options
              .map(
                (option) => DropdownMenuItem<Object>(
                  value: option.value,
                  child: Text(
                    option.isActive ? option.label : '${option.label} (inactivo)',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(growable: false),
          onChanged: options.isEmpty
              ? null
              : (value) {
                  if (value == null) return;
                  setState(() => _selections[field.key] = value);
                },
          decoration: InputDecoration(
            labelText: field.label,
            filled: true,
            fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.22),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: colorScheme.outlineVariant),
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: _controllers[field.key],
        maxLines: field.multiline ? 4 : 1,
        keyboardType: field.kind == _RemoteTpvFieldKind.integer
            ? TextInputType.number
            : field.kind == _RemoteTpvFieldKind.decimal
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: field.label,
          filled: true,
          fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.22),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: colorScheme.outlineVariant),
          ),
        ),
      ),
    );
  }

  String _asText(Object? value) => value?.toString() ?? '';

  Object? _asOptionValue(Object? value) {
    if (value is num) return value.toInt();
    final text = value?.toString().trim() ?? '';
    return int.tryParse(text) ?? (text.isEmpty ? null : value);
  }

  bool _asBool(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    return value?.toString().toLowerCase() == 'true';
  }
}

class _ModifierItemsDialog extends StatefulWidget {
  final RemoteTpvApiClient api;
  final String groupId;
  final Map<String, dynamic> group;
  final List<Map<String, dynamic>> items;
  final bool canWrite;

  const _ModifierItemsDialog({
    required this.api,
    required this.groupId,
    required this.group,
    required this.items,
    required this.canWrite,
  });

  @override
  State<_ModifierItemsDialog> createState() => _ModifierItemsDialogState();
}

class _ModifierItemsDialogState extends State<_ModifierItemsDialog> {
  late List<Map<String, dynamic>> _items;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _items = widget.items.map((item) => Map<String, dynamic>.from(item)).toList(growable: true);
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await widget.api.get('/modifiers/${Uri.encodeComponent(widget.groupId)}', useCachedEtag: false);
      if (!mounted) return;
      if (!response.isSuccess || response.jsonMap == null) {
        throw StateError(_dialogResponseMessage(response, 'Unable to refresh modifier items.'));
      }
      final rawItems = response.jsonMap!['items'];
      setState(() {
        _items = rawItems is List
            ? rawItems.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList(growable: true)
            : <Map<String, dynamic>>[];
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _editItem([Map<String, dynamic>? item]) async {
    if (!widget.canWrite) return;
    final isNew = item == null;
    final fields = [
      _RemoteTpvField.integer('itemNo', 'Número de opción', item?['itemNo']),
      _RemoteTpvField.text('description', 'Descripción', item?['description']),
      _RemoteTpvField.text('longDescription', 'Descripción larga', item?['longDescription'], multiline: true),
      _RemoteTpvField.text('notes', 'Notas', item?['notes'], multiline: true, section: 'Opciones', sectionIcon: Icons.tune_outlined),
      _RemoteTpvField.decimal('extraPrice', 'Precio extra', item?['extraPrice'], section: 'Precio', sectionIcon: Icons.euro_outlined),
      _RemoteTpvField.integer('displayOrder', 'Orden de visualización', item?['displayOrder'], section: 'Opciones', sectionIcon: Icons.tune_outlined),
      _RemoteTpvField.boolean('isDefault', 'Opción por defecto', item?['isDefault']),
      _RemoteTpvField.boolean('isActive', 'Activo', item?['isActive'] ?? true),
      _RemoteTpvField.boolean('isAvailable', 'Disponible', item?['isAvailable'] ?? true),
      _RemoteTpvField.integer('linkedArticleId', 'Artículo vinculado', item?['linkedArticleId'], section: 'Vinculación', sectionIcon: Icons.link_outlined),
      _RemoteTpvField.text('color', 'Color', item?['color'], section: 'Diseño', sectionIcon: Icons.palette_outlined),
      _RemoteTpvField.integer('modifierType', 'Tipo de modificador', item?['modifierType'], section: 'Opciones', sectionIcon: Icons.tune_outlined),
    ];
    final payload = await _showRemoteTpvForm(
      context,
      title: '${isNew ? 'Nueva' : 'Editar'} opción de modificador',
      fields: fields,
    );
    if (payload == null || !mounted) return;
    try {
      String? etag;
      String path;
      if (isNew) {
        path = '/modifiers/${Uri.encodeComponent(widget.groupId)}/items';
      } else {
        final itemId = item['id'] ?? item['ID'];
        if (itemId == null) return;
        path = '/modifiers/${Uri.encodeComponent(widget.groupId)}/items/${Uri.encodeComponent(itemId.toString())}';
        final current = await widget.api.get(path, useCachedEtag: false);
        etag = current.etag;
      }
      final response = await widget.api.request(isNew ? 'POST' : 'PUT', path, body: payload, ifMatch: etag);
      if (!mounted) return;
      if (!response.isSuccess) {
        setState(() => _error = _dialogResponseMessage(response, 'Unable to save the modifier item.'));
        return;
      }
      await _reload();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _deleteItem(Map<String, dynamic> item) async {
    if (!widget.canWrite) return;
    final itemId = item['id'] ?? item['ID'];
    if (itemId == null) return;
    final description = item['description']?.toString().trim() ?? 'this modifier item';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete modifier item?'),
        content: Text('Delete "$description"?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final response = await widget.api.request(
        'DELETE',
        '/modifiers/${Uri.encodeComponent(widget.groupId)}/items/${Uri.encodeComponent(itemId.toString())}',
      );
      if (!mounted) return;
      if (!response.isSuccess) {
        setState(() => _error = _dialogResponseMessage(response, 'Unable to delete the modifier item.'));
        return;
      }
      await _reload();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final groupName = widget.group['description']?.toString().trim() ?? 'Grupo de modificadores';
    final size = MediaQuery.sizeOf(context);
    final colorScheme = Theme.of(context).colorScheme;
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: size.width < 800 ? size.width - 24 : 760,
        height: size.height < 700 ? size.height - 24 : 620,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: colorScheme.outlineVariant)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: colorScheme.outlineVariant),
                    ),
                    child: Icon(Icons.tune_outlined, color: colorScheme.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Opciones del modificador', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                        Text(groupName, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  if (_loading) const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                  if (widget.canWrite)
                    IconButton(onPressed: _loading ? null : () => _editItem(), tooltip: 'Nueva opción', icon: const Icon(Icons.add)),
                  IconButton(onPressed: () => Navigator.of(context).pop(), tooltip: 'Cerrar', icon: const Icon(Icons.close)),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(widget.canWrite ? 'Gestiona las opciones que ofrece este grupo.' : 'Este grupo de modificadores es de solo lectura.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant)),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Text(_error!, style: TextStyle(color: colorScheme.error), maxLines: 2, overflow: TextOverflow.ellipsis),
                    ],
                    const SizedBox(height: 14),
                    Expanded(
                      child: _loading
                          ? const Center(child: CircularProgressIndicator())
                          : _items.isEmpty
                          ? Center(child: Text('No hay opciones en este grupo.', style: TextStyle(color: colorScheme.onSurfaceVariant)))
                          : ListView.separated(
                              itemCount: _items.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 8),
                              itemBuilder: (context, index) {
                                final item = _items[index];
                                final itemId = item['id'] ?? item['ID'];
                                final active = item['isActive'] != false;
                                return Container(
                                  decoration: BoxDecoration(
                                    color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: colorScheme.outlineVariant),
                                  ),
                                  child: ListTile(
                                    dense: true,
                                    leading: CircleAvatar(
                                      radius: 17,
                                      backgroundColor: colorScheme.primaryContainer,
                                      foregroundColor: colorScheme.onPrimaryContainer,
                                      child: Text('${item['itemNo'] ?? itemId ?? '?'}'),
                                    ),
                                    title: Text(item['description']?.toString() ?? 'Sin descripción'),
                                    subtitle: Text('Precio extra ${item['extraPrice'] ?? 0} · ${active ? 'Activo' : 'Inactivo'}'),
                                    trailing: widget.canWrite
                                        ? Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(onPressed: () => _editItem(item), tooltip: 'Editar opción', icon: const Icon(Icons.edit_outlined, size: 19)),
                                              IconButton(onPressed: () => _deleteItem(item), tooltip: 'Eliminar opción', icon: Icon(Icons.delete_outline, size: 19, color: colorScheme.error)),
                                            ],
                                          )
                                        : null,
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
              ),
              child: Row(
                children: [
                  const Spacer(),
                  FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Listo')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _dialogResponseMessage(RemoteTpvApiResponse response, String fallback) {
  final error = response.jsonMap?['error'];
  if (error is Map) {
    final message = error['message']?.toString().trim();
    if (message != null && message.isNotEmpty) return message;
  }
  return fallback;
}

class _MenuAssociationDialog extends StatefulWidget {
  final RemoteTpvApiClient api;
  final String menuId;
  final Map<String, dynamic> menu;
  final bool canWrite;

  const _MenuAssociationDialog({
    required this.api,
    required this.menuId,
    required this.menu,
    required this.canWrite,
  });

  @override
  State<_MenuAssociationDialog> createState() => _MenuAssociationDialogState();
}

class _MenuAssociationDialogState extends State<_MenuAssociationDialog> {
  late List<Map<String, dynamic>> _platesData;
  int? _selectedPlateIndex;
  String? _selectedItemId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _platesData = _toMaps(widget.menu['menuPlates'] ?? widget.menu['plates']);
    if (_plates.isNotEmpty) {
      _selectedPlateIndex = 0;
      final firstItems = _items(_plates.first);
      _selectedItemId = firstItems.isEmpty ? null : _id(firstItems.first);
    }
  }

  List<Map<String, dynamic>> get _plates {
    return _platesData;
  }

  List<Map<String, dynamic>> _toMaps(Object? raw) {
    if (raw is! List) return <Map<String, dynamic>>[];
    return raw.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList(growable: true);
  }

  List<Map<String, dynamic>> _items(Map<String, dynamic> plate) {
    final raw = plate['items'] ?? plate['menuItems'];
    if (raw is! List) return const <Map<String, dynamic>>[];
    return raw
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  String _id(Map<String, dynamic> row) =>
      (row['id'] ?? row['ID'])?.toString().trim() ?? '';

  int? _intValue(Object? value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString().trim() ?? '');
  }

  double? _doubleValue(Object? value) {
    if (value is num) return value.toDouble();
    final parsed = double.tryParse(value?.toString().trim().replaceAll(',', '.') ?? '');
    return parsed != null && parsed.isFinite ? parsed : null;
  }

  int? _productItemId(Map<String, dynamic> row) {
    final direct = _intValue(row['productItemId'] ?? row['ProductItemId'] ?? row['ProductItem']);
    if (direct != null) return direct;
    final productItem = row['productItem'];
    if (productItem is Map) {
      return _intValue(productItem['id'] ?? productItem['ID']);
    }
    return null;
  }

  String _description(Map<String, dynamic> row) =>
      (row['description'] ?? row['Description'] ?? 'Unnamed').toString();

  String _firstValue(Map<String, dynamic> row, List<String> keys) {
    for (final key in keys) {
      final value = row[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  Map<String, dynamic>? get _selectedPlate {
    final index = _selectedPlateIndex;
    if (index == null || index < 0 || index >= _plates.length) return null;
    return _plates[index];
  }

  Map<String, dynamic>? get _selectedItem {
    final plate = _selectedPlate;
    if (plate == null || _selectedItemId == null) return null;
    for (final item in _items(plate)) {
      if (_id(item) == _selectedItemId) return item;
    }
    return null;
  }

  void _selectPlate(int index) {
    final items = _items(_plates[index]);
    setState(() {
      _selectedPlateIndex = index;
      _selectedItemId = items.isEmpty ? null : _id(items.first);
    });
  }

  Future<void> _addMenuItem(Map<String, dynamic> plate) async {
    if (!widget.canWrite) return;
    final plateId = _id(plate);
    if (plateId.isEmpty) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final articles = await _loadArticles();
      if (!mounted) return;
      final assignedProductItemIds = _items(plate)
          .map(_productItemId)
          .whereType<int>()
          .toSet();
      final selected = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) => _MenuArticlePickerDialog(
          articles: articles,
          assignedProductItemIds: assignedProductItemIds,
        ),
      );
      if (selected == null || !mounted) return;
      final productItemId = _productItemId(selected);
      if (productItemId == null) {
        setState(() => _error = 'El artículo seleccionado no tiene un producto válido.');
        return;
      }
      final description = _firstValue(selected, const ['description', 'Description', 'articleId', 'productCode']);
      final items = _items(plate);
      final price = _doubleValue(selected['salePrice'] ?? selected['price']);
      final body = <String, dynamic>{
        'itemNo': items.map((item) => _intValue(item['itemNo'])).whereType<int>().fold<int>(0, (max, value) => value > max ? value : max) + 1,
        'productItemId': productItemId,
        'description': description.isEmpty ? 'Artículo $productItemId' : description,
        'order': items.length,
        'visible': true,
        if (price != null) 'price': price,
      };
      final response = await widget.api.request(
        'POST',
        '/menus/${Uri.encodeComponent(widget.menuId)}/plates/${Uri.encodeComponent(plateId)}/items',
        body: body,
      );
      if (!mounted) return;
      if (!response.isSuccess) {
        setState(() => _error = _dialogResponseMessage(response, 'No se pudo añadir el artículo al plato.'));
        return;
      }
      await _reloadMenu();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<List<Map<String, dynamic>>> _loadArticles() async {
    final articles = <Map<String, dynamic>>[];
    var offset = 0;
    while (true) {
      final response = await widget.api.get(
        '/articles',
        queryParameters: <String, String>{
          'limit': '500',
          'offset': '$offset',
        },
        useCachedEtag: false,
      );
      if (!response.isSuccess || response.jsonMap == null) {
        throw StateError(_dialogResponseMessage(response, 'No se pudieron cargar los artículos.'));
      }
      final body = response.jsonMap!;
      final rawRows = body['data'];
      final page = rawRows is List
          ? rawRows.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList(growable: false)
          : const <Map<String, dynamic>>[];
      articles.addAll(page);
      final totalCount = _intValue(body['totalCount']);
      if (page.isEmpty || body['morePages'] != true || (totalCount != null && articles.length >= totalCount)) {
        break;
      }
      offset += page.length;
    }
    return articles;
  }

  Future<void> _reloadMenu() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final response = await widget.api.get('/menus/${Uri.encodeComponent(widget.menuId)}', useCachedEtag: false);
      if (!mounted) return;
      if (!response.isSuccess || response.jsonMap == null) {
        throw StateError(_dialogResponseMessage(response, 'Unable to refresh the menu.'));
      }
      final nextPlates = _toMaps(response.jsonMap!['menuPlates'] ?? response.jsonMap!['plates']);
      setState(() {
        _platesData = nextPlates;
        if (_selectedPlateIndex == null || _selectedPlateIndex! >= _plates.length) {
          _selectedPlateIndex = _plates.isEmpty ? null : 0;
        }
        final selectedPlate = _selectedPlate;
        final selectedItems = selectedPlate == null ? const <Map<String, dynamic>>[] : _items(selectedPlate);
        if (!selectedItems.any((item) => _id(item) == _selectedItemId)) {
          _selectedItemId = selectedItems.isEmpty ? null : _id(selectedItems.first);
        }
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editPlate([Map<String, dynamic>? plate]) async {
    if (!widget.canWrite) return;
    final isNew = plate == null;
    final fields = [
      _RemoteTpvField.integer('menuPlateNo', 'Número de plato', plate?['menuPlateNo']),
      _RemoteTpvField.text('description', 'Descripción', plate?['description']),
      _RemoteTpvField.integer('orderGroupId', 'Grupo de orden', plate?['orderGroupId'], section: 'Básico'),
      _RemoteTpvField.integer('minimum', 'Selecciones mínimas', plate?['minimum'], section: 'Opciones', sectionIcon: Icons.tune_outlined),
      _RemoteTpvField.integer('maximum', 'Selecciones máximas', plate?['maximum'], section: 'Opciones', sectionIcon: Icons.tune_outlined),
      _RemoteTpvField.integer('plateOrder', 'Orden del plato', plate?['plateOrder'], section: 'Opciones', sectionIcon: Icons.tune_outlined),
      _RemoteTpvField.decimal('price', 'Precio', plate?['price'], section: 'Precio', sectionIcon: Icons.euro_outlined),
      _RemoteTpvField.decimal('extraPrice', 'Precio extra', plate?['extraPrice'], section: 'Precio', sectionIcon: Icons.euro_outlined),
      _RemoteTpvField.integer('status', 'Estado', plate?['status'], section: 'Opciones', sectionIcon: Icons.tune_outlined),
    ];
    final payload = await _showRemoteTpvForm(context, title: '${isNew ? 'Nuevo' : 'Editar'} plato de menú', fields: fields);
    if (payload == null || !mounted) return;
    try {
      String path;
      String? etag;
      if (isNew) {
        path = '/menus/${Uri.encodeComponent(widget.menuId)}/plates';
      } else {
        final plateId = plate['id'] ?? plate['ID'];
        if (plateId == null) return;
        path = '/menus/${Uri.encodeComponent(widget.menuId)}/plates/${Uri.encodeComponent(plateId.toString())}';
        final current = await widget.api.get(path, useCachedEtag: false);
        etag = current.etag;
      }
      final response = await widget.api.request(isNew ? 'POST' : 'PUT', path, body: payload, ifMatch: etag);
      if (!mounted) return;
      if (!response.isSuccess) {
        setState(() => _error = _dialogResponseMessage(response, 'Unable to save the menu plate.'));
        return;
      }
      await _reloadMenu();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _editMenuItem(Map<String, dynamic> plate, Map<String, dynamic> item) async {
    if (!widget.canWrite) return;
    final fields = [
      _RemoteTpvField.integer('itemNo', 'Número de artículo', item['itemNo']),
      _RemoteTpvField.text('description', 'Descripción', item['description']),
      _RemoteTpvField.text('text1', 'Texto 1', item['text1'], section: 'Texto', sectionIcon: Icons.text_fields_outlined),
      _RemoteTpvField.text('text2', 'Texto 2', item['text2'], section: 'Texto', sectionIcon: Icons.text_fields_outlined),
      _RemoteTpvField.integer('order', 'Orden', item['order'], section: 'Opciones', sectionIcon: Icons.tune_outlined),
      _RemoteTpvField.integer('orderRecom', 'Orden recomendado', item['orderRecom'], section: 'Opciones', sectionIcon: Icons.tune_outlined),
      _RemoteTpvField.decimal('price', 'Precio', item['price'], section: 'Precio', sectionIcon: Icons.euro_outlined),
      _RemoteTpvField.decimal('extraPrice', 'Precio extra', item['extraPrice'], section: 'Precio', sectionIcon: Icons.euro_outlined),
      _RemoteTpvField.boolean('visible', 'Visible', item['visible'] ?? true),
      _RemoteTpvField.boolean('finisher', 'Finalizador', item['finisher']),
      _RemoteTpvField.integer('status', 'Estado', item['status'], section: 'Opciones', sectionIcon: Icons.tune_outlined),
      _RemoteTpvField.integer('productItemId', 'Artículo de producto', _productItemId(item), section: 'Vinculación', sectionIcon: Icons.link_outlined),
    ];
    final payload = await _showRemoteTpvForm(context, title: 'Editar artículo de menú', fields: fields);
    if (payload == null || !mounted) return;
    final plateId = plate['id'] ?? plate['ID'];
    if (plateId == null) return;
    try {
      String path;
      String? etag;
      final itemId = item['id'] ?? item['ID'];
      if (itemId == null) return;
      path = '/menus/${Uri.encodeComponent(widget.menuId)}/plates/${Uri.encodeComponent(plateId.toString())}/items/${Uri.encodeComponent(itemId.toString())}';
      final current = await widget.api.get(path, useCachedEtag: false);
      etag = current.etag;
      final response = await widget.api.request('PUT', path, body: payload, ifMatch: etag);
      if (!mounted) return;
      if (!response.isSuccess) {
        setState(() => _error = _dialogResponseMessage(response, 'Unable to save the menu item.'));
        return;
      }
      await _reloadMenu();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final menuDescription = _description(widget.menu);
    final size = MediaQuery.sizeOf(context);
    final colorScheme = Theme.of(context).colorScheme;
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: size.width < 1225 ? 12 : 32,
        vertical: size.height < 700 ? 12 : 28,
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: size.width < 1225 ? size.width - 24 : 1160,
        height: size.height < 700 ? size.height - 24 : 720,
        child: Column(
          children: [
            _buildMenuHeader(menuDescription, colorScheme),
            Expanded(
              child: _plates.isEmpty
                  ? const Center(child: Text('Este menú no tiene platos.'))
                  : Row(
                      children: [
                        _buildPlateNavigator(colorScheme),
                        VerticalDivider(width: 1, color: colorScheme.outlineVariant),
                        Expanded(child: _buildSelectedPlateWorkspace(colorScheme)),
                      ],
                    ),
            ),
            _buildMenuFooter(colorScheme),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuHeader(String menuDescription, ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(bottom: BorderSide(color: colorScheme.outlineVariant)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Icon(Icons.restaurant_menu_outlined, color: colorScheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Editar menú', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                Text(menuDescription, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
          if (_saving) const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            tooltip: 'Cerrar',
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }

  Widget _buildPlateNavigator(ColorScheme colorScheme) {
    return SizedBox(
      width: 280,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 10),
            child: Row(
              children: [
                Icon(Icons.layers_outlined, size: 18, color: colorScheme.primary),
                const SizedBox(width: 8),
                Text('Platos', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                const Spacer(),
                if (widget.canWrite)
                  IconButton(
                    onPressed: _saving ? null : () => _editPlate(),
                    tooltip: 'Nuevo plato',
                    icon: const Icon(Icons.add, size: 19),
                  ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
              itemCount: _plates.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final plate = _plates[index];
                final selected = index == _selectedPlateIndex;
                final itemCount = _items(plate).length;
                return Material(
                  color: selected ? colorScheme.primaryContainer : Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(color: selected ? colorScheme.primary : colorScheme.outlineVariant),
                  ),
                  child: ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    leading: Icon(Icons.layers_outlined, size: 19, color: selected ? colorScheme.primary : colorScheme.onSurfaceVariant),
                    title: Text(_description(plate), maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('$itemCount artículo(s)'),
                    onTap: () => _selectPlate(index),
                    trailing: widget.canWrite
                        ? PopupMenuButton<String>(
                            onSelected: (action) {
                              if (action == 'edit') _editPlate(plate);
                              if (action == 'delete') {
                                final plateId = _id(plate);
                                if (plateId.isNotEmpty) {
                                  _deleteNested('/menus/${Uri.encodeComponent(widget.menuId)}/plates/${Uri.encodeComponent(plateId)}', 'plato');
                                }
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'edit', child: Text('Editar plato')),
                              PopupMenuItem(value: 'delete', child: Text('Eliminar plato')),
                            ],
                          )
                        : null,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedPlateWorkspace(ColorScheme colorScheme) {
    final plate = _selectedPlate;
    if (plate == null) return const Center(child: Text('Selecciona un plato para editarlo.'));
    final items = _items(plate);
    final selectedItem = _selectedItem;
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_description(plate), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
                    Text('${items.length} artículo(s) · mín. ${plate['minimum'] ?? 0} · máx. ${plate['maximum'] ?? 1}', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
              if (widget.canWrite)
                OutlinedButton.icon(onPressed: _saving ? null : () => _editPlate(plate), icon: const Icon(Icons.edit_outlined, size: 17), label: const Text('Editar plato')),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 280, child: _buildMenuItemNavigator(plate, items, colorScheme)),
                VerticalDivider(width: 24, color: colorScheme.outlineVariant),
                Expanded(child: _buildSelectedMenuItem(plate, selectedItem, colorScheme)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItemNavigator(Map<String, dynamic> plate, List<Map<String, dynamic>> items, ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.fastfood_outlined, size: 18, color: colorScheme.primary),
            const SizedBox(width: 8),
            Text('Artículos', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
            const Spacer(),
            if (widget.canWrite)
              FilledButton.tonalIcon(
                onPressed: _saving ? null : () => _addMenuItem(plate),
                icon: const Icon(Icons.add, size: 17),
                label: const Text('Añadir'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: items.isEmpty
              ? const Center(child: Text('Sin artículos'))
              : ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final itemId = _id(item);
                    final selected = itemId == _selectedItemId;
                    return Material(
                      color: selected ? colorScheme.secondaryContainer : Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(color: selected ? colorScheme.secondary : colorScheme.outlineVariant),
                      ),
                      child: ListTile(
                        dense: true,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        title: Text(_description(item), maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text('Artículo existente'),
                        onTap: () => setState(() => _selectedItemId = itemId),
                        trailing: widget.canWrite
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    onPressed: () => _editMenuItem(plate, item),
                                    tooltip: 'Editar artículo',
                                    icon: const Icon(Icons.edit_outlined, size: 17),
                                  ),
                                  IconButton(
                                    onPressed: () => _removeMenuItem(
                                      plate,
                                      item,
                                    ),
                                    tooltip: 'Quitar artículo del plato',
                                    icon: Icon(Icons.delete_outline, size: 17, color: colorScheme.error),
                                  ),
                                ],
                              )
                            : null,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildSelectedMenuItem(Map<String, dynamic> plate, Map<String, dynamic>? item, ColorScheme colorScheme) {
    if (item == null) return const Center(child: Text('Selecciona un artículo para editarlo.'));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(_description(item), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            ),
            if (widget.canWrite)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(onPressed: () => _editMenuItem(plate, item), tooltip: 'Editar artículo', icon: const Icon(Icons.edit_outlined)),
                  IconButton(
                    onPressed: () => _removeMenuItem(plate, item),
                    tooltip: 'Quitar artículo del plato',
                    icon: Icon(Icons.delete_outline, color: colorScheme.error),
                  ),
                ],
              ),
          ],
        ),
        Text('Datos del artículo', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant)),
        const SizedBox(height: 12),
        Expanded(
          child: ListView(
            children: [
              _menuItemDetail('Descripción', _description(item), colorScheme),
              _menuItemDetail('Número', _firstValue(item, const ['itemNo', 'ItemNo']), colorScheme),
              _menuItemDetail('Precio', _firstValue(item, const ['price', 'Price']), colorScheme),
              _menuItemDetail('Precio extra', _firstValue(item, const ['extraPrice', 'ExtraPrice']), colorScheme),
              _menuItemDetail('Texto 1', _firstValue(item, const ['text1', 'Text1']), colorScheme),
              _menuItemDetail('Texto 2', _firstValue(item, const ['text2', 'Text2']), colorScheme),
              _menuItemDetail('Visible', _firstValue(item, const ['visible', 'Visible']), colorScheme),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _removeMenuItem(
    Map<String, dynamic> plate,
    Map<String, dynamic> item,
  ) async {
    final plateId = _id(plate);
    final itemId = _id(item);
    if (plateId.isEmpty || itemId.isEmpty || !widget.canWrite) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Quitar artículo del plato?'),
        content: Text('Se quitará "${_description(item)}" del plato, pero el artículo se conservará.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Quitar')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _deleteNested(
      '/menus/${Uri.encodeComponent(widget.menuId)}/plates/${Uri.encodeComponent(plateId)}/items/${Uri.encodeComponent(itemId)}',
      'artículo del plato',
      confirm: false,
    );
  }

  Future<void> _deleteNested(String path, String label, {bool confirm = true}) async {
    if (!widget.canWrite) return;
    if (confirm) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Delete $label?'),
          content: const Text('This action cannot be undone.'),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Delete')),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    try {
      final response = await widget.api.request('DELETE', path);
      if (!mounted) return;
      if (!response.isSuccess) {
        setState(() => _error = _dialogResponseMessage(response, 'Unable to delete the resource.'));
        return;
      }
      await _reloadMenu();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Widget _menuItemDetail(String label, String value, ColorScheme colorScheme) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 120, child: Text(label, style: TextStyle(color: colorScheme.onSurfaceVariant))),
          const SizedBox(width: 12),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }

  Widget _buildMenuFooter(ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
      ),
      child: Row(
        children: [
          if (_error != null) Expanded(child: Text(_error!, style: TextStyle(color: colorScheme.error), maxLines: 2, overflow: TextOverflow.ellipsis)),
          if (_error == null) const Spacer(),
          FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Listo')),
        ],
      ),
    );
  }

}

class _MenuArticlePickerDialog extends StatefulWidget {
  final List<Map<String, dynamic>> articles;
  final Set<int> assignedProductItemIds;

  const _MenuArticlePickerDialog({
    required this.articles,
    required this.assignedProductItemIds,
  });

  @override
  State<_MenuArticlePickerDialog> createState() => _MenuArticlePickerDialogState();
}

class _MenuArticlePickerDialogState extends State<_MenuArticlePickerDialog> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get _availableArticles {
    final search = _searchController.text.trim().toLowerCase();
    return widget.articles.where((article) {
      final productItemId = _pickerIntValue(
        article['productItemId'] ?? article['ProductItemId'] ?? article['ProductItem'],
      );
      if (productItemId == null || widget.assignedProductItemIds.contains(productItemId)) {
        return false;
      }
      if (search.isEmpty) return true;
      final searchable = <String>[
        article['description']?.toString() ?? '',
        article['productCode']?.toString() ?? '',
        article['barcode']?.toString() ?? '',
        article['articleId']?.toString() ?? '',
      ].join(' ').toLowerCase();
      return searchable.contains(search);
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final availableArticles = _availableArticles;
    return AlertDialog(
      title: const Text('Añadir artículo al plato'),
      content: SizedBox(
        width: 520,
        height: 460,
        child: Column(
          children: [
            TextField(
              controller: _searchController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Buscar artículo',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: availableArticles.isEmpty
                  ? Center(
                      child: Text(
                        widget.articles.isEmpty
                            ? 'No hay artículos disponibles.'
                            : 'No hay artículos que añadir.',
                        style: TextStyle(color: colorScheme.onSurfaceVariant),
                      ),
                    )
                  : ListView.separated(
                      itemCount: availableArticles.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final article = availableArticles[index];
                        final description = article['description']?.toString().trim() ?? '';
                        final code = article['productCode']?.toString().trim() ?? '';
                        final barcode = article['barcode']?.toString().trim() ?? '';
                        final secondary = [code, barcode]
                            .where((value) => value.isNotEmpty)
                            .join(' · ');
                        return ListTile(
                          dense: true,
                          leading: const Icon(Icons.fastfood_outlined),
                          title: Text(description.isEmpty ? 'Sin descripción' : description),
                          subtitle: secondary.isEmpty ? null : Text(secondary),
                          onTap: () => Navigator.of(context).pop(article),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }
}

int? _pickerIntValue(Object? value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString().trim() ?? '');
}