import 'package:flutter/material.dart';

import '../../../features/auth/domain/entities/auth_user.dart';
import '../app_module.dart';

class AdministrativePanelScreen extends StatelessWidget {
  const AdministrativePanelScreen({
    required this.currentUser,
    required this.onOpenModule,
    super.key,
  });

  final AuthUser currentUser;
  final ValueChanged<AppModule> onOpenModule;

  @override
  Widget build(BuildContext context) {
    final items = _allItems
        .where(
          (_PanelAction item) =>
              currentUser.isAdmin ||
              currentUser.hasPermission(item.module.name),
        )
        .toList(growable: false);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text(
          'Panel administrativo',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(
          'Accesos de mantenimiento y configuración operativa.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text('No tienes permisos administrativos habilitados.'),
            ),
          ),
        ...items.map(
          (item) => Card(
            child: ListTile(
              leading: Icon(item.icon),
              title: Text(item.label),
              subtitle: Text(item.description),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => onOpenModule(item.module),
            ),
          ),
        ),
      ],
    );
  }
}

class _PanelAction {
  const _PanelAction({
    required this.label,
    required this.description,
    required this.icon,
    required this.module,
  });

  final String label;
  final String description;
  final IconData icon;
  final AppModule module;
}

const List<_PanelAction> _allItems = <_PanelAction>[
  _PanelAction(
    label: 'Empleados',
    description: 'Trabajadores, contraseñas y permisos.',
    icon: Icons.group,
    module: AppModule.usuarios,
  ),
  _PanelAction(
    label: 'Productos',
    description: 'Catálogo, precios y código de barras opcional.',
    icon: Icons.inventory_2,
    module: AppModule.productos,
  ),
  _PanelAction(
    label: 'Inventario',
    description: 'Stock en almacén, tienda y transferencias.',
    icon: Icons.warehouse,
    module: AppModule.inventario,
  ),
  _PanelAction(
    label: 'Proveedores',
    description: 'Productos suministrados y costos.',
    icon: Icons.local_shipping,
    module: AppModule.proveedores,
  ),
  _PanelAction(
    label: 'Monedas',
    description: 'Moneda base y tasas de cambio.',
    icon: Icons.monetization_on,
    module: AppModule.monedas,
  ),
  _PanelAction(
    label: 'Reportes',
    description: 'Trazas de operaciones, ventas, caja y entregas.',
    icon: Icons.bar_chart,
    module: AppModule.reportes,
  ),
];
