import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ventas_express/app/home/app_data_controller.dart';
import 'package:ventas_express/core/db/database_helper.dart';
import 'package:ventas_express/features/auth/data/services/local_auth_service.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> cleanupDb(DatabaseHelper dbHelper) async {
    await dbHelper.close();
    final dbPath = await dbHelper.databasePath;
    for (final suffix in <String>['', '-wal', '-shm', '-journal']) {
      final file = File('$dbPath$suffix');
      try {
        await file.delete();
      } on FileSystemException {
        // Ignore: another handle may have removed the sidecar already.
      }
    }
  }

  Future<AppDataController> buildController(String tag) async {
    final dbHelper = DatabaseHelper(
      databaseName:
          'test_flows_persistence_edge_${tag}_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    final controller = AppDataController(dbHelper: dbHelper);
    await controller.ready;
    addTearDown(() async {
      controller.dispose();
      await cleanupDb(dbHelper);
    });
    return controller;
  }

  group('Flujos/persistencia/edge', () {
    test(
      'cambio de moneda base recalcula productos/proveedores/ventas/compras/caja',
      () async {
        final controller = await buildController('base_currency_all');
        controller.addCurrency(name: 'USD', code: 'USD', rateToBase: 1);
        controller.addCurrency(name: 'CUP', code: 'CUP', rateToBase: 1 / 500);
        final usd = controller.currencies.firstWhere((c) => c.code == 'USD');
        final cup = controller.currencies.firstWhere((c) => c.code == 'CUP');

        controller.addProduct(name: 'Arroz', price: 1);
        final productId = controller.products.first.id;
        controller.setStoreStock(productId: productId, quantity: 10);

        controller.addProvider(
          name: 'Prov',
          offers: <ProviderProductOffer>[
            ProviderProductOffer(
              productId: productId,
              purchasePrice: 0.5,
              deliveryPrice: 0.6,
            ),
          ],
        );
        final providerId = controller.providers.first.id;

        controller.openCash(openingBalance: 100);
        controller.recordSale(
          customerName: 'Cliente',
          lines: <SaleLineItem>[
            SaleLineItem(
              productId: productId,
              productName: 'Arroz',
              quantity: 1,
              unitPrice: 1,
            ),
          ],
          paymentMethod: PaymentMethod.cash,
        );
        controller.recordPurchase(
          providerId: providerId,
          currencyId: usd.id,
          quantitiesByProductId: <String, int>{productId: 2},
        );

        final changed = controller.setBaseCurrency(cup.id);
        expect(changed, isTrue);
        expect(controller.products.first.price, closeTo(500, 0.01));
        expect(
          controller.providers.first.offers.first.purchasePrice,
          closeTo(250, 0.01),
        );
        expect(controller.sales.first.total, closeTo(500, 0.01));
        expect(
          controller.purchases.first.lines.first.purchasePrice,
          closeTo(250, 0.01),
        );
        expect(controller.cash.currentBalance, greaterThan(0));
      },
    );

    test('flujo crear trabajador con permisos y autenticar', () async {
      final controller = await buildController('worker_permissions');
      final auth = LocalAuthService(controller);
      final created = await auth.createInitialAdmin(
        username: 'admin',
        name: 'Administrador',
        password: '1234',
      );
      expect(created, isTrue);
      controller.addWorker(
        username: 'worker',
        name: 'Trabajador',
        password: '1234',
        permissions: const <String>['pos', 'compras'],
      );

      final user = await auth.authenticate(
        username: 'worker',
        password: '1234',
      );
      expect(user, isNotNull);
      expect(user!.hasPermission('pos'), isTrue);
      expect(user.hasPermission('usuarios'), isFalse);
    });

    test('flujo proveedor->compra->entrega actualiza stock', () async {
      final controller = await buildController('purchase_delivery_flow');
      controller.addCurrency(name: 'USD', code: 'USD', rateToBase: 1);
      controller.addProduct(name: 'Cafe', price: 10);
      final productId = controller.products.first.id;
      controller.addProvider(
        name: 'Prov',
        offers: <ProviderProductOffer>[
          ProviderProductOffer(productId: productId, purchasePrice: 5),
        ],
      );

      final ok = controller.recordPurchase(
        providerId: controller.providers.first.id,
        currencyId: controller.baseCurrency.id,
        quantitiesByProductId: <String, int>{productId: 4},
      );
      expect(ok, isTrue);
      final purchaseId = controller.purchases.first.id;
      expect(
        controller.completeDelivery(
          purchaseId: purchaseId,
          destination: InventoryDestination.store,
        ),
        isTrue,
      );
      expect(controller.storeStockFor(productId), 4);
    });

    test('flujo cliente + venta + historial cliente', () async {
      final controller = await buildController('customer_sale_history');
      controller.addCustomer(name: 'Ana', phone: '-');
      final customerId = controller.customers.first.id;
      controller.addProduct(name: 'Pan', price: 2);
      final productId = controller.products.first.id;
      controller.setStoreStock(productId: productId, quantity: 10);

      final ok = controller.recordSale(
        customerName: 'Ana',
        customerId: customerId,
        lines: <SaleLineItem>[
          SaleLineItem(
            productId: productId,
            productName: 'Pan',
            quantity: 3,
            unitPrice: 2,
          ),
        ],
      );
      expect(ok, isTrue);
      expect(controller.salesByCustomer(customerId).length, 1);
      expect(controller.totalSpentByCustomer(customerId), closeTo(6, 0.0001));
    });

    test('cambio de divisas afecta caja y personal no afecta', () async {
      final controller = await buildController('exchange_cash');
      controller.addCurrency(name: 'USD', code: 'USD', rateToBase: 1);
      controller.addCurrency(name: 'CUP', code: 'CUP', rateToBase: 1 / 500);
      final usd = controller.currencies.firstWhere((c) => c.code == 'USD').id;
      final cup = controller.currencies.firstWhere((c) => c.code == 'CUP').id;
      controller.openCash(openingBalance: 100);

      final personal = controller.recordCurrencyExchange(
        fromCurrencyId: usd,
        toCurrencyId: cup,
        fromAmount: 1,
        affectsCashBalance: false,
      );
      expect(personal, isNotNull);
      final balanceAfterPersonal = controller.cash.currentBalance;

      final cash = controller.recordCurrencyExchange(
        fromCurrencyId: usd,
        toCurrencyId: cup,
        fromAmount: 2,
        affectsCashBalance: true,
      );
      expect(cash, isNotNull);
      expect(controller.cash.currentBalance, lessThan(balanceAfterPersonal));
    });

    test('flujo backup->restore recupera datos', () async {
      final controller = await buildController('backup_restore_flow');
      controller.addProduct(name: 'Prod', price: 3);
      final backupPath = await controller.createBackup(
        directoryPath: Directory.systemTemp.path,
      );
      expect(backupPath, isNotNull);

      controller.addProduct(name: 'Temporal', price: 5);
      expect(controller.products.length, 2);

      final restored = await controller.restoreBackupFromPath(backupPath!);
      expect(restored, isTrue);
      expect(controller.products.length, 1);

      final backup = File(backupPath);
      final meta = File('$backupPath.meta');
      if (await backup.exists()) await backup.delete();
      if (await meta.exists()) await meta.delete();
    });

    test('flujo purge conserva fuera de rango y borra en rango', () async {
      final controller = await buildController('purge_range');
      controller.addProduct(name: 'Prod', price: 4);
      final productId = controller.products.first.id;
      controller.setStoreStock(productId: productId, quantity: 5);
      controller.recordSale(
        customerName: 'C',
        lines: <SaleLineItem>[
          SaleLineItem(
            productId: productId,
            productName: 'Prod',
            quantity: 1,
            unitPrice: 4,
          ),
        ],
      );

      final removed = controller.purgeOperationalData(
        startDate: DateTime.now().subtract(const Duration(days: 1)),
        endDate: DateTime.now().add(const Duration(days: 1)),
      );
      expect(removed, greaterThan(0));
      expect(controller.sales, isEmpty);
    });

    test(
      'persistencia producto/venta/caja/permisos/notas/counters entre reinicios',
      () async {
        final dbName =
            'test_persistence_${DateTime.now().microsecondsSinceEpoch}.db';
        final dbHelper = DatabaseHelper(databaseName: dbName);
        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        controller.addCurrency(name: 'USD', code: 'USD', rateToBase: 1);
        controller.addProduct(name: 'Prod', price: 10);
        final pid = controller.products.first.id;
        controller.setStoreStock(productId: pid, quantity: 10);
        controller.recordSale(
          customerName: 'Cliente',
          lines: <SaleLineItem>[
            SaleLineItem(
              productId: pid,
              productName: 'Prod',
              quantity: 1,
              unitPrice: 10,
            ),
          ],
        );
        controller.openCash(openingBalance: 40);
        controller.createInitialAdmin(
          username: 'admin',
          name: 'Admin',
          password: '1234',
        );
        controller.addWorker(
          username: 'w',
          name: 'W',
          password: '1234',
          permissions: const <String>['pos'],
        );
        controller.saveModuleNote(moduleId: 'mod1', note: 'nota persistente');
        final nextIdBefore = controller.nextId();
        final receiptBefore = controller.sales.first.receiptNumber;
        await Future<void>.delayed(const Duration(milliseconds: 120));
        controller.dispose();
        await dbHelper.close();

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelperReload = DatabaseHelper(databaseName: dbName);
        final reload = AppDataController(dbHelper: dbHelperReload);
        await reload.ready;

        expect(reload.products.any((p) => p.id == pid), isTrue);
        expect(reload.sales.isNotEmpty, isTrue);
        expect(reload.cash.isOpen, isTrue);
        expect(reload.workers.any((w) => w.username == 'w'), isTrue);
        expect(reload.noteForModule('mod1'), 'nota persistente');
        expect(reload.nextId(), greaterThan(nextIdBefore));
        expect(reload.sales.first.receiptNumber, receiptBefore);

        reload.dispose();
        await cleanupDb(dbHelperReload);
      },
    );

    test('edge: snapshots y validaciones comunes', () async {
      final controller = await buildController('edge_snapshots');
      controller.addProduct(name: 'P1', price: 8);
      final p1 = controller.products.first.id;
      controller.setStoreStock(productId: p1, quantity: 2);
      controller.addCustomer(name: 'Cliente', phone: '-');
      final customerId = controller.customers.first.id;
      controller.addCurrency(name: 'USD', code: 'USD', rateToBase: 1);
      controller.addProvider(
        name: 'Prov',
        offers: <ProviderProductOffer>[
          ProviderProductOffer(productId: p1, purchasePrice: 4),
        ],
      );
      final providerId = controller.providers.first.id;

      controller.recordSale(
        customerName: 'Cliente',
        customerId: customerId,
        lines: <SaleLineItem>[
          SaleLineItem(
            productId: p1,
            productName: 'P1',
            quantity: 1,
            unitPrice: 8,
          ),
        ],
      );
      controller.recordPurchase(
        providerId: providerId,
        currencyId: controller.baseCurrency.id,
        quantitiesByProductId: <String, int>{p1: 1},
      );

      expect(controller.deleteProduct(p1), isTrue);
      expect(controller.sales.first.lines.first.productName, 'P1');

      expect(controller.deleteCustomer(customerId), isTrue);
      expect(controller.sales.first.customerName, 'Cliente');

      expect(controller.deleteProvider(providerId), isTrue);
      expect(controller.purchases.first.providerName, 'Prov');

      expect(
        controller.closeCash(
          realClosingBalance: 0,
          realStoreStockByProductId: <String, int>{},
          realWarehouseStockByProductId: <String, int>{},
        ),
        isFalse,
      );
      expect(
        controller.recordSale(
          customerName: 'x',
          lines: <SaleLineItem>[
            SaleLineItem(
              productId: 'nope',
              productName: 'x',
              quantity: 1,
              unitPrice: 1,
            ),
          ],
        ),
        isFalse,
      );
      expect(
        controller.transferFromWarehouseToStore(
          productId: 'missing',
          quantity: 0,
        ),
        isFalse,
      );
      expect(
        controller.transferFromWarehouseToStore(
          productId: 'missing',
          quantity: -1,
        ),
        isFalse,
      );

      final base = controller.baseCurrency.id;
      expect(
        controller.recordCurrencyExchange(
          fromCurrencyId: base,
          toCurrencyId: base,
          fromAmount: 1,
        ),
        isNull,
      );
      expect(
        controller.recordCurrencyExchange(
          fromCurrencyId: base,
          toCurrencyId: base,
          fromAmount: 0,
        ),
        isNull,
      );

      final purgeInvalid = controller.purgeOperationalData(
        startDate: DateTime(2026, 1, 2),
        endDate: DateTime(2026, 1, 1),
      );
      expect(purgeInvalid, 0);

      final purgeNoMatch = controller.purgeOperationalData(
        startDate: DateTime(2000, 1, 1),
        endDate: DateTime(2000, 1, 2),
      );
      expect(purgeNoMatch, 0);
    });

    test('edge: restore corrupto o json invalido retorna false', () async {
      final controller = await buildController('edge_restore_invalid');
      final corrupt = File(
        '${Directory.systemTemp.path}/ve_corrupt_${DateTime.now().microsecondsSinceEpoch}.vxb',
      );
      await corrupt.writeAsString('no sqlite');
      final jsonInvalid = File(
        '${Directory.systemTemp.path}/ve_invalid_${DateTime.now().microsecondsSinceEpoch}.json',
      );
      await jsonInvalid.writeAsString('{broken json');

      expect(await controller.restoreBackupFromPath(corrupt.path), isFalse);
      expect(await controller.restoreBackupFromPath(jsonInvalid.path), isFalse);

      if (await corrupt.exists()) await corrupt.delete();
      if (await jsonInvalid.exists()) await jsonInvalid.delete();
    });

    test('iniciar con SharedPreferences corrupto no crashea', () async {
      final dbName =
          'test_corrupt_prefs_${DateTime.now().microsecondsSinceEpoch}.db';
      SharedPreferences.setMockInitialValues(<String, Object>{
        'ventas_express_app_data_v1': '{ json inválido',
      });
      final dbHelper = DatabaseHelper(databaseName: dbName);
      final controller = AppDataController(dbHelper: dbHelper);
      await controller.ready;
      expect(controller.products, isEmpty);
      expect(controller.workers, isEmpty);
      controller.dispose();
      await cleanupDb(dbHelper);
    });
  });
}
