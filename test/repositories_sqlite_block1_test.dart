import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ventas_express/app/home/app_data_controller.dart';
import 'package:ventas_express/core/db/database_helper.dart';
import 'package:ventas_express/core/db/repositories/app_metadata_repository.dart';
import 'package:ventas_express/core/db/repositories/cash_repository.dart';
import 'package:ventas_express/core/db/repositories/currency_exchange_repository.dart';
import 'package:ventas_express/core/db/repositories/currency_repository.dart';
import 'package:ventas_express/core/db/repositories/customer_repository.dart';
import 'package:ventas_express/core/db/repositories/operation_log_repository.dart';
import 'package:ventas_express/core/db/repositories/product_repository.dart';
import 'package:ventas_express/core/db/repositories/provider_repository.dart';
import 'package:ventas_express/core/db/repositories/purchase_repository.dart';
import 'package:ventas_express/core/db/repositories/sale_repository.dart';
import 'package:ventas_express/core/db/repositories/user_repository.dart';
import 'package:ventas_express/core/encryption/data_encryption_service.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  TestWidgetsFlutterBinding.ensureInitialized();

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

  Future<DatabaseHelper> newDb(String tag) async {
    final dbHelper = DatabaseHelper(
      databaseName:
          'test_repositories_sqlite_block1_${tag}_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    await dbHelper.database;
    addTearDown(() async => cleanupDb(dbHelper));
    return dbHelper;
  }

  group('Repositorios SQLite', () {
    test('UserRepository.insert/findAll/update/delete', () async {
      final dbHelper = await newDb('users');
      final repo = UserRepository(dbHelper: dbHelper);

      final worker = WorkerItem(
        id: 'W-1',
        username: 'trabajador',
        name: 'Trabajador',
        passwordHash: 'hash-1',
        permissions: const <String>['ops.pos', 'ops.cash'],
        isAdmin: false,
      );

      await repo.insert(worker);
      var users = await repo.findAll();
      expect(users.length, 1);
      expect(users.first.permissions, contains('ops.pos'));

      await repo.update(
        worker.copyWith(
          name: 'Trabajador Editado',
          permissions: <String>['ops.divisas'],
        ),
      );
      users = await repo.findAll();
      expect(users.single.name, 'Trabajador Editado');
      expect(users.single.permissions, <String>['ops.divisas']);

      await repo.delete('W-1');
      users = await repo.findAll();
      expect(users, isEmpty);
    });

    test(
      'CurrencyRepository.findAll/insert/update/delete/findBaseCurrencyId',
      () async {
        final dbHelper = await newDb('currencies');
        final repo = CurrencyRepository(dbHelper: dbHelper);

        await repo.insert(
          CurrencyItem(
            id: 'CUR-USD',
            name: 'Dolar',
            code: 'USD',
            rateToBase: 1,
          ),
          isBase: true,
        );
        await repo.insert(
          CurrencyItem(
            id: 'CUR-CUP',
            name: 'Peso',
            code: 'CUP',
            rateToBase: 0.002,
          ),
        );

        var currencies = await repo.findAll();
        expect(currencies.length, 2);
        expect(await repo.findBaseCurrencyId(), 'CUR-USD');

        await repo.update(
          CurrencyItem(
            id: 'CUR-CUP',
            name: 'Peso Cubano',
            code: 'CUP',
            rateToBase: 0.0019,
          ),
        );
        currencies = await repo.findAll();
        expect(
          currencies.firstWhere((CurrencyItem c) => c.id == 'CUR-CUP').name,
          'Peso Cubano',
        );

        await repo.setBaseCurrency('CUR-CUP');
        expect(await repo.findBaseCurrencyId(), 'CUR-CUP');

        await repo.delete('CUR-USD');
        currencies = await repo.findAll();
        expect(currencies.map((c) => c.id), <String>['CUR-CUP']);
      },
    );

    test(
      'ProductRepository.findAll/insert/update/delete/getWarehouseStock/setWarehouseStock',
      () async {
        final dbHelper = await newDb('products');
        final repo = ProductRepository(dbHelper: dbHelper);

        await repo.insert(
          ProductItem(
            id: 'P-1',
            name: 'Arroz',
            price: 120.5,
            stock: 3,
            barcode: 'ARZ1',
          ),
        );
        await repo.setWarehouseStock('P-1', 11);

        var products = await repo.findAll();
        expect(products.length, 1);
        expect(products.single.stock, 3);
        expect(await repo.getWarehouseStock('P-1'), 11);

        await repo.update(
          ProductItem(
            id: 'P-1',
            name: 'Arroz Integral',
            price: 130,
            stock: 7,
            barcode: 'ARZ2',
          ),
        );
        products = await repo.findAll();
        expect(products.single.name, 'Arroz Integral');
        expect(products.single.stock, 7);

        await repo.delete('P-1');
        products = await repo.findAll();
        expect(products, isEmpty);
        expect(await repo.getWarehouseStock('P-1'), 0);
      },
    );

    test('ProviderRepository.findAll/insert/update/delete', () async {
      final dbHelper = await newDb('providers');
      final productRepo = ProductRepository(dbHelper: dbHelper);
      await productRepo.insert(
        ProductItem(id: 'P-1', name: 'Cafe', price: 12, stock: 0),
      );

      final repo = ProviderRepository(dbHelper: dbHelper);
      await repo.insert(
        ProviderItem(
          id: 'PR-1',
          name: 'Proveedor 1',
          offers: <ProviderProductOffer>[
            ProviderProductOffer(
              productId: 'P-1',
              purchasePrice: 5,
              deliveryPrice: 6,
            ),
          ],
        ),
      );

      var providers = await repo.findAll();
      expect(providers.length, 1);
      expect(providers.single.offers.length, 1);

      await repo.update(
        ProviderItem(
          id: 'PR-1',
          name: 'Proveedor 1 Edit',
          offers: <ProviderProductOffer>[
            ProviderProductOffer(productId: 'P-1', purchasePrice: 7),
          ],
        ),
      );
      providers = await repo.findAll();
      expect(providers.single.name, 'Proveedor 1 Edit');
      expect(
        providers.single.offers.single.purchasePrice,
        closeTo(7, 0.000001),
      );
      expect(providers.single.offers.single.deliveryPrice, isNull);

      await repo.delete('PR-1');
      providers = await repo.findAll();
      expect(providers, isEmpty);
    });

    test(
      'CustomerRepository.findAll/insert/update/delete con encriptacion',
      () async {
        final dbHelper = await newDb('customers');
        final encryption = DataEncryptionService(
          encryptionKey: Uint8List.fromList(List<int>.filled(32, 7)),
        );
        final repo = CustomerRepository(
          dbHelper: dbHelper,
          encryption: encryption,
        );

        await repo.insert(
          CustomerItem(id: 'C-1', name: 'Cliente 1', phone: '+5350011122'),
        );

        final db = await dbHelper.database;
        final raw = await db.query(
          'customers',
          where: 'id = ?',
          whereArgs: <Object?>['C-1'],
        );
        expect(raw.single['phone'], isNot('+5350011122'));

        var customers = await repo.findAll();
        expect(customers.single.phone, '+5350011122');

        await repo.update(
          CustomerItem(id: 'C-1', name: 'Cliente Edit', phone: '+5350099999'),
        );
        customers = await repo.findAll();
        expect(customers.single.name, 'Cliente Edit');
        expect(customers.single.phone, '+5350099999');

        await repo.delete('C-1');
        customers = await repo.findAll();
        expect(customers, isEmpty);
      },
    );

    test('SaleRepository.insertSale/findAll/findAllReceipts', () async {
      final dbHelper = await newDb('sales');
      final currencyRepo = CurrencyRepository(dbHelper: dbHelper);
      await currencyRepo.insert(
        CurrencyItem(id: 'CUR-USD', name: 'Dolar', code: 'USD', rateToBase: 1),
        isBase: true,
      );
      final productRepo = ProductRepository(dbHelper: dbHelper);
      await productRepo.insert(
        ProductItem(id: 'P-1', name: 'Leche', price: 10, stock: 0),
      );

      final repo = SaleRepository(dbHelper: dbHelper);
      final sale = SaleRecord(
        id: 'S-1',
        receiptNumber: 1001,
        customerName: 'Cliente Venta',
        customerId: 'C-1',
        total: 20,
        paymentMethod: PaymentMethod.transfer,
        cashAmount: 5,
        transferAmount: 15,
        lines: <SaleLineItem>[
          SaleLineItem(
            productId: 'P-1',
            productName: 'Leche',
            quantity: 2,
            unitPrice: 10,
          ),
        ],
        createdAt: DateTime.now(),
      );
      await repo.insertSale(sale);

      final sales = await repo.findAll();
      expect(sales.length, 1);
      expect(sales.single.lines.length, 1);
      expect(sales.single.cashAmount, closeTo(5, 0.000001));
      expect(sales.single.transferAmount, closeTo(15, 0.000001));

      final receipts = await repo.findAllReceipts();
      expect(receipts.length, 1);
      expect(receipts.single.receiptNumber, 1001);
    });

    test('PurchaseRepository.insert/findAll/updateStatus', () async {
      final dbHelper = await newDb('purchases');
      final currencyRepo = CurrencyRepository(dbHelper: dbHelper);
      await currencyRepo.insert(
        CurrencyItem(id: 'CUR-USD', name: 'Dolar', code: 'USD', rateToBase: 1),
        isBase: true,
      );
      final providerDb = await dbHelper.database;
      final now = DateTime.now().toUtc().toIso8601String();
      await providerDb.insert('providers', <String, Object?>{
        'id': 'PR-1',
        'name': 'Prov',
        'is_active': 1,
        'created_at': now,
        'updated_at': now,
      });
      await providerDb.insert('products', <String, Object?>{
        'id': 'P-1',
        'name': 'Prod',
        'sale_price_minor': 100,
        'barcode': null,
        'is_active': 1,
        'created_at': now,
        'updated_at': now,
      });

      final repo = PurchaseRepository(dbHelper: dbHelper);
      await repo.insert(
        PurchaseRecord(
          id: 'PC-1',
          providerId: 'PR-1',
          providerName: 'Prov',
          currencyId: 'CUR-USD',
          currencyCode: 'USD',
          currencyRateToBase: 1,
          lines: <PurchaseLineItem>[
            PurchaseLineItem(
              productId: 'P-1',
              productName: 'Prod',
              quantity: 2,
              purchasePrice: 4,
            ),
          ],
          createdAt: DateTime.now(),
          status: DeliveryStatus.pending,
        ),
      );

      var purchases = await repo.findAll();
      expect(purchases.length, 1);
      expect(purchases.single.status, DeliveryStatus.pending);

      await repo.updateStatus(
        purchaseId: 'PC-1',
        status: DeliveryStatus.completed,
        destination: InventoryDestination.store,
        resolvedAt: DateTime.now(),
      );
      purchases = await repo.findAll();
      expect(purchases.single.status, DeliveryStatus.completed);
      expect(purchases.single.destination, InventoryDestination.store);
    });

    test(
      'CashRepository.openSession/findActiveSession/addMovement/closeSession',
      () async {
        final dbHelper = await newDb('cash');
        final repo = CashRepository(dbHelper: dbHelper);

        await repo.openSession(
          sessionId: 'CS-1',
          openingBalance: 100,
          openingStockJson: '[]',
        );
        var session = await repo.findActiveSession();
        expect(session, isNotNull);
        expect(session!.isOpen, isTrue);
        expect(session.openingBalance, closeTo(100, 0.000001));

        await repo.addMovement(
          sessionId: 'CS-1',
          movementId: 'CM-1',
          amount: 20,
          reason: 'Ingreso',
          isIncome: true,
        );
        session = await repo.findActiveSession();
        expect(session, isNotNull);
        expect(session!.movements.length, 1);
        expect(session.currentBalance, closeTo(120, 0.000001));

        await repo.closeSession(
          sessionId: 'CS-1',
          realClosingBalance: 119,
          cashDifference: -1,
          stockDifferenceJson: '[]',
        );
        session = await repo.findActiveSession();
        expect(session, isNull);
      },
    );

    test('CurrencyExchangeRepository.insert/findAll', () async {
      final dbHelper = await newDb('exchange');
      final currencyRepo = CurrencyRepository(dbHelper: dbHelper);
      await currencyRepo.insert(
        CurrencyItem(id: 'CUR-USD', name: 'Dolar', code: 'USD', rateToBase: 1),
        isBase: true,
      );
      await currencyRepo.insert(
        CurrencyItem(
          id: 'CUR-CUP',
          name: 'Peso',
          code: 'CUP',
          rateToBase: 0.002,
        ),
      );

      final repo = CurrencyExchangeRepository(dbHelper: dbHelper);
      await repo.insert(
        CurrencyExchangeRecord(
          id: 'EX-1',
          fromCurrencyId: 'CUR-USD',
          fromCurrencyCode: 'USD',
          toCurrencyCode: 'CUR-CUP',
          fromAmount: 2,
          toAmount: 1000,
          createdAt: DateTime.now(),
          affectsCashBalance: true,
        ),
      );

      final rows = await repo.findAll();
      expect(rows.length, 1);
      expect(rows.single.affectsCashBalance, isTrue);
      expect(rows.single.fromAmount, closeTo(2, 0.000001));
    });

    test('OperationLogRepository.insert/findAll/deleteRange', () async {
      final dbHelper = await newDb('logs');
      final userRepo = UserRepository(dbHelper: dbHelper);
      await userRepo.insert(
        WorkerItem(
          id: 'W-1',
          username: 'loguser',
          name: 'Log User',
          passwordHash: 'hash-log',
          permissions: const <String>[],
        ),
      );
      final repo = OperationLogRepository(dbHelper: dbHelper);
      final now = DateTime.now();
      await repo.insert(
        OperationLogRecord(
          id: 'LOG-1',
          type: 'venta',
          title: 'Venta',
          details: 'ok',
          createdAt: now,
          userId: 'W-1',
        ),
      );

      var logs = await repo.findAll();
      expect(logs.length, 1);
      expect(logs.single.userId, 'W-1');

      await repo.deleteRange(
        now.subtract(const Duration(minutes: 1)),
        now.add(const Duration(minutes: 1)),
      );
      logs = await repo.findAll();
      expect(logs, isEmpty);
    });

    test('AppMetadataRepository counters/notes/migration flags', () async {
      final dbHelper = await newDb('metadata');
      final repo = AppMetadataRepository(dbHelper: dbHelper);

      expect(await repo.getCounter('counter'), 0);
      await repo.setCounter('counter', 1234);
      expect(await repo.getCounter('counter'), 1234);

      await repo.setModuleNote('dashboard', 'nota 1');
      await repo.setModuleNote('caja', 'nota 2');
      final notes = await repo.getAllModuleNotes();
      expect(notes['dashboard'], 'nota 1');
      expect(notes['caja'], 'nota 2');

      expect(await repo.hasMigratedLegacyJson(), isFalse);
      await repo.markMigratedLegacyJson();
      expect(await repo.hasMigratedLegacyJson(), isTrue);
    });
  });
}
