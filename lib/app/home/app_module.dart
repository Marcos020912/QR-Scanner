import 'package:flutter/material.dart';

enum AppModule {
  dashboard,
  operaciones,
  administrativo,
  usuarios,
  caja,
  pos,
  productos,
  inventario,
  compras,
  entregas,
  divisas,
  proveedores,
  monedas,
  clientes,
  reportes,
  almacenamiento,
  configuracion,
  licenciamiento,
}

class AppModuleMeta {
  const AppModuleMeta({
    required this.module,
    required this.title,
    required this.icon,
    required this.description,
  });

  final AppModule module;
  final String title;
  final IconData icon;
  final String description;
}

const List<AppModuleMeta> kAppModules = <AppModuleMeta>[
  AppModuleMeta(
    module: AppModule.dashboard,
    title: 'Inicio',
    icon: Icons.dashboard,
    description: 'Resumen operativo de la tienda.',
  ),
  AppModuleMeta(
    module: AppModule.operaciones,
    title: 'Panel de operaciones',
    icon: Icons.space_dashboard,
    description: 'Panel operativo general.',
  ),
  AppModuleMeta(
    module: AppModule.administrativo,
    title: 'Panel administrativo',
    icon: Icons.admin_panel_settings,
    description: 'Accesos administrativos y mantenimiento.',
  ),
  AppModuleMeta(
    module: AppModule.licenciamiento,
    title: 'Licencia',
    icon: Icons.verified_user,
    description: 'Estado y activacion de licencia.',
  ),
  AppModuleMeta(
    module: AppModule.almacenamiento,
    title: 'Almacenamiento',
    icon: Icons.storage,
    description: 'Backup, restauracion y purga de datos.',
  ),
];

const Set<AppModule> kAdministrativePermissionModules = <AppModule>{
  AppModule.usuarios,
  AppModule.productos,
  AppModule.inventario,
  AppModule.proveedores,
  AppModule.monedas,
  AppModule.reportes,
};

const Set<AppModule> kOperationalPermissionModules = <AppModule>{
  AppModule.caja,
  AppModule.pos,
  AppModule.compras,
  AppModule.entregas,
  AppModule.divisas,
};

const Set<AppModule> kAdminOnlyDrawerModules = <AppModule>{
  AppModule.licenciamiento,
  AppModule.almacenamiento,
};

bool isAdministrativePermissionModule(AppModule module) =>
    kAdministrativePermissionModules.contains(module);

bool isOperationalPermissionModule(AppModule module) =>
    kOperationalPermissionModules.contains(module);

bool isPermissionControlledModule(AppModule module) =>
    isAdministrativePermissionModule(module) ||
    isOperationalPermissionModule(module);

const List<AppModuleMeta> _kAllAppModules = <AppModuleMeta>[
  ...kAppModules,
  AppModuleMeta(
    module: AppModule.usuarios,
    title: 'Empleados',
    icon: Icons.group,
    description: 'Trabajadores y permisos.',
  ),
  AppModuleMeta(
    module: AppModule.caja,
    title: 'Caja',
    icon: Icons.point_of_sale,
    description: 'Apertura, cierre y movimientos de caja.',
  ),
  AppModuleMeta(
    module: AppModule.pos,
    title: 'Realizar venta',
    icon: Icons.shopping_cart,
    description: 'Registro de ventas de mostrador.',
  ),
  AppModuleMeta(
    module: AppModule.productos,
    title: 'Productos',
    icon: Icons.inventory_2,
    description: 'Catálogo de productos.',
  ),
  AppModuleMeta(
    module: AppModule.inventario,
    title: 'Inventario',
    icon: Icons.warehouse,
    description: 'Stock y ajustes.',
  ),
  AppModuleMeta(
    module: AppModule.compras,
    title: 'Realizar compra',
    icon: Icons.shopping_bag,
    description: 'Órdenes de compra.',
  ),
  AppModuleMeta(
    module: AppModule.entregas,
    title: 'Entregas',
    icon: Icons.inventory,
    description: 'Entregas pendientes de compras.',
  ),
  AppModuleMeta(
    module: AppModule.divisas,
    title: 'Cambio de divisas',
    icon: Icons.currency_exchange,
    description: 'Compra y conversion de monedas.',
  ),
  AppModuleMeta(
    module: AppModule.proveedores,
    title: 'Proveedores',
    icon: Icons.local_shipping,
    description: 'Gestión de proveedores.',
  ),
  AppModuleMeta(
    module: AppModule.monedas,
    title: 'Monedas',
    icon: Icons.monetization_on,
    description: 'Moneda base y tasas de cambio.',
  ),
  AppModuleMeta(
    module: AppModule.clientes,
    title: 'Clientes',
    icon: Icons.person,
    description: 'Ficha y historial de clientes.',
  ),
  AppModuleMeta(
    module: AppModule.reportes,
    title: 'Reportes',
    icon: Icons.bar_chart,
    description: 'Métricas y exportables.',
  ),
  AppModuleMeta(
    module: AppModule.almacenamiento,
    title: 'Almacenamiento',
    icon: Icons.storage,
    description: 'Backup, restauracion y purga de datos.',
  ),
];

AppModuleMeta moduleMeta(AppModule module) {
  return _kAllAppModules.firstWhere((AppModuleMeta m) => m.module == module);
}
