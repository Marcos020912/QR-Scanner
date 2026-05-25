import 'package:flutter/material.dart';

import '../../../features/auth/domain/entities/auth_user.dart';
import '../app_data_controller.dart';
import '../app_module.dart';

class OperationsPanelScreen extends StatelessWidget {
  const OperationsPanelScreen({
    required this.controller,
    required this.currentUser,
    required this.onOpenModule,
    super.key,
  });

  final AppDataController controller;
  final AuthUser currentUser;
  final ValueChanged<AppModule> onOpenModule;

  @override
  Widget build(BuildContext context) {
    final cashIsOpen = controller.cash.isOpen;
    final items = <_OperationAction>[
      _OperationAction(
        label: cashIsOpen ? 'Cerrar caja' : 'Abrir caja',
        description: cashIsOpen
            ? 'La caja está abierta. Accede para cerrarla o registrar movimientos.'
            : 'La caja está cerrada. Accede para abrirla antes de vender.',
        icon: cashIsOpen ? Icons.lock_outline : Icons.lock_open,
        module: AppModule.caja,
      ),
      _OperationAction(
        label: 'Realizar venta',
        description: cashIsOpen
            ? 'Registrar venta de mostrador.'
            : 'Disponible solo cuando la caja está abierta.',
        icon: Icons.shopping_cart,
        module: AppModule.pos,
        enabled: cashIsOpen,
      ),
      const _OperationAction(
        label: 'Realizar compra',
        description: 'Registrar compra y generar entrega pendiente.',
        icon: Icons.shopping_bag,
        module: AppModule.compras,
      ),
      const _OperationAction(
        label: 'Cambio de divisas',
        description: 'Convertir o registrar compra de monedas.',
        icon: Icons.currency_exchange,
        module: AppModule.divisas,
      ),
      const _OperationAction(
        label: 'Gestión de almacenamiento',
        description: 'Backup, restauración y purga local. Solo super admin.',
        icon: Icons.storage,
        module: AppModule.almacenamiento,
      ),
    ].where(_canSeeAction).toList(growable: false);

    final deliveryItems = <_OperationAction>[
      _OperationAction(
        label: 'Entregas pendientes',
        description: controller.pendingDeliveries.isEmpty
            ? 'No hay entregas pendientes por revisar.'
            : '${controller.pendingDeliveries.length} entrega(s) pendiente(s) por revisar.',
        icon: Icons.inventory,
        module: AppModule.entregas,
      ),
    ].where(_canSeeAction).toList(growable: false);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text(
          'Panel de operaciones',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        _CashStatusCard(cashIsOpen: cashIsOpen),
        const SizedBox(height: 12),
        Text('Operaciones', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        if (items.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text('No tienes permisos operativos habilitados.'),
            ),
          ),
        ...items.map(
          (item) => Card(
            child: ListTile(
              enabled: item.enabled,
              leading: Icon(item.icon),
              title: Text(item.label),
              subtitle: Text(item.description),
              trailing: const Icon(Icons.chevron_right),
              onTap: item.enabled ? () => onOpenModule(item.module) : null,
            ),
          ),
        ),
        if (deliveryItems.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Text('Entrega', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          ...deliveryItems.map(
            (item) => Card(
              child: ListTile(
                enabled: item.enabled,
                leading: Icon(item.icon),
                title: Text(item.label),
                subtitle: Text(item.description),
                trailing: const Icon(Icons.chevron_right),
                onTap: item.enabled ? () => onOpenModule(item.module) : null,
              ),
            ),
          ),
        ],
      ],
    );
  }

  bool _canSeeAction(_OperationAction action) {
    return currentUser.isAdmin || currentUser.hasPermission(action.module.name);
  }
}

class _CashStatusCard extends StatelessWidget {
  const _CashStatusCard({required this.cashIsOpen});

  final bool cashIsOpen;

  @override
  Widget build(BuildContext context) {
    final statusText = cashIsOpen ? 'Caja abierta' : 'Caja cerrada';
    final statusColor = cashIsOpen ? Colors.green : Colors.orange;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: <Widget>[
            Icon(Icons.point_of_sale, color: statusColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                statusText,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OperationAction {
  const _OperationAction({
    required this.label,
    required this.description,
    required this.icon,
    required this.module,
    this.enabled = true,
  });

  final String label;
  final String description;
  final IconData icon;
  final AppModule module;
  final bool enabled;
}
