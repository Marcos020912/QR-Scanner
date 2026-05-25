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
          'test_app_data_controller_products_inventory_block1_${tag}_${DateTime.now().microsecondsSinceEpoch}.db',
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

  group('AppDataController: Productos e inventario (bloque 1)', () {
    test(
      'addProduct agrega producto con stock 0, ID generado y barcode opcional',
      () async {
        final controller = await buildController('add_product');

        controller.addProduct(name: 'Arroz', price: 250, barcode: ' 12345 ');
        controller.addProduct(name: 'Frijoles', price: 300, barcode: '   ');

        expect(controller.products.length, 2);

        final first = controller.products.first;
        final second = controller.products[1];

        expect(first.id.startsWith('P-'), isTrue);
        expect(first.stock, 0);
        expect(first.barcode, '12345');
        expect(controller.warehouseStockFor(first.id), 0);

        expect(second.id.startsWith('P-'), isTrue);
        expect(second.stock, 0);
        expect(second.barcode, isNull);
        expect(controller.warehouseStockFor(second.id), 0);
      },
    );

    test(
      'updateProduct actualiza nombre/precio/barcode, clearBarcode funciona y retorna false si no existe',
      () async {
        final controller = await buildController('update_product');
        controller.addProduct(name: 'Cafe', price: 120, barcode: 'ABC');

        final productId = controller.products.first.id;

        final updated = controller.updateProduct(
          productId: productId,
          name: 'Cafe molido',
          price: 150,
          barcode: ' ZX-99 ',
        );
        expect(updated, isTrue);

        final edited = controller.products.firstWhere(
          (ProductItem product) => product.id == productId,
        );
        expect(edited.name, 'Cafe molido');
        expect(edited.price, 150);
        expect(edited.barcode, 'ZX-99');

        final cleared = controller.updateProduct(
          productId: productId,
          name: 'Cafe molido',
          price: 150,
          barcode: '   ',
        );
        expect(cleared, isTrue);

        final afterClear = controller.products.firstWhere(
          (ProductItem product) => product.id == productId,
        );
        expect(afterClear.barcode, isNull);

        final missing = controller.updateProduct(
          productId: 'P-404',
          name: 'No existe',
          price: 1,
          barcode: null,
        );
        expect(missing, isFalse);
      },
    );

    test(
      'deleteProduct elimina producto y retorna false si no existe',
      () async {
        final controller = await buildController('delete_product');
        controller.addProduct(name: 'Leche', price: 200, barcode: 'LEC-1');
        controller.addProduct(name: 'Pan', price: 80, barcode: 'PAN-1');

        final productId = controller.products.first.id;

        final deleted = controller.deleteProduct(productId);
        expect(deleted, isTrue);
        expect(
          controller.products.any(
            (ProductItem product) => product.id == productId,
          ),
          isFalse,
        );
        expect(controller.warehouseStockFor(productId), 0);

        final missing = controller.deleteProduct('P-404');
        expect(missing, isFalse);
      },
    );

    test('warehouseStockFor retorna stock almacen y 0 si no existe', () async {
      final controller = await buildController('warehouse_stock_for');
      controller.addProduct(name: 'Aceite', price: 350);
      final productId = controller.products.first.id;

      expect(controller.warehouseStockFor(productId), 0);
      final updated = controller.setWarehouseStock(
        productId: productId,
        quantity: 14,
      );
      expect(updated, isTrue);
      expect(controller.warehouseStockFor(productId), 14);
      expect(controller.warehouseStockFor('P-UNKNOWN'), 0);
    });

    test(
      'storeStockFor retorna stock tienda y 0 si producto no existe',
      () async {
        final controller = await buildController('store_stock_for');
        controller.addProduct(name: 'Galletas', price: 120);
        final productId = controller.products.first.id;

        expect(controller.storeStockFor(productId), 0);
        final updated = controller.setStoreStock(
          productId: productId,
          quantity: 9,
        );
        expect(updated, isTrue);
        expect(controller.storeStockFor(productId), 9);

        expect(controller.storeStockFor('P-UNKNOWN'), 0);
      },
    );

    test(
      'setWarehouseStock actualiza stock de almacen y retorna false si producto no existe o cantidad es negativa',
      () async {
        final controller = await buildController('set_warehouse_stock');
        controller.addProduct(name: 'Azucar', price: 180);
        final productId = controller.products.first.id;

        final updated = controller.setWarehouseStock(
          productId: productId,
          quantity: 25,
        );
        expect(updated, isTrue);
        expect(controller.warehouseStockFor(productId), 25);

        final missing = controller.setWarehouseStock(
          productId: 'P-404',
          quantity: 10,
        );
        expect(missing, isFalse);

        final negative = controller.setWarehouseStock(
          productId: productId,
          quantity: -1,
        );
        expect(negative, isFalse);
      },
    );

    test(
      'setStoreStock actualiza stock de tienda y retorna false si producto no existe o cantidad es negativa',
      () async {
        final controller = await buildController('set_store_stock');
        controller.addProduct(name: 'Sal', price: 60);
        final productId = controller.products.first.id;

        final updated = controller.setStoreStock(
          productId: productId,
          quantity: 12,
        );
        expect(updated, isTrue);
        expect(controller.storeStockFor(productId), 12);

        final missing = controller.setStoreStock(
          productId: 'P-404',
          quantity: 4,
        );
        expect(missing, isFalse);

        final negative = controller.setStoreStock(
          productId: productId,
          quantity: -3,
        );
        expect(negative, isFalse);
      },
    );

    test(
      'transferFromWarehouseToStore transfiere correctamente y valida cantidad/producto/stock',
      () async {
        final controller = await buildController('transfer_warehouse_to_store');
        controller.addProduct(name: 'Huevos', price: 420);
        final productId = controller.products.first.id;

        controller.setWarehouseStock(productId: productId, quantity: 10);
        controller.setStoreStock(productId: productId, quantity: 2);

        final success = controller.transferFromWarehouseToStore(
          productId: productId,
          quantity: 4,
        );
        expect(success, isTrue);
        expect(controller.warehouseStockFor(productId), 6);
        expect(controller.storeStockFor(productId), 6);

        expect(
          controller.transferFromWarehouseToStore(
            productId: productId,
            quantity: 0,
          ),
          isFalse,
        );
        expect(
          controller.transferFromWarehouseToStore(
            productId: productId,
            quantity: -2,
          ),
          isFalse,
        );
        expect(
          controller.transferFromWarehouseToStore(
            productId: 'P-404',
            quantity: 1,
          ),
          isFalse,
        );
        expect(
          controller.transferFromWarehouseToStore(
            productId: productId,
            quantity: 999,
          ),
          isFalse,
        );
      },
    );

    test('products getter retorna lista inmutable', () async {
      final controller = await buildController('products_getter');
      controller.addProduct(name: 'Mantequilla', price: 500);

      final products = controller.products;
      expect(
        () => products.add(
          ProductItem(id: 'P-X', name: 'X', price: 1, stock: 0, barcode: null),
        ),
        throwsUnsupportedError,
      );
    });

    test(
      '_convertBaseAmountsForNewBase via setBaseCurrency recalcula productos, proveedores, ventas, compras y caja',
      () async {
        final controller = await buildController('convert_base_amounts');

        controller.addCurrency(name: 'Dolar', code: 'USD', rateToBase: 1);
        controller.addCurrency(
          name: 'Peso cubano',
          code: 'CUP',
          rateToBase: 1 / 500,
        );

        controller.addProduct(name: 'P1', price: 2);
        controller.addProduct(name: 'P2', price: 4);
        final productOneId = controller.products[0].id;
        final productTwoId = controller.products[1].id;

        controller.addProvider(
          name: 'Proveedor A',
          offers: <ProviderProductOffer>[
            ProviderProductOffer(
              productId: productOneId,
              purchasePrice: 1.5,
              deliveryPrice: 0.5,
            ),
          ],
        );

        controller.setStoreStock(productId: productOneId, quantity: 10);
        controller.recordSale(
          customerName: 'Cliente X',
          customerId: null,
          lines: <SaleLineItem>[
            SaleLineItem(
              productId: productOneId,
              productName: 'P1',
              quantity: 2,
              unitPrice: 2,
            ),
          ],
          paymentMethod: PaymentMethod.cash,
        );

        final usdId = controller.currencies
            .firstWhere((CurrencyItem currency) => currency.code == 'USD')
            .id;
        final cupId = controller.currencies
            .firstWhere((CurrencyItem currency) => currency.code == 'CUP')
            .id;
        final providerId = controller.providers.first.id;
        controller.recordPurchase(
          providerId: providerId,
          currencyId: usdId,
          quantitiesByProductId: <String, int>{productOneId: 3},
        );

        controller.openCash(openingBalance: 10);
        controller.addCashMovement(
          amount: 2,
          reason: 'ajuste',
          isIncome: false,
        );

        final changed = controller.setBaseCurrency(cupId);
        expect(changed, isTrue);

        final productOne = controller.products.firstWhere(
          (ProductItem product) => product.id == productOneId,
        );
        final productTwo = controller.products.firstWhere(
          (ProductItem product) => product.id == productTwoId,
        );
        expect(productOne.price, closeTo(1000, 0.000001));
        expect(productTwo.price, closeTo(2000, 0.000001));

        final offer = controller.providers.first.offers.first;
        expect(offer.purchasePrice, closeTo(750, 0.000001));
        expect(offer.deliveryPrice, closeTo(250, 0.000001));

        final sale = controller.sales.first;
        expect(sale.total, closeTo(2000, 0.000001));
        expect(sale.cashAmount, closeTo(2000, 0.000001));
        expect(sale.lines.first.unitPrice, closeTo(1000, 0.000001));

        final purchase = controller.purchases.first;
        expect(purchase.lines.first.purchasePrice, closeTo(750, 0.000001));
        expect(purchase.currencyRateToBase, closeTo(500, 0.000001));

        expect(controller.cash.openingBalance, closeTo(5000, 0.000001));
        expect(controller.cash.currentBalance, closeTo(4000, 0.000001));
        expect(controller.cash.movements.first.amount, closeTo(1000, 0.000001));
      },
    );
  });
}
