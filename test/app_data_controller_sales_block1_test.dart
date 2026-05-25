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
          'test_app_data_controller_sales_block1_${tag}_${DateTime.now().microsecondsSinceEpoch}.db',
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

  group('AppDataController: Ventas (bloque 1)', () {
    test(
      'recordSale registra venta completa y valida lineas vacias, cantidad invalida y stock insuficiente',
      () async {
        final controller = await buildController('record_sale_basic');

        controller.addProduct(name: 'Producto V1', price: 50);
        final productId = controller.products.first.id;
        controller.setStoreStock(productId: productId, quantity: 5);

        final emptyLines = controller.recordSale(
          customerName: 'Cliente A',
          lines: const <SaleLineItem>[],
        );
        expect(emptyLines, isFalse);

        final invalidQuantity = controller.recordSale(
          customerName: 'Cliente A',
          lines: <SaleLineItem>[
            SaleLineItem(
              productId: productId,
              productName: 'Producto V1',
              quantity: 0,
              unitPrice: 50,
            ),
          ],
        );
        expect(invalidQuantity, isFalse);

        final insufficientStock = controller.recordSale(
          customerName: 'Cliente A',
          lines: <SaleLineItem>[
            SaleLineItem(
              productId: productId,
              productName: 'Producto V1',
              quantity: 99,
              unitPrice: 50,
            ),
          ],
        );
        expect(insufficientStock, isFalse);

        controller.openCash(openingBalance: 100);

        final ok = controller.recordSale(
          customerName: 'Cliente A',
          lines: <SaleLineItem>[
            SaleLineItem(
              productId: productId,
              productName: 'Producto V1',
              quantity: 2,
              unitPrice: 50,
            ),
          ],
          paymentMethod: PaymentMethod.cash,
        );
        expect(ok, isTrue);

        expect(controller.sales.length, 1);
        final sale = controller.sales.first;
        expect(sale.id.startsWith('S-'), isTrue);
        expect(sale.total, closeTo(100, 0.000001));
        expect(sale.cashAmount, closeTo(100, 0.000001));
        expect(sale.transferAmount, 0);
        expect(sale.receiptNumber, greaterThan(0));

        expect(controller.receipts.length, 1);
        final receipt = controller.receipts.first;
        expect(receipt.saleId, sale.id);
        expect(receipt.receiptNumber, sale.receiptNumber);

        expect(controller.storeStockFor(productId), 3);
        expect(controller.cash.currentBalance, closeTo(200, 0.000001));
        expect(controller.operationLogs.first.type, 'venta');
      },
    );

    test(
      'recordSale con paymentMethod transfer deja cashAmount=0 y transferAmount=total',
      () async {
        final controller = await buildController('record_sale_transfer');

        controller.addProduct(name: 'Producto V2', price: 30);
        final productId = controller.products.first.id;
        controller.setStoreStock(productId: productId, quantity: 10);

        controller.openCash(openingBalance: 80);

        final ok = controller.recordSale(
          customerName: 'Cliente Transfer',
          lines: <SaleLineItem>[
            SaleLineItem(
              productId: productId,
              productName: 'Producto V2',
              quantity: 3,
              unitPrice: 30,
            ),
          ],
          paymentMethod: PaymentMethod.transfer,
        );
        expect(ok, isTrue);

        final sale = controller.sales.first;
        expect(sale.total, closeTo(90, 0.000001));
        expect(sale.cashAmount, 0);
        expect(sale.transferAmount, closeTo(90, 0.000001));

        expect(controller.cash.currentBalance, closeTo(80, 0.000001));
      },
    );

    test(
      'recordSale con paymentMethod cash deja cashAmount=total y transferAmount=0',
      () async {
        final controller = await buildController('record_sale_cash_mode');

        controller.addProduct(name: 'Producto V3', price: 40);
        final productId = controller.products.first.id;
        controller.setStoreStock(productId: productId, quantity: 10);

        controller.openCash(openingBalance: 20);

        final ok = controller.recordSale(
          customerName: 'Cliente Cash',
          lines: <SaleLineItem>[
            SaleLineItem(
              productId: productId,
              productName: 'Producto V3',
              quantity: 2,
              unitPrice: 40,
            ),
          ],
          paymentMethod: PaymentMethod.cash,
        );
        expect(ok, isTrue);

        final sale = controller.sales.first;
        expect(sale.total, closeTo(80, 0.000001));
        expect(sale.cashAmount, closeTo(80, 0.000001));
        expect(sale.transferAmount, 0);
        expect(controller.cash.currentBalance, closeTo(100, 0.000001));
      },
    );

    test(
      'recordSale con cashAmount/transferAmount explicitos usa valores proporcionados',
      () async {
        final controller = await buildController(
          'record_sale_explicit_amounts',
        );

        controller.addProduct(name: 'Producto V4', price: 50);
        final productId = controller.products.first.id;
        controller.setStoreStock(productId: productId, quantity: 10);

        controller.openCash(openingBalance: 10);

        final ok = controller.recordSale(
          customerName: 'Cliente Mixto',
          lines: <SaleLineItem>[
            SaleLineItem(
              productId: productId,
              productName: 'Producto V4',
              quantity: 2,
              unitPrice: 50,
            ),
          ],
          paymentMethod: PaymentMethod.transfer,
          cashAmount: 30,
          transferAmount: 70,
        );
        expect(ok, isTrue);

        final sale = controller.sales.first;
        expect(sale.total, closeTo(100, 0.000001));
        expect(sale.cashAmount, closeTo(30, 0.000001));
        expect(sale.transferAmount, closeTo(70, 0.000001));
        expect(controller.cash.currentBalance, closeTo(40, 0.000001));
      },
    );

    test('sales getter retorna lista inmutable', () async {
      final controller = await buildController('sales_getter');

      controller.addProduct(name: 'Producto V5', price: 15);
      final productId = controller.products.first.id;
      controller.setStoreStock(productId: productId, quantity: 10);
      controller.recordSale(
        customerName: 'Cliente Z',
        lines: <SaleLineItem>[
          SaleLineItem(
            productId: productId,
            productName: 'Producto V5',
            quantity: 1,
            unitPrice: 15,
          ),
        ],
      );

      final sales = controller.sales;
      expect(
        () => sales.add(
          SaleRecord(
            id: 'S-X',
            receiptNumber: 999,
            customerName: 'X',
            total: 1,
            paymentMethod: PaymentMethod.cash,
            cashAmount: 1,
            transferAmount: 0,
            lines: const <SaleLineItem>[],
            createdAt: DateTime.now(),
          ),
        ),
        throwsUnsupportedError,
      );
    });

    test('totalSales getter suma los totales de todas las ventas', () async {
      final controller = await buildController('total_sales_getter');

      controller.addProduct(name: 'Producto V6', price: 20);
      final productId = controller.products.first.id;
      controller.setStoreStock(productId: productId, quantity: 20);

      controller.recordSale(
        customerName: 'Cliente 1',
        lines: <SaleLineItem>[
          SaleLineItem(
            productId: productId,
            productName: 'Producto V6',
            quantity: 2,
            unitPrice: 20,
          ),
        ],
      );

      controller.recordSale(
        customerName: 'Cliente 2',
        lines: <SaleLineItem>[
          SaleLineItem(
            productId: productId,
            productName: 'Producto V6',
            quantity: 3,
            unitPrice: 20,
          ),
        ],
      );

      expect(controller.totalSales, closeTo(100, 0.000001));
    });

    test('receipts getter retorna lista inmutable', () async {
      final controller = await buildController('receipts_getter');

      controller.addProduct(name: 'Producto V7', price: 10);
      final productId = controller.products.first.id;
      controller.setStoreStock(productId: productId, quantity: 10);
      controller.recordSale(
        customerName: 'Cliente R',
        lines: <SaleLineItem>[
          SaleLineItem(
            productId: productId,
            productName: 'Producto V7',
            quantity: 1,
            unitPrice: 10,
          ),
        ],
      );

      final receipts = controller.receipts;
      expect(
        () => receipts.add(
          ReceiptRecord(
            id: 'R-X',
            saleId: 'S-X',
            receiptNumber: 999,
            customerName: 'X',
            total: 1,
            createdAt: DateTime.now(),
          ),
        ),
        throwsUnsupportedError,
      );
    });

    test(
      '_ensureReceiptRecords via restore crea receipts faltantes y ajusta contador al maximo',
      () async {
        final controller = await buildController('ensure_receipt_records');

        final restoreFile = File(
          '${Directory.systemTemp.path}/ve_restore_ensure_receipts_${DateTime.now().microsecondsSinceEpoch}.json',
        );
        await restoreFile.writeAsString(
          '{"sales":[{"id":"S-101","receiptNumber":101,"customerName":"A","total":20,"paymentMethod":"cash","cashAmount":20,"transferAmount":0,"lines":[],"createdAt":"2026-01-01T00:00:00.000Z"},{"id":"S-250","receiptNumber":250,"customerName":"B","total":30,"paymentMethod":"transfer","cashAmount":0,"transferAmount":30,"lines":[],"createdAt":"2026-01-01T00:00:00.000Z"}],"receipts":[{"id":"R-101","saleId":"S-101","receiptNumber":101,"customerName":"A","total":20,"createdAt":"2026-01-01T00:00:00.000Z"}],"products":[{"id":"P-1","name":"Producto","price":10,"stock":20,"barcode":null}],"warehouseStockByProductId":{"P-1":0}}',
        );

        addTearDown(() async {
          if (await restoreFile.exists()) {
            await restoreFile.delete();
          }
        });

        final restored = await controller.restoreBackupFromPath(
          restoreFile.path,
        );
        expect(restored, isTrue);

        final receiptBySaleId = <String, ReceiptRecord>{
          for (final receipt in controller.receipts) receipt.saleId: receipt,
        };
        expect(receiptBySaleId.containsKey('S-101'), isTrue);
        expect(receiptBySaleId.containsKey('S-250'), isTrue);
        expect(receiptBySaleId['S-250']!.receiptNumber, 250);

        final ok = controller.recordSale(
          customerName: 'Posterior',
          lines: <SaleLineItem>[
            SaleLineItem(
              productId: 'P-1',
              productName: 'Producto',
              quantity: 1,
              unitPrice: 10,
            ),
          ],
          paymentMethod: PaymentMethod.cash,
        );
        expect(ok, isTrue);
        expect(controller.sales.first.receiptNumber, greaterThan(250));
      },
    );
  });
}
