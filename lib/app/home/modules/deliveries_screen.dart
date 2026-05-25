import 'package:flutter/material.dart';

import '../app_data_controller.dart';

class DeliveriesScreen extends StatefulWidget {
  const DeliveriesScreen({required this.controller, super.key});

  final AppDataController controller;

  @override
  State<DeliveriesScreen> createState() => _DeliveriesScreenState();
}

class _DeliveriesScreenState extends State<DeliveriesScreen> {
  Future<void> _cancelDelivery(PurchaseRecord delivery) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Cancelar entrega'),
        content: Text(
          'Seguro que deseas cancelar la entrega ${delivery.id}? Esta accion no suma inventario.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Cancelar entrega'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) {
      return;
    }

    final ok = widget.controller.cancelDelivery(delivery.id);
    _showMessage(ok ? 'Entrega cancelada.' : 'No se pudo cancelar.');
  }

  Future<void> _completeDelivery(PurchaseRecord delivery) async {
    final destination = await showDialog<InventoryDestination>(
      context: context,
      builder: (_) => _DeliveryDestinationDialog(delivery: delivery),
    );

    if (!mounted || destination == null) {
      return;
    }

    final ok = widget.controller.completeDelivery(
      purchaseId: delivery.id,
      destination: destination,
    );
    _showMessage(
      ok
          ? 'Entrega completada e inventario actualizado.'
          : 'No se pudo completar la entrega.',
    );
  }

  void _showMessage(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final deliveries = widget.controller.pendingDeliveries;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text('Entregas', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(
          'Las compras generan entregas pendientes. Solo al aceptar una entrega se suma el inventario.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        if (deliveries.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text('No hay entregas pendientes.'),
            ),
          )
        else
          ...deliveries.map(
            (PurchaseRecord delivery) => _DeliveryCard(
              delivery: delivery,
              onCancel: () => _cancelDelivery(delivery),
              onComplete: () => _completeDelivery(delivery),
            ),
          ),
      ],
    );
  }
}

class _DeliveryCard extends StatelessWidget {
  const _DeliveryCard({
    required this.delivery,
    required this.onCancel,
    required this.onComplete,
  });

  final PurchaseRecord delivery;
  final VoidCallback onCancel;
  final VoidCallback onComplete;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    delivery.providerName,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(delivery.id),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...delivery.lines.map((PurchaseLineItem line) {
              final unitPrice =
                  line.purchasePrice / delivery.currencyRateToBase;
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${line.productName} • Cantidad: ${line.quantity} • Compra: ${unitPrice.toStringAsFixed(2)} ${delivery.currencyCode}',
                ),
              );
            }),
            const Divider(),
            Text(
              'Total compra: ${(delivery.total / delivery.currencyRateToBase).toStringAsFixed(2)} ${delivery.currencyCode}',
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: onCancel,
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Cancelar'),
                ),
                FilledButton.icon(
                  onPressed: onComplete,
                  icon: const Icon(Icons.done_all),
                  label: const Text('Aceptar entrega'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DeliveryDestinationDialog extends StatefulWidget {
  const _DeliveryDestinationDialog({required this.delivery});

  final PurchaseRecord delivery;

  @override
  State<_DeliveryDestinationDialog> createState() =>
      _DeliveryDestinationDialogState();
}

class _DeliveryDestinationDialogState
    extends State<_DeliveryDestinationDialog> {
  InventoryDestination _destination = InventoryDestination.warehouse;

  void _submit() {
    Navigator.of(context).pop(_destination);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Aceptar entrega'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Proveedor: ${widget.delivery.providerName}'),
            const SizedBox(height: 8),
            Text(
              'Selecciona a donde entra la mercancia. Al confirmar se actualizara el inventario.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            _DestinationTile(
              selected: _destination == InventoryDestination.warehouse,
              onTap: () {
                setState(() => _destination = InventoryDestination.warehouse);
              },
              title: const Text('Almacen'),
              subtitle: const Text(
                'Suma la cantidad al inventario de almacen.',
              ),
            ),
            _DestinationTile(
              selected: _destination == InventoryDestination.store,
              onTap: () {
                setState(() => _destination = InventoryDestination.store);
              },
              title: const Text('Tienda'),
              subtitle: const Text(
                'Suma la cantidad al stock disponible para venta.',
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Volver'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Confirmar')),
      ],
    );
  }
}

class _DestinationTile extends StatelessWidget {
  const _DestinationTile({
    required this.selected,
    required this.onTap,
    required this.title,
    required this.subtitle,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget title;
  final Widget subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        leading: Icon(
          selected ? Icons.radio_button_checked : Icons.radio_button_off,
          color: selected ? Theme.of(context).colorScheme.primary : null,
        ),
        title: title,
        subtitle: subtitle,
      ),
    );
  }
}
