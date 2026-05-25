import 'dart:convert';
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

  Future<void> deleteDbFiles(DatabaseHelper dbHelper) async {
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

  Future<(AppDataController, DatabaseHelper)> buildControllerWithLegacyState({
    required String dbName,
    required Map<String, dynamic> legacyState,
  }) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'ventas_express_app_data_v1': jsonEncode(legacyState),
    });
    final dbHelper = DatabaseHelper(databaseName: dbName);
    final controller = AppDataController(dbHelper: dbHelper);
    await controller.ready;
    return (controller, dbHelper);
  }

  group('AppDataController: Serializacion JSON (bloque 1)', () {
    test(
      '_productToJson/_productFromJson roundtrip via legacy JSON -> SQLite -> reload',
      () async {
        final dbName =
            'test_json_product_${DateTime.now().microsecondsSinceEpoch}.db';
        final (
          controller,
          firstDbHelper,
        ) = await buildControllerWithLegacyState(
          dbName: dbName,
          legacyState: <String, dynamic>{
            'counter': 1001,
            'products': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'P-JS1',
                'name': 'Producto JSON',
                'price': 99.5,
                'stock': 4,
                'barcode': 'JS-001',
              },
            ],
            'warehouseStockByProductId': <String, dynamic>{'P-JS1': 7},
          },
        );

        expect(controller.products.length, 1);
        final product = controller.products.first;
        expect(product.id, 'P-JS1');
        expect(product.name, 'Producto JSON');
        expect(product.price, closeTo(99.5, 0.000001));
        expect(product.stock, 4);
        expect(product.barcode, 'JS-001');
        expect(controller.warehouseStockFor('P-JS1'), 7);

        controller.dispose();
        await firstDbHelper.close();
        await deleteDbFiles(firstDbHelper);
        final dbHelperReload = DatabaseHelper(databaseName: dbName);
        final reloadController = AppDataController(dbHelper: dbHelperReload);
        await reloadController.ready;

        expect(reloadController.products.length, 1);
        final reloaded = reloadController.products.first;
        expect(reloaded.id, 'P-JS1');
        expect(reloaded.name, 'Producto JSON');
        expect(reloaded.price, closeTo(99.5, 0.000001));
        expect(reloaded.stock, 4);
        expect(reloaded.barcode, 'JS-001');
        expect(reloadController.warehouseStockFor('P-JS1'), 7);

        reloadController.dispose();
        await dbHelperReload.close();
        await deleteDbFiles(dbHelperReload);
      },
    );

    test(
      '_customerToJson/_customerFromJson roundtrip via legacy JSON -> SQLite -> reload',
      () async {
        final dbName =
            'test_json_customer_${DateTime.now().microsecondsSinceEpoch}.db';
        final (
          controller,
          firstDbHelper,
        ) = await buildControllerWithLegacyState(
          dbName: dbName,
          legacyState: <String, dynamic>{
            'customers': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'C-JS1',
                'name': 'Cliente JSON',
                'phone': '+5350001111',
              },
            ],
          },
        );

        expect(controller.customers.length, 1);
        expect(controller.customers.first.id, 'C-JS1');
        expect(controller.customers.first.name, 'Cliente JSON');
        expect(controller.customers.first.phone, '+5350001111');

        controller.dispose();
        await firstDbHelper.close();
        await deleteDbFiles(firstDbHelper);
        final dbHelperReload = DatabaseHelper(databaseName: dbName);
        final reloadController = AppDataController(dbHelper: dbHelperReload);
        await reloadController.ready;

        expect(reloadController.customers.length, 1);
        expect(reloadController.customers.first.id, 'C-JS1');
        expect(reloadController.customers.first.name, 'Cliente JSON');
        expect(reloadController.customers.first.phone, '+5350001111');

        reloadController.dispose();
        await dbHelperReload.close();
        await deleteDbFiles(dbHelperReload);
      },
    );

    test(
      '_providerToJson/_providerFromJson roundtrip via legacy JSON -> SQLite -> reload',
      () async {
        final dbName =
            'test_json_provider_${DateTime.now().microsecondsSinceEpoch}.db';
        final (
          controller,
          firstDbHelper,
        ) = await buildControllerWithLegacyState(
          dbName: dbName,
          legacyState: <String, dynamic>{
            'providers': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'PR-JS1',
                'name': 'Proveedor JSON',
                'offers': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'productId': 'P-1',
                    'purchasePrice': 12.75,
                    'deliveryPrice': 15.5,
                  },
                ],
              },
            ],
          },
        );

        expect(controller.providers.length, 1);
        final provider = controller.providers.first;
        expect(provider.id, 'PR-JS1');
        expect(provider.name, 'Proveedor JSON');
        expect(provider.offers.length, 1);
        expect(provider.offers.first.productId, 'P-1');
        expect(provider.offers.first.purchasePrice, closeTo(12.75, 0.000001));
        expect(provider.offers.first.deliveryPrice, closeTo(15.5, 0.000001));

        controller.dispose();
        await firstDbHelper.close();
        await deleteDbFiles(firstDbHelper);
        final dbHelperReload = DatabaseHelper(databaseName: dbName);
        final reloadController = AppDataController(dbHelper: dbHelperReload);
        await reloadController.ready;

        expect(reloadController.providers.length, 1);
        final reloaded = reloadController.providers.first;
        expect(reloaded.id, 'PR-JS1');
        expect(reloaded.name, 'Proveedor JSON');
        expect(reloaded.offers.length, 1);
        expect(reloaded.offers.first.productId, 'P-1');
        expect(reloaded.offers.first.purchasePrice, closeTo(12.75, 0.000001));
        expect(reloaded.offers.first.deliveryPrice, closeTo(15.5, 0.000001));

        reloadController.dispose();
        await dbHelperReload.close();
        await deleteDbFiles(dbHelperReload);
      },
    );

    test(
      '_providerOfferToJson/_providerOfferFromJson roundtrip soporta deliveryPrice opcional',
      () async {
        final dbName =
            'test_json_provider_offer_${DateTime.now().microsecondsSinceEpoch}.db';
        final (
          controller,
          firstDbHelper,
        ) = await buildControllerWithLegacyState(
          dbName: dbName,
          legacyState: <String, dynamic>{
            'providers': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'PR-JS2',
                'name': 'Proveedor Offers',
                'offers': <Map<String, dynamic>>[
                  <String, dynamic>{'productId': 'P-10', 'purchasePrice': 8},
                  <String, dynamic>{
                    'productId': 'P-11',
                    'purchasePrice': 9.25,
                    'deliveryPrice': 11.5,
                  },
                ],
              },
            ],
          },
        );

        final offers = controller.providers.first.offers;
        expect(offers.length, 2);
        final withoutDelivery = offers.firstWhere(
          (ProviderProductOffer offer) => offer.productId == 'P-10',
        );
        final withDelivery = offers.firstWhere(
          (ProviderProductOffer offer) => offer.productId == 'P-11',
        );

        expect(withoutDelivery.purchasePrice, closeTo(8, 0.000001));
        expect(withoutDelivery.deliveryPrice, isNull);
        expect(withDelivery.purchasePrice, closeTo(9.25, 0.000001));
        expect(withDelivery.deliveryPrice, closeTo(11.5, 0.000001));

        controller.dispose();
        await firstDbHelper.close();
        await deleteDbFiles(firstDbHelper);
        final dbHelperReload = DatabaseHelper(databaseName: dbName);
        final reloadController = AppDataController(dbHelper: dbHelperReload);
        await reloadController.ready;

        final reloadedOffers = reloadController.providers.first.offers;
        expect(reloadedOffers.length, 2);
        expect(
          reloadedOffers
              .firstWhere(
                (ProviderProductOffer offer) => offer.productId == 'P-10',
              )
              .deliveryPrice,
          isNull,
        );
        expect(
          reloadedOffers
              .firstWhere(
                (ProviderProductOffer offer) => offer.productId == 'P-11',
              )
              .deliveryPrice,
          closeTo(11.5, 0.000001),
        );

        reloadController.dispose();
        await dbHelperReload.close();
        await deleteDbFiles(dbHelperReload);
      },
    );

    test(
      '_workerToJson/_workerFromJson roundtrip maneja password legacy y hash persistido',
      () async {
        final dbName =
            'test_json_worker_${DateTime.now().microsecondsSinceEpoch}.db';
        final (
          controller,
          firstDbHelper,
        ) = await buildControllerWithLegacyState(
          dbName: dbName,
          legacyState: <String, dynamic>{
            'workers': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'W-JS1',
                'username': '  AdmIn.Json  ',
                'name': 'Admin Legacy',
                'password': '1234',
                'permissions': <String>['admin.users'],
                'isAdmin': true,
              },
              <String, dynamic>{
                'id': 'W-JS2',
                'username': 'worker.hash',
                'name': 'Worker Hash',
                'passwordHash': r'pbkdf2_sha256$120000$abc$def',
                'permissions': <String>['ops.sales'],
                'isAdmin': false,
              },
            ],
          },
        );

        final admin = controller.workers.firstWhere(
          (WorkerItem worker) => worker.id == 'W-JS1',
        );
        final workerHash = controller.workers.firstWhere(
          (WorkerItem worker) => worker.id == 'W-JS2',
        );

        expect(admin.username, 'admin.json');
        expect(admin.passwordHash.startsWith(r'pbkdf2_sha256$'), isTrue);
        expect(workerHash.passwordHash, r'pbkdf2_sha256$120000$abc$def');
        expect(
          controller.authenticateUser(username: 'admin.json', password: '1234'),
          isNotNull,
        );

        controller.dispose();
        await firstDbHelper.close();
        await deleteDbFiles(firstDbHelper);
        final dbHelperReload = DatabaseHelper(databaseName: dbName);
        final reloadController = AppDataController(dbHelper: dbHelperReload);
        await reloadController.ready;

        final reloadedAdmin = reloadController.workers.firstWhere(
          (WorkerItem worker) => worker.id == 'W-JS1',
        );
        expect(
          reloadedAdmin.passwordHash.startsWith(r'pbkdf2_sha256$'),
          isTrue,
        );
        expect(
          reloadController.authenticateUser(
            username: 'admin.json',
            password: '1234',
          ),
          isNotNull,
        );

        reloadController.dispose();
        await dbHelperReload.close();
        await deleteDbFiles(dbHelperReload);
      },
    );

    test(
      '_saleLineToJson/_saleLineFromJson roundtrip via legacy JSON -> SQLite -> reload',
      () async {
        final dbName =
            'test_json_sale_line_${DateTime.now().microsecondsSinceEpoch}.db';
        final nowIso = DateTime.now().toIso8601String();
        final (
          controller,
          firstDbHelper,
        ) = await buildControllerWithLegacyState(
          dbName: dbName,
          legacyState: <String, dynamic>{
            'sales': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'S-L1',
                'receiptNumber': 401,
                'customerName': 'Cliente Linea',
                'total': 52.5,
                'paymentMethod': 'cash',
                'cashAmount': 52.5,
                'transferAmount': 0,
                'lines': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'productId': 'P-L1',
                    'productName': 'Prod Linea',
                    'quantity': 3,
                    'unitPrice': 17.5,
                  },
                ],
                'createdAt': nowIso,
              },
            ],
          },
        );

        expect(controller.sales.length, 1);
        final line = controller.sales.first.lines.single;
        expect(line.productId, 'P-L1');
        expect(line.productName, 'Prod Linea');
        expect(line.quantity, 3);
        expect(line.unitPrice, closeTo(17.5, 0.000001));
        expect(line.lineTotal, closeTo(52.5, 0.000001));

        controller.dispose();
        await firstDbHelper.close();
        await deleteDbFiles(firstDbHelper);

        final dbHelperReload = DatabaseHelper(databaseName: dbName);
        final reloadController = AppDataController(dbHelper: dbHelperReload);
        await reloadController.ready;

        expect(reloadController.sales.length, 1);
        final reloadedLine = reloadController.sales.first.lines.single;
        expect(reloadedLine.productId, 'P-L1');
        expect(reloadedLine.productName, 'Prod Linea');
        expect(reloadedLine.quantity, 3);
        expect(reloadedLine.unitPrice, closeTo(17.5, 0.000001));
        expect(reloadedLine.lineTotal, closeTo(52.5, 0.000001));

        reloadController.dispose();
        await dbHelperReload.close();
        await deleteDbFiles(dbHelperReload);
      },
    );

    test(
      '_saleToJson/_saleFromJson roundtrip con customerId via legacy JSON -> SQLite -> reload',
      () async {
        final dbName =
            'test_json_sale_${DateTime.now().microsecondsSinceEpoch}.db';
        final nowIso = DateTime.now().toIso8601String();
        final (
          controller,
          firstDbHelper,
        ) = await buildControllerWithLegacyState(
          dbName: dbName,
          legacyState: <String, dynamic>{
            'sales': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'S-CUSTOMER',
                'receiptNumber': 987,
                'customerName': 'Cliente Venta',
                'customerId': 'C-77',
                'total': 120,
                'paymentMethod': 'transfer',
                'cashAmount': 0,
                'transferAmount': 120,
                'lines': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'productId': 'P-V1',
                    'productName': 'Prod Venta',
                    'quantity': 2,
                    'unitPrice': 60,
                  },
                ],
                'createdAt': nowIso,
              },
            ],
          },
        );

        expect(controller.sales.length, 1);
        final sale = controller.sales.first;
        expect(sale.id, 'S-CUSTOMER');
        expect(sale.receiptNumber, 987);
        expect(sale.customerId, 'C-77');
        expect(sale.paymentMethod, PaymentMethod.transfer);
        expect(sale.cashAmount, 0);
        expect(sale.transferAmount, closeTo(120, 0.000001));

        controller.dispose();
        await firstDbHelper.close();
        await deleteDbFiles(firstDbHelper);

        final dbHelperReload = DatabaseHelper(databaseName: dbName);
        final reloadController = AppDataController(dbHelper: dbHelperReload);
        await reloadController.ready;

        expect(reloadController.sales.length, 1);
        final reloadedSale = reloadController.sales.first;
        expect(reloadedSale.id, 'S-CUSTOMER');
        expect(reloadedSale.receiptNumber, 987);
        expect(reloadedSale.customerId, 'C-77');
        expect(reloadedSale.paymentMethod, PaymentMethod.transfer);
        expect(reloadedSale.cashAmount, 0);
        expect(reloadedSale.transferAmount, closeTo(120, 0.000001));

        reloadController.dispose();
        await dbHelperReload.close();
        await deleteDbFiles(dbHelperReload);
      },
    );

    test(
      '_cashMovementToJson/_cashMovementFromJson roundtrip desde JSON legacy',
      () async {
        final dbName =
            'test_json_cash_movement_${DateTime.now().microsecondsSinceEpoch}.db';
        final nowIso = DateTime.now().toIso8601String();
        final (controller, dbHelper) = await buildControllerWithLegacyState(
          dbName: dbName,
          legacyState: <String, dynamic>{
            'cash': <String, dynamic>{
              'isOpen': true,
              'openingBalance': 100,
              'currentBalance': 130.5,
              'sessionId': 'CS-J1',
              'openedAt': nowIso,
              'movements': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 'CM-1',
                  'amount': 50,
                  'reason': 'Ingreso',
                  'isIncome': true,
                  'createdAt': nowIso,
                },
                <String, dynamic>{
                  'id': 'CM-2',
                  'amount': 19.5,
                  'reason': 'Egreso',
                  'isIncome': false,
                  'createdAt': nowIso,
                },
              ],
            },
          },
        );

        expect(controller.cash.isOpen, isTrue);
        expect(controller.cash.sessionId, 'CS-J1');
        expect(controller.cash.movements.length, 2);
        expect(controller.cash.movements[0].id, 'CM-1');
        expect(controller.cash.movements[0].amount, closeTo(50, 0.000001));
        expect(controller.cash.movements[0].isIncome, isTrue);
        expect(controller.cash.movements[1].id, 'CM-2');
        expect(controller.cash.movements[1].amount, closeTo(19.5, 0.000001));
        expect(controller.cash.movements[1].isIncome, isFalse);

        controller.dispose();
        await dbHelper.close();
        await deleteDbFiles(dbHelper);
      },
    );

    test(
      '_cashToJson/_cashFromJson roundtrip con openingStockSnapshots desde JSON legacy',
      () async {
        final dbName =
            'test_json_cash_${DateTime.now().microsecondsSinceEpoch}.db';
        final nowIso = DateTime.now().toIso8601String();
        final (controller, dbHelper) = await buildControllerWithLegacyState(
          dbName: dbName,
          legacyState: <String, dynamic>{
            'cash': <String, dynamic>{
              'isOpen': false,
              'openingBalance': 250,
              'currentBalance': 310,
              'sessionId': 'CS-J2',
              'openedAt': nowIso,
              'closedAt': nowIso,
              'realClosingBalance': 300,
              'cashDifference': -10,
              'openingStockSnapshots': <Map<String, dynamic>>[
                <String, dynamic>{
                  'productId': 'P-1',
                  'productName': 'Prod 1',
                  'storeStock': 5,
                  'warehouseStock': 8,
                },
                <String, dynamic>{
                  'productId': 'P-2',
                  'productName': 'Prod 2',
                  'storeStock': 2,
                  'warehouseStock': 1,
                },
              ],
            },
          },
        );

        expect(controller.cash.isOpen, isFalse);
        expect(controller.cash.openingBalance, closeTo(250, 0.000001));
        expect(controller.cash.currentBalance, closeTo(310, 0.000001));
        expect(controller.cash.realClosingBalance, closeTo(300, 0.000001));
        expect(controller.cash.cashDifference, closeTo(-10, 0.000001));
        expect(controller.cash.openingStockSnapshots.length, 2);
        expect(controller.cash.openingStockSnapshots.first.productId, 'P-1');
        expect(controller.cash.openingStockSnapshots.first.total, 13);
        expect(
          controller.cash.openingStockSnapshots.last.productName,
          'Prod 2',
        );

        controller.dispose();
        await dbHelper.close();
        await deleteDbFiles(dbHelper);
      },
    );

    test(
      '_stockDifferenceToJson/_stockDifferenceFromJson soporta formato nuevo y legacy',
      () async {
        final dbName =
            'test_json_stock_difference_${DateTime.now().microsecondsSinceEpoch}.db';
        final nowIso = DateTime.now().toIso8601String();
        final (controller, dbHelper) = await buildControllerWithLegacyState(
          dbName: dbName,
          legacyState: <String, dynamic>{
            'cash': <String, dynamic>{
              'isOpen': false,
              'openingBalance': 10,
              'currentBalance': 10,
              'sessionId': 'CS-J3',
              'openedAt': nowIso,
              'closedAt': nowIso,
              'stockDifferences': <Map<String, dynamic>>[
                <String, dynamic>{
                  'productId': 'P-N',
                  'productName': 'Nuevo',
                  'storeTheoretical': 5,
                  'warehouseTheoretical': 7,
                  'storeReal': 4,
                  'warehouseReal': 9,
                },
                <String, dynamic>{
                  'productId': 'P-L',
                  'productName': 'Legacy',
                  'theoreticalQuantity': 11,
                  'realQuantity': 8,
                },
              ],
            },
          },
        );

        expect(controller.cash.stockDifferences.length, 2);
        final newFormat = controller.cash.stockDifferences.firstWhere(
          (StockCountDifference diff) => diff.productId == 'P-N',
        );
        expect(newFormat.storeTheoretical, 5);
        expect(newFormat.warehouseTheoretical, 7);
        expect(newFormat.storeReal, 4);
        expect(newFormat.warehouseReal, 9);
        expect(newFormat.theoreticalQuantity, 12);
        expect(newFormat.realQuantity, 13);

        final legacyFormat = controller.cash.stockDifferences.firstWhere(
          (StockCountDifference diff) => diff.productId == 'P-L',
        );
        expect(legacyFormat.storeTheoretical, 11);
        expect(legacyFormat.warehouseTheoretical, 0);
        expect(legacyFormat.storeReal, 8);
        expect(legacyFormat.warehouseReal, 0);
        expect(legacyFormat.theoreticalQuantity, 11);
        expect(legacyFormat.realQuantity, 8);

        controller.dispose();
        await dbHelper.close();
        await deleteDbFiles(dbHelper);
      },
    );

    test(
      '_receiptToJson/_receiptFromJson roundtrip desde JSON legacy',
      () async {
        final dbName =
            'test_json_receipt_${DateTime.now().microsecondsSinceEpoch}.db';
        final nowIso = DateTime.now().toIso8601String();
        final (controller, dbHelper) = await buildControllerWithLegacyState(
          dbName: dbName,
          legacyState: <String, dynamic>{
            'receipts': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'R-909',
                'saleId': 'S-909',
                'receiptNumber': 909,
                'customerName': 'Cliente Recibo',
                'total': 188.75,
                'createdAt': nowIso,
              },
            ],
          },
        );

        expect(controller.receipts.length, 1);
        final receipt = controller.receipts.first;
        expect(receipt.id, 'R-909');
        expect(receipt.saleId, 'S-909');
        expect(receipt.receiptNumber, 909);
        expect(receipt.customerName, 'Cliente Recibo');
        expect(receipt.total, closeTo(188.75, 0.000001));

        controller.dispose();
        await dbHelper.close();
        await deleteDbFiles(dbHelper);
      },
    );

    test(
      '_purchaseLineToJson/_purchaseLineFromJson roundtrip desde JSON legacy',
      () async {
        final dbName =
            'test_json_purchase_line_${DateTime.now().microsecondsSinceEpoch}.db';
        final nowIso = DateTime.now().toIso8601String();
        final (controller, dbHelper) = await buildControllerWithLegacyState(
          dbName: dbName,
          legacyState: <String, dynamic>{
            'purchases': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'PC-L1',
                'providerId': 'PR-L1',
                'providerName': 'Prov Line',
                'currencyId': 'CUR-USD',
                'currencyCode': 'USD',
                'currencyRateToBase': 1,
                'lines': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'productId': 'P-LN',
                    'productName': 'Producto LN',
                    'quantity': 6,
                    'purchasePrice': 14.25,
                  },
                ],
                'createdAt': nowIso,
                'status': 'pending',
              },
            ],
          },
        );

        expect(controller.purchases.length, 1);
        final line = controller.purchases.first.lines.single;
        expect(line.productId, 'P-LN');
        expect(line.productName, 'Producto LN');
        expect(line.quantity, 6);
        expect(line.purchasePrice, closeTo(14.25, 0.000001));

        controller.dispose();
        await dbHelper.close();
        await deleteDbFiles(dbHelper);
      },
    );

    test(
      '_purchaseToJson/_purchaseFromJson roundtrip desde JSON legacy',
      () async {
        final dbName =
            'test_json_purchase_${DateTime.now().microsecondsSinceEpoch}.db';
        final nowIso = DateTime.now().toIso8601String();
        final (controller, dbHelper) = await buildControllerWithLegacyState(
          dbName: dbName,
          legacyState: <String, dynamic>{
            'purchases': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'PC-777',
                'providerId': 'PR-777',
                'providerName': 'Proveedor Compra',
                'currencyId': 'CUR-EUR',
                'currencyCode': 'EUR',
                'currencyRateToBase': 1.12,
                'lines': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'productId': 'P-CP',
                    'productName': 'Prod Compra',
                    'quantity': 3,
                    'purchasePrice': 9.5,
                  },
                ],
                'createdAt': nowIso,
                'status': 'completed',
                'destination': 'store',
                'resolvedAt': nowIso,
              },
            ],
          },
        );

        expect(controller.purchases.length, 1);
        final purchase = controller.purchases.first;
        expect(purchase.id, 'PC-777');
        expect(purchase.providerId, 'PR-777');
        expect(purchase.providerName, 'Proveedor Compra');
        expect(purchase.currencyId, 'CUR-EUR');
        expect(purchase.currencyCode, 'EUR');
        expect(purchase.currencyRateToBase, closeTo(1.12, 0.000001));
        expect(purchase.status, DeliveryStatus.completed);
        expect(purchase.destination, InventoryDestination.store);
        expect(purchase.resolvedAt, isNotNull);

        controller.dispose();
        await dbHelper.close();
        await deleteDbFiles(dbHelper);
      },
    );

    test(
      '_currencyToJson/_currencyFromJson roundtrip con normalizacion de code',
      () async {
        final dbName =
            'test_json_currency_${DateTime.now().microsecondsSinceEpoch}.db';
        final (controller, dbHelper) = await buildControllerWithLegacyState(
          dbName: dbName,
          legacyState: <String, dynamic>{
            'currencies': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'CUR-1',
                'name': 'Peso Cubano',
                'code': ' cup ',
                'rateToBase': 1,
              },
              <String, dynamic>{
                'id': 'CUR-2',
                'name': 'Euro',
                'code': 'eur',
                'rateToBase': 0.95,
              },
            ],
            'baseCurrencyId': 'CUR-1',
          },
        );

        expect(controller.currencies.length, 2);
        final cup = controller.currencies.firstWhere(
          (CurrencyItem currency) => currency.id == 'CUR-1',
        );
        final eur = controller.currencies.firstWhere(
          (CurrencyItem currency) => currency.id == 'CUR-2',
        );
        expect(cup.code, 'CUP');
        expect(eur.code, 'EUR');
        expect(cup.rateToBase, closeTo(1, 0.000001));
        expect(eur.rateToBase, closeTo(0.95, 0.000001));

        controller.dispose();
        await dbHelper.close();
        await deleteDbFiles(dbHelper);
      },
    );

    test(
      '_currencyExchangeToJson/_currencyExchangeFromJson roundtrip con affectsCashBalance',
      () async {
        final dbName =
            'test_json_currency_exchange_${DateTime.now().microsecondsSinceEpoch}.db';
        final nowIso = DateTime.now().toIso8601String();
        final (controller, dbHelper) = await buildControllerWithLegacyState(
          dbName: dbName,
          legacyState: <String, dynamic>{
            'currencyExchanges': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'EX-JSON-1',
                'fromCurrencyId': 'CUR-USD',
                'fromCurrencyCode': 'USD',
                'toCurrencyCode': 'EUR',
                'fromAmount': 200,
                'toAmount': 180,
                'createdAt': nowIso,
                'affectsCashBalance': true,
              },
              <String, dynamic>{
                'id': 'EX-JSON-2',
                'fromCurrencyCode': 'CUP',
                'toCurrencyCode': 'USD',
                'fromAmount': 1000,
                'toAmount': 4,
                'createdAt': nowIso,
                'affectsCashBalance': false,
              },
            ],
          },
        );

        expect(controller.currencyExchanges.length, 2);
        final first = controller.currencyExchanges.firstWhere(
          (CurrencyExchangeRecord exchange) => exchange.id == 'EX-JSON-1',
        );
        expect(first.fromCurrencyId, 'CUR-USD');
        expect(first.fromCurrencyCode, 'USD');
        expect(first.toCurrencyCode, 'EUR');
        expect(first.fromAmount, closeTo(200, 0.000001));
        expect(first.toAmount, closeTo(180, 0.000001));
        expect(first.affectsCashBalance, isTrue);

        final second = controller.currencyExchanges.firstWhere(
          (CurrencyExchangeRecord exchange) => exchange.id == 'EX-JSON-2',
        );
        expect(second.fromCurrencyId, 'CUP');
        expect(second.fromCurrencyCode, 'CUP');
        expect(second.toCurrencyCode, 'USD');
        expect(second.affectsCashBalance, isFalse);

        controller.dispose();
        await dbHelper.close();
        await deleteDbFiles(dbHelper);
      },
    );

    test(
      '_operationLogToJson/_operationLogFromJson roundtrip con userId/userName',
      () async {
        final dbName =
            'test_json_operation_log_${DateTime.now().microsecondsSinceEpoch}.db';
        final nowIso = DateTime.now().toIso8601String();
        final (controller, dbHelper) = await buildControllerWithLegacyState(
          dbName: dbName,
          legacyState: <String, dynamic>{
            'operationLogs': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'LOG-1',
                'type': 'venta',
                'title': 'Venta registrada',
                'details': 'Detalle 1',
                'createdAt': nowIso,
                'userId': 'W-1',
                'userName': 'Admin Uno',
              },
            ],
          },
        );

        expect(controller.operationLogs.length, 1);
        final log = controller.operationLogs.first;
        expect(log.id, 'LOG-1');
        expect(log.type, 'venta');
        expect(log.title, 'Venta registrada');
        expect(log.details, 'Detalle 1');
        expect(log.userId, 'W-1');
        expect(log.userName, 'Admin Uno');

        controller.dispose();
        await dbHelper.close();
        await deleteDbFiles(dbHelper);
      },
    );

    test(
      '_paymentMethodFromName convierte string a enum y default cash',
      () async {
        final dbName =
            'test_json_payment_method_${DateTime.now().microsecondsSinceEpoch}.db';
        final nowIso = DateTime.now().toIso8601String();
        final (controller, dbHelper) = await buildControllerWithLegacyState(
          dbName: dbName,
          legacyState: <String, dynamic>{
            'sales': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'S-PM-1',
                'receiptNumber': 1,
                'customerName': 'Transfer',
                'total': 20,
                'paymentMethod': 'transfer',
                'cashAmount': 0,
                'transferAmount': 20,
                'lines': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'productId': 'P-1',
                    'productName': 'Prod 1',
                    'quantity': 1,
                    'unitPrice': 20,
                  },
                ],
                'createdAt': nowIso,
              },
              <String, dynamic>{
                'id': 'S-PM-2',
                'receiptNumber': 2,
                'customerName': 'Default',
                'total': 30,
                'paymentMethod': 'unknown-method',
                'cashAmount': 30,
                'transferAmount': 0,
                'lines': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'productId': 'P-2',
                    'productName': 'Prod 2',
                    'quantity': 1,
                    'unitPrice': 30,
                  },
                ],
                'createdAt': nowIso,
              },
            ],
          },
        );

        final transferSale = controller.sales.firstWhere(
          (SaleRecord sale) => sale.id == 'S-PM-1',
        );
        final defaultSale = controller.sales.firstWhere(
          (SaleRecord sale) => sale.id == 'S-PM-2',
        );
        expect(transferSale.paymentMethod, PaymentMethod.transfer);
        expect(defaultSale.paymentMethod, PaymentMethod.cash);

        controller.dispose();
        await dbHelper.close();
        await deleteDbFiles(dbHelper);
      },
    );

    test(
      '_deliveryStatusFromName convierte string a enum y default pending',
      () async {
        final dbName =
            'test_json_delivery_status_${DateTime.now().microsecondsSinceEpoch}.db';
        final nowIso = DateTime.now().toIso8601String();
        final (controller, dbHelper) = await buildControllerWithLegacyState(
          dbName: dbName,
          legacyState: <String, dynamic>{
            'purchases': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'PC-DS-1',
                'providerId': 'PR-1',
                'providerName': 'Prov 1',
                'currencyId': 'CUR-USD',
                'currencyCode': 'USD',
                'currencyRateToBase': 1,
                'lines': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'productId': 'P-1',
                    'productName': 'Prod 1',
                    'quantity': 1,
                    'purchasePrice': 5,
                  },
                ],
                'createdAt': nowIso,
                'status': 'completed',
                'destination': 'warehouse',
                'resolvedAt': nowIso,
              },
              <String, dynamic>{
                'id': 'PC-DS-2',
                'providerId': 'PR-2',
                'providerName': 'Prov 2',
                'currencyId': 'CUR-USD',
                'currencyCode': 'USD',
                'currencyRateToBase': 1,
                'lines': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'productId': 'P-2',
                    'productName': 'Prod 2',
                    'quantity': 1,
                    'purchasePrice': 7,
                  },
                ],
                'createdAt': nowIso,
                'status': 'status-desconocido',
              },
            ],
          },
        );

        final completed = controller.purchases.firstWhere(
          (PurchaseRecord purchase) => purchase.id == 'PC-DS-1',
        );
        final fallback = controller.purchases.firstWhere(
          (PurchaseRecord purchase) => purchase.id == 'PC-DS-2',
        );
        expect(completed.status, DeliveryStatus.completed);
        expect(fallback.status, DeliveryStatus.pending);

        controller.dispose();
        await dbHelper.close();
        await deleteDbFiles(dbHelper);
      },
    );

    test(
      '_inventoryDestinationFromName retorna null si vacio y warehouse en desconocido',
      () async {
        final dbName =
            'test_json_inventory_destination_${DateTime.now().microsecondsSinceEpoch}.db';
        final nowIso = DateTime.now().toIso8601String();
        final (controller, dbHelper) = await buildControllerWithLegacyState(
          dbName: dbName,
          legacyState: <String, dynamic>{
            'purchases': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'PC-ID-1',
                'providerId': 'PR-1',
                'providerName': 'Prov 1',
                'currencyId': 'CUR-USD',
                'currencyCode': 'USD',
                'currencyRateToBase': 1,
                'lines': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'productId': 'P-1',
                    'productName': 'Prod 1',
                    'quantity': 1,
                    'purchasePrice': 5,
                  },
                ],
                'createdAt': nowIso,
                'status': 'completed',
                'destination': '',
                'resolvedAt': nowIso,
              },
              <String, dynamic>{
                'id': 'PC-ID-2',
                'providerId': 'PR-2',
                'providerName': 'Prov 2',
                'currencyId': 'CUR-USD',
                'currencyCode': 'USD',
                'currencyRateToBase': 1,
                'lines': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'productId': 'P-2',
                    'productName': 'Prod 2',
                    'quantity': 1,
                    'purchasePrice': 7,
                  },
                ],
                'createdAt': nowIso,
                'status': 'completed',
                'destination': 'destination-unknown',
                'resolvedAt': nowIso,
              },
            ],
          },
        );

        final emptyDest = controller.purchases.firstWhere(
          (PurchaseRecord purchase) => purchase.id == 'PC-ID-1',
        );
        final unknownDest = controller.purchases.firstWhere(
          (PurchaseRecord purchase) => purchase.id == 'PC-ID-2',
        );
        expect(emptyDest.destination, isNull);
        expect(unknownDest.destination, InventoryDestination.warehouse);

        controller.dispose();
        await dbHelper.close();
        await deleteDbFiles(dbHelper);
      },
    );
  });
}
