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
          'test_app_data_controller_cash_block1_${tag}_${DateTime.now().microsecondsSinceEpoch}.db',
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

  group('AppDataController: Caja (bloque 1)', () {
    test(
      'openCash abre caja con saldo inicial, sessionId, snapshot y traza',
      () async {
        final controller = await buildController('open_cash');

        controller.addProduct(name: 'Producto A', price: 100);
        controller.addProduct(name: 'Producto B', price: 200);
        final productA = controller.products[0].id;
        final productB = controller.products[1].id;

        controller.setStoreStock(productId: productA, quantity: 3);
        controller.setWarehouseStock(productId: productA, quantity: 7);
        controller.setStoreStock(productId: productB, quantity: 1);
        controller.setWarehouseStock(productId: productB, quantity: 5);

        controller.openCash(openingBalance: 150);

        expect(controller.cash.isOpen, isTrue);
        expect(controller.cash.openingBalance, 150);
        expect(controller.cash.currentBalance, 150);
        expect(controller.cash.sessionId, isNotNull);
        expect(controller.cash.sessionId!.startsWith('CS-'), isTrue);
        expect(controller.cash.movements, isEmpty);
        expect(controller.cash.openedAt, isNotNull);

        final snapshotsByProductId = <String, StockSnapshot>{
          for (final snapshot in controller.cash.openingStockSnapshots)
            snapshot.productId: snapshot,
        };
        expect(snapshotsByProductId.length, 2);
        expect(snapshotsByProductId[productA]!.storeStock, 3);
        expect(snapshotsByProductId[productA]!.warehouseStock, 7);
        expect(snapshotsByProductId[productB]!.storeStock, 1);
        expect(snapshotsByProductId[productB]!.warehouseStock, 5);

        expect(controller.operationLogs, isNotEmpty);
        expect(controller.operationLogs.first.type, 'caja_apertura');
      },
    );

    test(
      'closeCash cierra caja, calcula diferencias y retorna false si caja ya esta cerrada',
      () async {
        final controller = await buildController('close_cash');

        controller.addProduct(name: 'Producto C', price: 120);
        final productId = controller.products.first.id;
        controller.setStoreStock(productId: productId, quantity: 5);
        controller.setWarehouseStock(productId: productId, quantity: 7);

        controller.openCash(openingBalance: 100);

        final closed = controller.closeCash(
          realClosingBalance: 95,
          realStoreStockByProductId: <String, int>{productId: 4},
          realWarehouseStockByProductId: <String, int>{productId: 6},
        );
        expect(closed, isTrue);

        expect(controller.cash.isOpen, isFalse);
        expect(controller.cash.realClosingBalance, 95);
        expect(controller.cash.cashDifference, closeTo(-5, 0.000001));
        expect(controller.cash.closedAt, isNotNull);

        expect(controller.cash.stockDifferences.length, 1);
        final diff = controller.cash.stockDifferences.first;
        expect(diff.productId, productId);
        expect(diff.storeTheoretical, 5);
        expect(diff.warehouseTheoretical, 7);
        expect(diff.storeReal, 4);
        expect(diff.warehouseReal, 6);
        expect(diff.difference, -2);

        expect(controller.operationLogs.first.type, 'caja_cierre');

        final closingAgain = controller.closeCash(
          realClosingBalance: 10,
          realStoreStockByProductId: <String, int>{},
          realWarehouseStockByProductId: <String, int>{},
        );
        expect(closingAgain, isFalse);
      },
    );

    test(
      'addCashMovement agrega ingreso/egreso, actualiza saldo y no hace nada con caja cerrada',
      () async {
        final controller = await buildController('add_cash_movement');

        controller.addCashMovement(
          amount: 10,
          reason: 'sin abrir',
          isIncome: true,
        );
        expect(controller.cash.movements, isEmpty);
        expect(controller.cash.currentBalance, 0);

        controller.openCash(openingBalance: 50);
        controller.addCashMovement(
          amount: 20,
          reason: 'venta extra',
          isIncome: true,
        );
        controller.addCashMovement(amount: 5, reason: 'gasto', isIncome: false);

        expect(controller.cash.movements.length, 2);
        expect(controller.cash.currentBalance, closeTo(65, 0.000001));

        final first = controller.cash.movements[0];
        final second = controller.cash.movements[1];
        expect(first.amount, 20);
        expect(first.isIncome, isTrue);
        expect(first.reason, 'venta extra');
        expect(second.amount, 5);
        expect(second.isIncome, isFalse);
        expect(second.reason, 'gasto');

        expect(controller.operationLogs.first.type, 'caja_egreso');
      },
    );

    test('cash getter retorna la sesion actual', () async {
      final controller = await buildController('cash_getter');

      final initialCash = controller.cash;
      expect(initialCash.isOpen, isFalse);
      expect(initialCash.openingBalance, 0);
      expect(initialCash.currentBalance, 0);

      controller.openCash(openingBalance: 70);
      final openedCash = controller.cash;
      expect(openedCash.isOpen, isTrue);
      expect(openedCash.openingBalance, 70);
      expect(openedCash.currentBalance, 70);
      expect(openedCash.sessionId, isNotNull);
    });

    test('cashPaymentsCount cuenta ventas con cashAmount > 0', () async {
      final controller = await buildController('cash_payments_count');

      controller.addProduct(name: 'Producto D', price: 25);
      final productId = controller.products.first.id;
      controller.setStoreStock(productId: productId, quantity: 20);

      expect(controller.cashPaymentsCount, 0);

      controller.recordSale(
        customerName: 'Cliente cash',
        lines: <SaleLineItem>[
          SaleLineItem(
            productId: productId,
            productName: 'Producto D',
            quantity: 2,
            unitPrice: 25,
          ),
        ],
        paymentMethod: PaymentMethod.cash,
      );

      controller.recordSale(
        customerName: 'Cliente transfer',
        lines: <SaleLineItem>[
          SaleLineItem(
            productId: productId,
            productName: 'Producto D',
            quantity: 1,
            unitPrice: 25,
          ),
        ],
        paymentMethod: PaymentMethod.transfer,
      );

      controller.recordSale(
        customerName: 'Cliente mixto',
        lines: <SaleLineItem>[
          SaleLineItem(
            productId: productId,
            productName: 'Producto D',
            quantity: 2,
            unitPrice: 25,
          ),
        ],
        paymentMethod: PaymentMethod.cash,
        cashAmount: 30,
        transferAmount: 20,
      );

      expect(controller.cashPaymentsCount, 2);
    });

    test(
      'transferPaymentsCount cuenta ventas con transferAmount > 0',
      () async {
        final controller = await buildController('transfer_payments_count');

        controller.addProduct(name: 'Producto E', price: 40);
        final productId = controller.products.first.id;
        controller.setStoreStock(productId: productId, quantity: 20);

        expect(controller.transferPaymentsCount, 0);

        controller.recordSale(
          customerName: 'Cliente transfer',
          lines: <SaleLineItem>[
            SaleLineItem(
              productId: productId,
              productName: 'Producto E',
              quantity: 2,
              unitPrice: 40,
            ),
          ],
          paymentMethod: PaymentMethod.transfer,
        );

        controller.recordSale(
          customerName: 'Cliente cash',
          lines: <SaleLineItem>[
            SaleLineItem(
              productId: productId,
              productName: 'Producto E',
              quantity: 1,
              unitPrice: 40,
            ),
          ],
          paymentMethod: PaymentMethod.cash,
        );

        controller.recordSale(
          customerName: 'Cliente mixto',
          lines: <SaleLineItem>[
            SaleLineItem(
              productId: productId,
              productName: 'Producto E',
              quantity: 2,
              unitPrice: 40,
            ),
          ],
          paymentMethod: PaymentMethod.transfer,
          cashAmount: 20,
          transferAmount: 60,
        );

        expect(controller.transferPaymentsCount, 2);
      },
    );
  });
}
