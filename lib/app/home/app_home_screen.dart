import 'package:flutter/material.dart';

import '../../features/auth/domain/entities/auth_user.dart';
import '../../features/licenciamiento/presentation/license_gate_screen.dart';
import '../../shared/widgets/brand_logo.dart';
import '../startup/app_startup_screen.dart';
import 'app_data_controller.dart';
import 'app_module.dart';
import 'modules/administrative_panel_screen.dart';
import 'modules/cash_screen.dart';
import 'modules/currencies_screen.dart';
import 'modules/currency_exchange_screen.dart';
import 'modules/customers_screen.dart';
import 'modules/dashboard_screen.dart';
import 'modules/deliveries_screen.dart';
import 'modules/employees_screen.dart';
import 'modules/inventory_screen.dart';
import 'modules/license_management_screen.dart';
import 'modules/module_placeholder_screen.dart';
import 'modules/operations_panel_screen.dart';
import 'modules/pos_screen.dart';
import 'modules/products_screen.dart';
import 'modules/providers_screen.dart';
import 'modules/purchase_screen.dart';
import 'modules/reports_screen.dart';
import 'modules/storage_management_screen.dart';

class AppHomeScreen extends StatefulWidget {
  const AppHomeScreen({
    required this.currentUser,
    required this.controller,
    this.currentThemeMode = ThemeMode.light,
    this.onToggleThemeMode,
    super.key,
  });

  final AuthUser currentUser;
  final AppDataController controller;
  final ThemeMode currentThemeMode;
  final Future<void> Function()? onToggleThemeMode;

  @override
  State<AppHomeScreen> createState() => _AppHomeScreenState();
}

class _AppHomeScreenState extends State<AppHomeScreen> {
  final List<AppModule> _navigationHistory = <AppModule>[];
  AppModule _selected = AppModule.dashboard;

