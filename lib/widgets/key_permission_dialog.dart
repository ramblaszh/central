import 'package:flutter/material.dart';

import '../services/central_server_manager.dart';

/// Reusable dialog for creating/editing REST API key permissions.
/// Displays a PrestaShop-style per-resource permission matrix.
class KeyPermissionDialog extends StatefulWidget {
  final String title;
  final TextEditingController descriptionController;
  final Map<String, Set<String>> permissions;
  final String confirmLabel;
  final String? apiKey;

  const KeyPermissionDialog({
    super.key,
    required this.title,
    required this.descriptionController,
    required this.permissions,
    required this.confirmLabel,
    this.apiKey,
  });

  @override
  State<KeyPermissionDialog> createState() => _KeyPermissionDialogState();
}

class _KeyPermissionDialogState extends State<KeyPermissionDialog> {
  @override
  Widget build(BuildContext context) {
    final resources = CentralServerManager.availableResources;
    final methods = CentralServerManager.availableMethods;

    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 720,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.apiKey != null) ...[
                TextFormField(
                  initialValue: widget.apiKey,
                  decoration: const InputDecoration(
                    labelText: 'Key',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.vpn_key),
                  ),
                  readOnly: true,
                  enabled: false,
                  style:
                      const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: widget.descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText: 'e.g. Mobile app key',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.description),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Permissions',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Configure which resources this key can access and which operations are allowed.',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
              ),
              const SizedBox(height: 8),
              // Select/deselect all row
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        for (final res in resources) {
                          widget.permissions[res] = {...methods};
                        }
                      });
                    },
                    icon: const Icon(Icons.select_all, size: 18),
                    label: const Text('Select All'),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        widget.permissions.clear();
                      });
                    },
                    icon: const Icon(Icons.deselect, size: 18),
                    label: const Text('Deselect All'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              // Permission matrix
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowHeight: 40,
                  dataRowMinHeight: 34,
                  dataRowMaxHeight: 38,
                  columnSpacing: 12,
                  columns: [
                    const DataColumn(
                        label: Text('Resource',
                            style:
                                TextStyle(fontWeight: FontWeight.bold))),
                    ...methods.map((m) => DataColumn(
                          label: Text(_methodLabel(m),
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold)),
                        )),
                    const DataColumn(
                        label: Text('All',
                            style:
                                TextStyle(fontWeight: FontWeight.bold))),
                  ],
                  rows: resources.map((res) {
                    final perms = widget.permissions[res] ?? {};
                    return DataRow(cells: [
                      DataCell(Text(res)),
                      ...methods.map((m) => DataCell(
                            Checkbox(
                              value: perms.contains(m),
                              onChanged: (v) {
                                setState(() {
                                  if (v == true) {
                                    widget.permissions
                                        .putIfAbsent(res, () => {})
                                        .add(m);
                                  } else {
                                    widget.permissions[res]?.remove(m);
                                    if (widget.permissions[res]?.isEmpty ??
                                        false) {
                                      widget.permissions.remove(res);
                                    }
                                  }
                                });
                              },
                            ),
                          )),
                      DataCell(
                        Checkbox(
                          value: perms.length == methods.length,
                          tristate: true,
                          onChanged: (v) {
                            setState(() {
                              if (v == true) {
                                widget.permissions[res] = {...methods};
                              } else {
                                widget.permissions.remove(res);
                              }
                            });
                          },
                        ),
                      ),
                    ]);
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.pop(context, true),
          icon: const Icon(Icons.check),
          label: Text(widget.confirmLabel),
        ),
      ],
    );
  }

  String _methodLabel(String m) {
    switch (m) {
      case 'GET':
        return 'View';
      case 'POST':
        return 'Add';
      case 'PUT':
        return 'Modify';
      case 'DELETE':
        return 'Delete';
      default:
        return m;
    }
  }
}
