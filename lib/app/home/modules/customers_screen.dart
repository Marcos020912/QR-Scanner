import 'package:flutter/material.dart';

import '../app_data_controller.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({required this.controller, super.key});

  final AppDataController controller;

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String? _editingId;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _addCustomer() {
    final name = _name.text.trim();
    final phone = _phone.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El nombre es obligatorio.')),
      );
      return;
    }

    widget.controller.addCustomer(
      name: name,
      phone: phone.isEmpty ? '-' : phone,
    );
    _name.clear();
    _phone.clear();
    setState(() => _editingId = null);
  }

  void _startEdit(CustomerItem customer) {
    setState(() {
      _editingId = customer.id;
      _name.text = customer.name;
      _phone.text = customer.phone == '-' ? '' : customer.phone;
    });
  }

  void _saveEdit() {
    if (_editingId == null) return;
    final name = _name.text.trim();
    final phone = _phone.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El nombre es obligatorio.')),
      );
      return;
    }

    final ok = widget.controller.updateCustomer(
      customerId: _editingId!,
      name: name,
      phone: phone.isEmpty ? '-' : phone,
    );
    if (ok) {
      _name.clear();
      _phone.clear();
      setState(() => _editingId = null);
      _showMessage('Cliente actualizado.');
    }
  }

  void _cancelEdit() {
    _name.clear();
    _phone.clear();
    setState(() => _editingId = null);
  }

  void _deleteCustomer(CustomerItem customer) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar cliente'),
        content: Text(
          '¿Eliminar a "${customer.name}"? Se eliminaran tambien sus datos de contacto.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              widget.controller.deleteCustomer(customer.id);
              Navigator.of(context).pop();
              if (_editingId == customer.id) {
                _cancelEdit();
              }
              _showMessage('Cliente eliminado.');
            },
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }

  void _showPurchaseHistory(CustomerItem customer) {
    final sales = widget.controller.salesByCustomer(customer.id);
    final totalSpent = widget.controller.totalSpentByCustomer(customer.id);

    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 560,
            maxHeight: MediaQuery.sizeOf(context).height * 0.88,
          ),
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Historial: ${customer.name}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    Text(
                      'Total: ${totalSpent.toStringAsFixed(2)}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: sales.isEmpty
                    ? const Center(child: Text('Sin compras registradas.'))
                    : ListView(
                        padding: const EdgeInsets.all(12),
                        children: sales
                            .map(
                              (s) => Card(
                                child: ListTile(
                                  title: Text(
                                    '#${s.receiptNumber} - ${s.total.toStringAsFixed(2)}',
                                  ),
                                  subtitle: Text(
                                    '${s.createdAt} • ${s.paymentMethod.name} • ${s.lines.length} items',
                                  ),
                                  trailing: Text(
                                    s.lines
                                        .map((l) => l.productName)
                                        .join(', '),
                                    style: Theme.of(context).textTheme.bodySmall,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cerrar'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final customers = widget.controller.customers;
    final isEditing = _editingId != null;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text(
          isEditing ? 'Editar cliente' : 'Nuevo cliente',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'Nombre'),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _phone,
          decoration: const InputDecoration(labelText: 'Telefono'),
        ),
        const SizedBox(height: 10),
        if (isEditing) ...<Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: _cancelEdit,
                  child: const Text('Cancelar'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: _saveEdit,
                  child: const Text('Guardar cambios'),
                ),
              ),
            ],
          ),
        ] else
          FilledButton(
            onPressed: _addCustomer,
            child: const Text('Guardar cliente'),
          ),
        const SizedBox(height: 18),
        Text('Listado', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (customers.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No hay clientes registrados.'),
            ),
          )
        else
          ...customers.map(
            (c) => Card(
              child: ListTile(
                leading: const Icon(Icons.person),
                title: Text(c.name),
                subtitle: Text(c.phone),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    IconButton(
                      icon: const Icon(Icons.receipt_long),
                      tooltip: 'Historial de compras',
                      onPressed: () => _showPurchaseHistory(c),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit),
                      tooltip: 'Editar',
                      onPressed: () => _startEdit(c),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete),
                      tooltip: 'Eliminar',
                      onPressed: () => _deleteCustomer(c),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