  bool get _canGoBack => _navigationHistory.isNotEmpty;
  AppDataController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _controller.setCurrentUser(widget.currentUser);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return PopScope(
          canPop: !_canGoBack,
          onPopInvokedWithResult: (bool didPop, Object? result) {
            if (didPop) {
              return;
            }
            _goBack();
          },
          child: Scaffold(
            appBar: AppBar(
              leading: _canGoBack
                  ? IconButton(
                      tooltip: 'Retroceder',
                      icon: const Icon(Icons.arrow_back),
                      onPressed: _goBack,
                    )
                  : null,
              title: const _AppBarBrand(),
              actions: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: _RolePill(role: widget.currentUser.role),
                ),
              ],
            ),
            drawer: Drawer(
              child: Column(
                children: <Widget>[
                  Expanded(
                    child: ListView(
                      children: <Widget>[
                        DrawerHeader(
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: Card(
                              margin: EdgeInsets.zero,
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                  children: <Widget>[
                                    CircleAvatar(
                                      child: Text(
                                        _displayInitial(
                                          widget.currentUser.displayName,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(widget.currentUser.displayName),
                                          const SizedBox(height: 2),
                                          Text(
                                            '@${widget.currentUser.username}',
                                            style: Theme.of(
                                              context,
                                            ).textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    _RolePill(role: widget.currentUser.role),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        ..._drawerModules.map(
                          (m) => ListTile(
                            leading: Icon(m.icon),
                            title: Text(m.title),
                            selected: _selected == m.module,
                            onTap: () {
                              Navigator.of(context).pop();
                              _openDrawerModule(m.module);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Builder(
                          builder: (BuildContext context) {
                            final isDark =
                                Theme.of(context).brightness == Brightness.dark;
                            return ListTile(
                              leading: Icon(
                                isDark
                                    ? Icons.light_mode_outlined
                                    : Icons.dark_mode_outlined,
                              ),
                              title: Text(
                                isDark ? 'Tema claro' : 'Tema oscuro',
                              ),
                              onTap: widget.onToggleThemeMode == null
                                  ? null
                                  : () async {
                                      Navigator.of(context).pop();
                                      await widget.onToggleThemeMode!.call();
                                    },
                            );
                          },
                        ),
                        ListTile(
                          leading: const Icon(Icons.logout),
                          title: const Text('Cerrar sesión'),
                          onTap: _logout,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            body: _buildModuleBody(_selected),
          ),
        );
      },
    );
  }

  Widget _buildModuleBody(AppModule module) {
    switch (module) {
      case AppModule.dashboard:
        return DashboardScreen(controller: _controller);
      case AppModule.operaciones:
        return OperationsPanelScreen(
          controller: _controller,
          currentUser: widget.currentUser,
          onOpenModule: _openModule,
        );
      case AppModule.administrativo:
        return AdministrativePanelScreen(
          currentUser: widget.currentUser,
          onOpenModule: _openModule,
        );
      case AppModule.usuarios:
        return EmployeesScreen(
          controller: _controller,
          currentUser: widget.currentUser,
        );
      case AppModule.caja:
        return CashScreen(controller: _controller);
      case AppModule.pos:
        return PosScreen(controller: _controller);
      case AppModule.productos:
        return ProductsScreen(controller: _controller);
      case AppModule.inventario:
        return InventoryScreen(controller: _controller);
      case AppModule.proveedores:
        return ProvidersScreen(controller: _controller);
      case AppModule.compras:
        return PurchaseScreen(controller: _controller);
      case AppModule.entregas:
        return DeliveriesScreen(controller: _controller);
      case AppModule.divisas:
        return CurrencyExchangeScreen(controller: _controller);
      case AppModule.monedas:
        return CurrenciesScreen(controller: _controller);
      case AppModule.clientes:
        return CustomersScreen(controller: _controller);
      case AppModule.reportes:
        return ReportsScreen(controller: _controller);
      case AppModule.almacenamiento:
        return StorageManagementScreen(controller: _controller);
      case AppModule.licenciamiento:
        return LicenseManagementScreen(
          onReopenLicenseGate: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const LicenseGateScreen(),
              ),
            );
          },
        );
      case AppModule.configuracion:
        final meta = moduleMeta(module);
        return ModulePlaceholderScreen(
          controller: _controller,
          moduleId: module.name,
          title: meta.title,
          description: meta.description,
        );
    }
  }

  void _openModule(AppModule module) {
    if (!_canAccessModule(module)) {
      _showDeniedMessage();
      return;
    }
    if (_selected == module) {
      return;
    }
    setState(() {
      _navigationHistory.add(_selected);
      _selected = module;
    });
  }

  void _openDrawerModule(AppModule module) {
    if (!_canAccessModule(module)) {
      _showDeniedMessage();
      return;
    }
    setState(() {
      _navigationHistory.clear();
      _selected = module;
    });
  }

  List<AppModuleMeta> get _drawerModules {
    return kAppModules
        .where((AppModuleMeta meta) {
          switch (meta.module) {
            case AppModule.dashboard:
              return true;
            case AppModule.operaciones:
              return _hasOperationalAccess;
            case AppModule.administrativo:
              return _hasAdministrativeAccess;
            case AppModule.configuracion:
            case AppModule.licenciamiento:
            case AppModule.almacenamiento:
              return widget.currentUser.isAdmin;
            default:
              return _canAccessModule(meta.module);
          }
        })
        .toList(growable: false);
  }

  bool get _hasAdministrativeAccess =>
      widget.currentUser.isAdmin ||
      kAdministrativePermissionModules.any(
        (AppModule module) => widget.currentUser.hasPermission(module.name),
      );

  bool get _hasOperationalAccess =>
      widget.currentUser.isAdmin ||
      kOperationalPermissionModules.any(
        (AppModule module) => widget.currentUser.hasPermission(module.name),
      );

  bool _canAccessModule(AppModule module) {
    if (widget.currentUser.isAdmin || module == AppModule.dashboard) {
      return true;
    }
    if (module == AppModule.operaciones) {
      return _hasOperationalAccess;
    }
    if (module == AppModule.administrativo) {
      return _hasAdministrativeAccess;
    }
    if (kAdminOnlyDrawerModules.contains(module)) {
      return false;
    }
    if (isPermissionControlledModule(module)) {
      return widget.currentUser.hasPermission(module.name);
    }
    return false;
  }

  void _showDeniedMessage() {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('No tienes permiso para acceder.')),
      );
  }

  void _logout() {
    final nextMode = Theme.of(context).brightness == Brightness.dark
        ? ThemeMode.dark
        : ThemeMode.light;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => AppStartupScreen(
          currentThemeMode: nextMode,
          onToggleThemeMode: widget.onToggleThemeMode ?? () async {},
        ),
      ),
      (Route<dynamic> route) => false,
    );
  }

  void _goBack() {
    if (!_canGoBack) {
      return;
    }
    setState(() {
      _selected = _navigationHistory.removeLast();
    });
  }
}

String _displayInitial(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    return '?';
  }
  return trimmed.characters.first.toUpperCase();
}

class _RolePill extends StatelessWidget {
  const _RolePill({required this.role});

  final String role;

  @override
  Widget build(BuildContext context) {
    final normalized = role.trim().toLowerCase();
    final isAdmin = normalized == 'admin';
    final label = isAdmin ? 'Admin' : 'Trabajador';
    final color = isAdmin ? Colors.blue : Colors.teal;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
      ),
    );
  }
}

class _AppBarBrand extends StatelessWidget {
  const _AppBarBrand();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const BrandLogo(height: 24, semanticLabel: 'Ventas Express'),
        const SizedBox(width: 8),
        Text(
          'Ventas Express',
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }
}
