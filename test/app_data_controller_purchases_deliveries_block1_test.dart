import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ventas_express/app/home/app_data_controller.dart';
import 'package:ventas_express/core/db/database_helper.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<AppDataController> buildController(String tag) async {
    final dbHelper = DatabaseHelper(
      databaseName:
          'test_app_data_controller_purchases_deliveries_block1_${tag}_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    final controller = AppDataController(dbHelper: dbHelper);
    await controller.ready;

    addTearDown(() async {
      controller.dispose();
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
    });

    return controller;
  }

  void seedPurchasePrerequisites(AppDataController controller) {
    controller.addCurrency(name: 'Dolar', code: 'USD', rateToBase: 1);
    controller.addProduct(name: 'Producto P1', price: 50);
    controller.addProduct(name: 'Producto P2', price: 30);

    final p1 = controller.products[0].id;
    final p2 = controller.products[1].id;

    controller.addProvider(
      name: 'Proveedor Compra',
      offers: <ProviderProductOffer>[
        ProviderProductOffer(productId: p1, purchasePrice: 20),
        ProviderProductOffer(productId: p2, purchasePrice: 10),
      ],
    );
  }

  group('AppDataController: Compras y entregas (bloque 1)', () {
    test(
      'recordPurchase registra compra pending y retorna false con cantidades invalidas o proveedor inexistente',
      () async {
        final controller = await buildController('record_purchase');
        seedPurchasePrerequisites(controller);

        final providerId = controller.providers.first.id;
        final currencyId = controller.baseCurrency.id;
        final p1 = controller.products[0].id;
        final p2 = controller.products[1].id;

        final ok = controller.recordPurchase(
          providerId: providerId,
          currencyId: currencyId,
          quantitiesByProductId: <String, int>{p1: 3, p2: 2},
        );
        expect(ok, isTrue);
        expect(controller.purchases.length, 1);

        final purchase = controller.purchases.first;
        expect(purchase.id.startsWith('PC-'), isTrue);
        expect(purchase.status, DeliveryStatus.pending);
        expect(purchase.lines.length, 2);
        expect(controller.operationLogs.first.type, 'compra');

        expect(
          controller.recordPurchase(
            providerId: 'PR-404',
            currencyId: currencyId,
            quantitiesByProductId: <String, int>{p1: 1},
          ),
          isFalse,
        );
        expect(
          controller.recordPurchase(
            providerId: providerId,
            currencyId: currencyId,
            quantitiesByProductId: <String, int>{p1: 0},
          ),
          isFalse,
        );
      },
    );

    test(
      'completeDelivery completa entrega, actualiza stock en destino y retorna false si compra no existe o no pending',
      () async {
        final controller = await buildController('complete_delivery');
        seedPurchasePrerequisites(controller);

        final providerId = controller.providers.first.id;
        final currencyId = controller.baseCurrency.id;
        final p1 = controller.products[0].id;

        controller.recordPurchase(
          providerId: providerId,
          currencyId: currencyId,
          quantitiesByProductId: <String, int>{p1: 4},
        );
        final purchaseId = controller.purchases.first.id;

        final completed = controller.completeDelivery(
          purchaseId: purchaseId,
          destination: InventoryDestination.warehouse,
        );
        expect(completed, isTrue);
        expect(controller.purchases.first.status, DeliveryStatus.completed);
        expect(
          controller.purchases.first.destination,
          InventoryDestination.warehouse,
        );
        expect(controller.warehouseStockFor(p1), 4);
        expect(controller.operationLogs.first.type, 'entrega_confirmada');

        expect(
          controller.completeDelivery(
            purchaseId: purchaseId,
            destination: InventoryDestination.store,
          ),
          isFalse,
        );
        expect(
          controller.completeDelivery(
            purchaseId: 'PC-404',
            destination: InventoryDestination.store,
          ),
          isFalse,
        );
      },
    );

    test(
      'cancelDelivery cancela entrega pending y retorna false si compra no existe o no pending',
      () async {
        final controller = await buildController('cancel_delivery');
        seedPurchasePrerequisites(controller);

        final providerId = controller.providers.first.id;
        final currencyId = controller.baseCurrency.id;
        final p1 = controller.products[0].id;

        controller.recordPurchase(
          providerId: providerId,
          currencyId: currencyId,
          quantitiesByProductId: <String, int>{p1: 2},
        );
        final purchaseId = controller.purchases.first.id;

        final canceled = controller.cancelDelivery(purchaseId);
        expect(canceled, isTrue);
        expect(controller.purchases.first.status, DeliveryStatus.canceled);
        expect(controller.purchases.first.resolvedAt, isNotNull);
        expect(controller.operationLogs.first.type, 'entrega_cancelada');

        expect(controller.cancelDelivery(purchaseId), isFalse);
        expect(controller.cancelDelivery('PC-404'), isFalse);
      },
    );

    test(
      'pendingDeliveries getter filtra compras con status pending',
      () async {
        final controller = await buildController('pending_deliveries_getter');
        seedPurchasePrerequisites(controller);

        final providerId = controller.providers.first.id;
        final currencyId = controller.baseCurrency.id;
        final p1 = controller.products[0].id;

        controller.recordPurchase(
          providerId: providerId,
          currencyId: currencyId,
          quantitiesByProductId: <String, int>{p1: 2},
        );
        controller.recordPurchase(
          providerId: providerId,
          currencyId: currencyId,
          quantitiesByProductId: <String, int>{p1: 3},
        );

        final firstPurchaseId = controller.purchases.last.id;
        controller.completeDelivery(
          purchaseId: firstPurchaseId,
          destination: InventoryDestination.store,
        );

        expect(controller.purchases.length, 2);
        expect(controller.pendingDeliveries.length, 1);
        expect(controller.pendingDeliveries.first.isPending, isTrue);
        expect(
          controller.pendingDeliveries.first.id,
          controller.purchases.first.id,
        );
      },
    );

    test('purchases getter retorna lista inmutable', () async {
      final controller = await buildController('purchases_getter');
      seedPurchasePrerequisites(controller);

      final providerId = controller.providers.first.id;
      final currencyId = controller.baseCurrency.id;
      final p1 = controller.products[0].id;

      controller.recordPurchase(
        providerId: providerId,
        currencyId: currencyId,
        quantitiesByProductId: <String, int>{p1: 1},
      );

      final purchases = controller.purchases;
      expect(
        () => purchases.add(
          PurchaseRecord(
            id: 'PC-X',
            providerId: providerId,
            providerName: 'X',
            currencyId: currencyId,
            currencyCode: 'USD',
            currencyRateToBase: 1,
            lines: const <PurchaseLineItem>[],
            createdAt: DateTime.now(),
            status: DeliveryStatus.pending,
          ),
        ),
        throwsUnsupportedError,
      );
    });
  });
}
