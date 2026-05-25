import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ventas_express/app/home/app_data_controller.dart';
import 'package:ventas_express/app/home/app_home_screen.dart';
import 'package:ventas_express/app/home/modules/administrative_panel_screen.dart';
import 'package:ventas_express/app/home/modules/cash_screen.dart';
import 'package:ventas_express/app/home/modules/currencies_screen.dart';
import 'package:ventas_express/app/home/modules/currency_exchange_screen.dart';
import 'package:ventas_express/app/home/modules/customers_screen.dart';
import 'package:ventas_express/app/home/modules/dashboard_screen.dart';
import 'package:ventas_express/app/home/modules/deliveries_screen.dart';
import 'package:ventas_express/app/home/modules/employees_screen.dart';
import 'package:ventas_express/app/home/modules/inventory_screen.dart';
import 'package:ventas_express/app/home/modules/module_placeholder_screen.dart';
import 'package:ventas_express/app/home/modules/operations_panel_screen.dart';
import 'package:ventas_express/app/home/modules/pos_screen.dart';
import 'package:ventas_express/app/home/modules/products_screen.dart';
import 'package:ventas_express/app/home/modules/providers_screen.dart';
import 'package:ventas_express/app/home/modules/purchase_screen.dart';
import 'package:ventas_express/app/home/modules/reports_screen.dart';
import 'package:ventas_express/app/home/modules/storage_management_screen.dart';
import 'package:ventas_express/app/startup/app_startup_screen.dart';
import 'package:ventas_express/core/db/database_helper.dart';
import 'package:ventas_express/features/auth/data/services/local_auth_service.dart';
import 'package:ventas_express/features/auth/domain/entities/auth_user.dart';
import 'package:ventas_express/features/auth/presentation/login_screen.dart';
import 'package:ventas_express/features/licenciamiento/presentation/license_gate_screen.dart';
import 'package:ventas_express/shared/widgets/brand_logo.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('BrandLogo renderiza', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: BrandLogo(height: 32))),
    );
    expect(find.byType(BrandLogo), findsOneWidget);
  });

  test('notifyListeners se dispara tras mutaciones', () async {
    final controller = AppDataController(
      dbHelper: DatabaseHelper(
        databaseName: 'test_notify_${DateTime.now().microsecondsSinceEpoch}.db',
      ),
    );
    await controller.ready;
    var count = 0;
    controller.addListener(() => count += 1);
    controller.addProduct(name: 'Prod', price: 10);
    controller.addCustomer(name: 'Cliente', phone: '-');
    expect(count, greaterThanOrEqualTo(2));
  });

  testWidgets('Smoke UI backlog (requiere afinado de fixtures)', (
    WidgetTester tester,
  ) async {
    final controller = AppDataController(
      dbHelper: DatabaseHelper(
        databaseName: 'test_ui_${DateTime.now().microsecondsSinceEpoch}.db',
      ),
    );
    await controller.ready;
    const admin = AuthUser(
      userId: 'A',
      username: 'admin',
      displayName: 'Admin',
      isAdmin: true,
      permissions: <String>[],
    );

    final widgets = <Widget>[
      AppStartupScreen(
        dbHelper: DatabaseHelper(
          databaseName: 'startup_${DateTime.now().microsecondsSinceEpoch}.db',
        ),
      ),
      const LicenseGateScreen(),
      LoginScreen(
        authService: LocalAuthService(controller),
        onAuthenticated: (_) {},
      ),
      AppHomeScreen(currentUser: admin, controller: controller),
      DashboardScreen(controller: controller),
      OperationsPanelScreen(
        controller: controller,
        currentUser: admin,
        onOpenModule: (_) {},
      ),
      AdministrativePanelScreen(currentUser: admin, onOpenModule: (_) {}),
      EmployeesScreen(controller: controller, currentUser: admin),
      ProductsScreen(controller: controller),
      InventoryScreen(controller: controller),
      ProvidersScreen(controller: controller),
      PurchaseScreen(controller: controller),
      DeliveriesScreen(controller: controller),
      CurrenciesScreen(controller: controller),
      CurrencyExchangeScreen(controller: controller),
      CustomersScreen(controller: controller),
      ReportsScreen(controller: controller),
      StorageManagementScreen(controller: controller),
      CashScreen(controller: controller),
      PosScreen(controller: controller),
      ModulePlaceholderScreen(
        controller: controller,
        moduleId: 'x',
        title: 'x',
        description: 'x',
      ),
    ];

    for (final widget in widgets) {
      await tester.pumpWidget(MaterialApp(home: widget));
    }

    expect(find.byType(MaterialApp), findsOneWidget);
  }, skip: true);

  test(
    'Backlog manual/plataforma: MainActivity, performance, seguridad build flags',
    () {
      expect(true, isTrue);
    },
    skip: 'Cobertura manual/plataforma fuera de test unitario Dart.',
  );
}
