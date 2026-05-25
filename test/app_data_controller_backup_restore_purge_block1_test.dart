import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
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

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<AppDataController> buildController(String tag) async {
    final dbHelper = DatabaseHelper(
      databaseName:
          'test_app_data_controller_backup_restore_purge_block1_${tag}_${DateTime.now().microsecondsSinceEpoch}.db',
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

  group('AppDataController: Backup/Restore/Purga (bloque 1)', () {
    test('createBackup crea backup SQLite y loguea la operacion', () async {
      final controller = await buildController('create_backup');

      controller.addProduct(name: 'Producto BK', price: 100);
      final backupPath = await controller.createBackup(
        directoryPath: Directory.systemTemp.path,
      );

      expect(backupPath, isNotNull);
      final backupFile = File(backupPath!);
      final metaFile = File('$backupPath.meta');
      expect(await backupFile.exists(), isTrue);
      expect(await metaFile.exists(), isTrue);
      expect(controller.operationLogs.first.type, 'almacenamiento_backup');

      addTearDown(() async {
        if (await backupFile.exists()) {
          await backupFile.delete();
        }
        if (await metaFile.exists()) {
          await metaFile.delete();
        }
      });
    });

    test(
      'validateBackup valida SQLite/hash/schema y reporta errores en archivo inexistente o no SQLite',
      () async {
        final controller = await buildController('validate_backup');

        final backupPath = await controller.createBackup(
          directoryPath: Directory.systemTemp.path,
        );
        expect(backupPath, isNotNull);

        final validation = await controller.validateBackup(backupPath!);
        expect(validation.isSQLite, isTrue);
        expect(validation.isHashValid, isTrue);
        expect(validation.isSchemaCompatible, isTrue);
        expect(validation.isValid, isTrue);

        final missingValidation = await controller.validateBackup(
          '/tmp/ve_missing_backup_${DateTime.now().microsecondsSinceEpoch}.vxb',
        );
        expect(missingValidation.isValid, isFalse);
        expect(missingValidation.error, contains('no existe'));

        final fakeFile = File(
          '${Directory.systemTemp.path}/ve_not_sqlite_${DateTime.now().microsecondsSinceEpoch}.txt',
        );
        await fakeFile.writeAsString('not-a-sqlite-file');
        final fakeValidation = await controller.validateBackup(fakeFile.path);
        expect(fakeValidation.isSQLite, isFalse);
        expect(fakeValidation.isValid, isFalse);

        addTearDown(() async {
          final backupFile = File(backupPath);
          final metaFile = File('$backupPath.meta');
          if (await backupFile.exists()) {
            await backupFile.delete();
          }
          if (await metaFile.exists()) {
            await metaFile.delete();
          }
          if (await fakeFile.exists()) {
            await fakeFile.delete();
          }
        });
      },
    );

    test(
      'restoreBackupFromPath restaura desde SQLite y JSON legacy, loguea inicio/resultado y falla en ruta invalida',
      () async {
        final controller = await buildController('restore_backup');

        controller.addProduct(name: 'Original', price: 10);
        final backupPath = await controller.createBackup(
          directoryPath: Directory.systemTemp.path,
        );
        expect(backupPath, isNotNull);

        controller.addProduct(name: 'Temporal', price: 20);
        expect(controller.products.length, 2);

        final restoredSqlite = await controller.restoreBackupFromPath(
          backupPath!,
        );
        expect(restoredSqlite, isTrue);
        expect(controller.products.length, 1);
        expect(controller.products.first.name, 'Original');

        final legacyJson = File(
          '${Directory.systemTemp.path}/ve_legacy_restore_${DateTime.now().microsecondsSinceEpoch}.json',
        );
        await legacyJson.writeAsString(
          jsonEncode(<String, dynamic>{
            'products': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'P-J1',
                'name': 'Desde JSON',
                'price': 77,
                'stock': 5,
                'barcode': null,
              },
            ],
            'warehouseStockByProductId': <String, dynamic>{'P-J1': 2},
            'moduleNotes': <String, dynamic>{'restored': 'ok'},
          }),
        );

        final restoredJson = await controller.restoreBackupFromPath(
          legacyJson.path,
        );
        expect(restoredJson, isTrue);
        expect(controller.products.length, 1);
        expect(controller.products.first.name, 'Desde JSON');
        expect(controller.noteForModule('restored'), 'ok');

        final restoredMissing = await controller.restoreBackupFromPath(
          '/tmp/ve_missing_restore_${DateTime.now().microsecondsSinceEpoch}.json',
        );
        expect(restoredMissing, isFalse);

        expect(
          controller.operationLogs.any(
            (OperationLogRecord log) =>
                log.type == 'almacenamiento_restore' &&
                log.title.contains('Restauracion iniciada'),
          ),
          isTrue,
        );
        expect(
          controller.operationLogs.any(
            (OperationLogRecord log) =>
                log.type == 'almacenamiento_restore' &&
                log.title.contains('Restauracion exitosa'),
          ),
          isTrue,
        );

        addTearDown(() async {
          final backupFile = File(backupPath);
          final metaFile = File('$backupPath.meta');
          if (await backupFile.exists()) {
            await backupFile.delete();
          }
          if (await metaFile.exists()) {
            await metaFile.delete();
          }
          if (await legacyJson.exists()) {
            await legacyJson.delete();
          }
        });
      },
    );

    test(
      'purgeOperationalData elimina registros operativos en rango, loguea purga y retorna 0 con rango invalido',
      () async {
        final controller = await buildController('purge_operational_data');

        controller.addCurrency(name: 'Dolar', code: 'USD', rateToBase: 1);
        controller.addCurrency(name: 'Peso', code: 'CUP', rateToBase: 1 / 500);
        final usdId = controller.currencies
            .firstWhere((CurrencyItem currency) => currency.code == 'USD')
            .id;
        final cupId = controller.currencies
            .firstWhere((CurrencyItem currency) => currency.code == 'CUP')
            .id;

        controller.addProduct(name: 'Producto PRG', price: 30);
        final productId = controller.products.first.id;
        controller.setStoreStock(productId: productId, quantity: 20);

        controller.addProvider(
          name: 'Proveedor PRG',
          offers: <ProviderProductOffer>[
            ProviderProductOffer(productId: productId, purchasePrice: 15),
          ],
        );
        final providerId = controller.providers.first.id;

        controller.openCash(openingBalance: 100);
        controller.addCashMovement(
          amount: 10,
          reason: 'ingreso',
          isIncome: true,
        );
        controller.recordSale(
          customerName: 'Cliente Purga',
          lines: <SaleLineItem>[
            SaleLineItem(
              productId: productId,
              productName: 'Producto PRG',
              quantity: 2,
              unitPrice: 30,
            ),
          ],
          paymentMethod: PaymentMethod.cash,
        );
        controller.recordPurchase(
          providerId: providerId,
          currencyId: usdId,
          quantitiesByProductId: <String, int>{productId: 2},
        );
        controller.recordCurrencyExchange(
          fromCurrencyId: usdId,
          toCurrencyId: cupId,
          fromAmount: 1,
        );

        final removed = controller.purgeOperationalData(
          startDate: DateTime.now().subtract(const Duration(days: 1)),
          endDate: DateTime.now().add(const Duration(days: 1)),
        );
        expect(removed, greaterThan(0));

        expect(controller.sales, isEmpty);
        expect(controller.purchases, isEmpty);
        expect(controller.currencyExchanges, isEmpty);
        expect(controller.cash.movements, isEmpty);
        expect(controller.operationLogs.first.type, 'almacenamiento_purga');

        final invalidRange = controller.purgeOperationalData(
          startDate: DateTime(2026, 1, 2),
          endDate: DateTime(2026, 1, 1),
        );
        expect(invalidRange, 0);
      },
    );

    test(
      '_loadPersistedState carga legacy JSON, completa ready y deja datos persistidos en repositorios',
      () async {
        final dbName =
            'test_load_persisted_state_${DateTime.now().microsecondsSinceEpoch}.db';

        SharedPreferences.setMockInitialValues(<String, Object>{
          'ventas_express_app_data_v1': jsonEncode(<String, dynamic>{
            'counter': 1500,
            'receiptCounter': 5,
            'products': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'P-L1',
                'name': 'Legacy Product',
                'price': 22,
                'stock': 3,
                'barcode': 'LEG-1',
              },
            ],
            'warehouseStockByProductId': <String, dynamic>{'P-L1': 4},
            'moduleNotes': <String, dynamic>{'m1': 'nota legacy'},
          }),
        });

        final dbHelper = DatabaseHelper(databaseName: dbName);
        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        expect(controller.products.length, 1);
        expect(controller.products.first.name, 'Legacy Product');
        expect(controller.warehouseStockFor('P-L1'), 4);
        expect(controller.noteForModule('m1'), 'nota legacy');

        controller.dispose();
        await dbHelper.close();

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelperReload = DatabaseHelper(databaseName: dbName);
        final reloadedController = AppDataController(dbHelper: dbHelperReload);
        await reloadedController.ready;

        expect(reloadedController.products.length, 1);
        expect(reloadedController.products.first.name, 'Legacy Product');
        expect(reloadedController.noteForModule('m1'), 'nota legacy');

        addTearDown(() async {
          reloadedController.dispose();
          await dbHelperReload.close();
          final dbPath = await dbHelperReload.databasePath;
          for (final suffix in <String>['', '-wal', '-shm', '-journal']) {
            final file = File('$dbPath$suffix');
            try {
              await file.delete();
            } on FileSystemException {
              // Ignore: another handle may have removed the sidecar already.
            }
          }
        });
      },
    );

    test(
      '_loadFromGranularRepositories carga entidades y aplica normalizacion de admin/moneda/recibos/counters',
      () async {
        final dbName =
            'test_load_from_granular_${DateTime.now().microsecondsSinceEpoch}.db';
        final dbHelper = DatabaseHelper(databaseName: dbName);

        final metadata = AppMetadataRepository(dbHelper: dbHelper);
        final users = UserRepository(dbHelper: dbHelper);
        final currencies = CurrencyRepository(dbHelper: dbHelper);
        final products = ProductRepository(dbHelper: dbHelper);
        final encryption = DataEncryptionService(
          encryptionKey: Uint8List.fromList(List<int>.filled(32, 5)),
        );
        final customers = CustomerRepository(
          dbHelper: dbHelper,
          encryption: encryption,
        );
        final providers = ProviderRepository(dbHelper: dbHelper);
        final sales = SaleRepository(dbHelper: dbHelper);
        final purchases = PurchaseRepository(dbHelper: dbHelper);
        final exchanges = CurrencyExchangeRepository(dbHelper: dbHelper);
        final logs = OperationLogRepository(dbHelper: dbHelper);
        final cash = CashRepository(dbHelper: dbHelper);

        await metadata.markMigratedLegacyJson();
        await metadata.setCounter('counter', 1);
        await metadata.setCounter('receiptCounter', 3);
        await metadata.setModuleNote('seed-note', 'ok');

        await users.insert(
          WorkerItem(
            id: 'W-ADM-1',
            username: 'admin1',
            name: 'Admin Uno',
            passwordHash: 'legacy-pass-1',
            permissions: const <String>[],
            isAdmin: true,
          ),
        );
        await users.insert(
          WorkerItem(
            id: 'W-ADM-2',
            username: 'admin2',
            name: 'Admin Dos',
            passwordHash: 'legacy-pass-2',
            permissions: const <String>[],
            isAdmin: true,
          ),
        );

        await currencies.insert(
          CurrencyItem(
            id: 'CUR-USD',
            name: 'Dolar',
            code: 'USD',
            rateToBase: 1,
          ),
          isBase: true,
        );
        await currencies.insert(
          CurrencyItem(
            id: 'CUR-CUP',
            name: 'Peso',
            code: 'CUP',
            rateToBase: 500,
          ),
        );

        await products.insert(
          ProductItem(
            id: 'P-1',
            name: 'Prod A',
            price: 20,
            stock: 6,
            barcode: 'A-1',
          ),
        );
        await products.setWarehouseStock('P-1', 9);
        await customers.insert(
          CustomerItem(id: 'C-1', name: 'Cliente A', phone: '5551000'),
        );
        await providers.insert(
          ProviderItem(
            id: 'PR-1',
            name: 'Prov A',
            offers: <ProviderProductOffer>[
              ProviderProductOffer(productId: 'P-1', purchasePrice: 7),
            ],
          ),
        );

        final sale = SaleRecord(
          id: 'S-1',
          receiptNumber: 250,
          customerName: 'Cliente A',
          customerId: 'C-1',
          total: 40,
          paymentMethod: PaymentMethod.cash,
          cashAmount: 40,
          transferAmount: 0,
          lines: <SaleLineItem>[
            SaleLineItem(
              productId: 'P-1',
              productName: 'Prod A',
              quantity: 2,
              unitPrice: 20,
            ),
          ],
          createdAt: DateTime.now(),
        );
        await sales.insertSale(sale);
        final db = await dbHelper.database;
        await db.delete(
          'receipts',
          where: 'sale_id = ?',
          whereArgs: <Object?>['S-1'],
        );

        await purchases.insert(
          PurchaseRecord(
            id: 'PC-1',
            providerId: 'PR-1',
            providerName: 'Prov A',
            currencyId: 'CUR-USD',
            currencyCode: 'USD',
            currencyRateToBase: 1,
            lines: <PurchaseLineItem>[
              PurchaseLineItem(
                productId: 'P-1',
                productName: 'Prod A',
                quantity: 4,
                purchasePrice: 7,
              ),
            ],
            createdAt: DateTime.now(),
            status: DeliveryStatus.pending,
          ),
        );

        await exchanges.insert(
          CurrencyExchangeRecord(
            id: 'EX-1',
            fromCurrencyId: 'CUR-USD',
            fromCurrencyCode: 'USD',
            toCurrencyCode: 'CUR-CUP',
            fromAmount: 1,
            toAmount: 500,
            createdAt: DateTime.now(),
            affectsCashBalance: false,
          ),
        );

        await logs.insert(
          OperationLogRecord(
            id: 'LOG-1',
            type: 'seed',
            title: 'Seed',
            details: 'ok',
            createdAt: DateTime.now(),
          ),
        );

        await cash.openSession(sessionId: 'CS-1', openingBalance: 25);

        final controller = AppDataController(
          dbHelper: dbHelper,
          encryption: encryption,
        );
        await controller.ready;

        expect(controller.products.length, 1);
        expect(controller.warehouseStockFor('P-1'), 9);
        expect(controller.customers.length, 1);
        expect(controller.providers.length, 1);
        expect(controller.sales.length, 1);
        expect(controller.purchases.length, 1);
        expect(controller.currencyExchanges.length, 1);
        expect(controller.operationLogs.length, 1);
        expect(controller.cash.isOpen, isTrue);
        expect(controller.noteForModule('seed-note'), 'ok');

        final adminCount = controller.workers
            .where((WorkerItem worker) => worker.isAdmin)
            .length;
        expect(adminCount, 1);

        expect(controller.baseCurrency.code, 'USD');
        expect(controller.baseCurrency.rateToBase, closeTo(1, 0.000001));
        final cup = controller.currencies.firstWhere(
          (CurrencyItem currency) => currency.code == 'CUP',
        );
        expect(cup.rateToBase, closeTo(1 / 500, 0.000001));

        expect(controller.receipts.length, 1);
        expect(controller.receipts.first.saleId, 'S-1');

        final nextReceiptOk = controller.recordSale(
          customerName: 'Cliente B',
          lines: <SaleLineItem>[
            SaleLineItem(
              productId: 'P-1',
              productName: 'Prod A',
              quantity: 1,
              unitPrice: 20,
            ),
          ],
        );
        expect(nextReceiptOk, isTrue);
        expect(controller.sales.first.receiptNumber, greaterThan(250));

        expect(controller.nextId(), greaterThanOrEqualTo(1001));

        controller.dispose();
        await dbHelper.close();

        addTearDown(() async {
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
      },
    );

    test(
      '_migrateToGranularRepositories migra estado legacy JSON hacia SQLite',
      () async {
        final dbName =
            'test_migrate_to_granular_${DateTime.now().microsecondsSinceEpoch}.db';

        SharedPreferences.setMockInitialValues(<String, Object>{
          'ventas_express_app_data_v1': jsonEncode(<String, dynamic>{
            'counter': 1700,
            'receiptCounter': 90,
            'products': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'P-M1',
                'name': 'Migrado',
                'price': 12,
                'stock': 2,
                'barcode': 'M-1',
              },
            ],
            'warehouseStockByProductId': <String, dynamic>{'P-M1': 11},
            'workers': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'W-M1',
                'username': 'adminm',
                'name': 'Admin Migrado',
                'password': '1234',
                'permissions': <String>[],
                'isAdmin': true,
              },
            ],
            'currencies': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'CUR-M1',
                'name': 'Dolar',
                'code': 'USD',
                'rateToBase': 1,
              },
            ],
            'baseCurrencyId': 'CUR-M1',
            'moduleNotes': <String, dynamic>{'legacy': 'migrado'},
          }),
        });

        final dbHelper = DatabaseHelper(databaseName: dbName);
        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        final metadata = AppMetadataRepository(dbHelper: dbHelper);
        expect(await metadata.hasMigratedLegacyJson(), isTrue);

        expect(controller.products.length, 1);
        expect(controller.products.first.id, 'P-M1');
        expect(controller.warehouseStockFor('P-M1'), 11);
        expect(controller.workers.length, 1);
        expect(controller.workers.first.isAdmin, isTrue);
        expect(controller.currencies.length, 1);
        expect(controller.baseCurrency.id, 'CUR-M1');
        expect(controller.noteForModule('legacy'), 'migrado');

        controller.dispose();
        await dbHelper.close();

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final reloadDbHelper = DatabaseHelper(databaseName: dbName);
        final reloaded = AppDataController(dbHelper: reloadDbHelper);
        await reloaded.ready;

        expect(reloaded.products.length, 1);
        expect(reloaded.products.first.name, 'Migrado');
        expect(reloaded.warehouseStockFor('P-M1'), 11);
        expect(reloaded.workers.length, 1);
        expect(reloaded.workers.first.username, 'adminm');
        expect(reloaded.baseCurrency.code, 'USD');
        expect(reloaded.noteForModule('legacy'), 'migrado');
        expect(reloaded.nextId(), greaterThanOrEqualTo(1701));

        addTearDown(() async {
          reloaded.dispose();
          await reloadDbHelper.close();
          final dbPath = await reloadDbHelper.databasePath;
          for (final suffix in <String>['', '-wal', '-shm', '-journal']) {
            final file = File('$dbPath$suffix');
            try {
              await file.delete();
            } on FileSystemException {
              // Ignore: another handle may have removed the sidecar already.
            }
          }
        });
      },
    );

    test(
      '_applyDecodedState aplica JSON y corrige admin unico, moneda base y recibos faltantes',
      () async {
        final dbName =
            'test_apply_decoded_state_${DateTime.now().microsecondsSinceEpoch}.db';
        final nowIso = DateTime.now().toIso8601String();

        SharedPreferences.setMockInitialValues(<String, Object>{
          'ventas_express_app_data_v1': jsonEncode(<String, dynamic>{
            'counter': 10,
            'receiptCounter': 1,
            'products': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'P-A1',
                'name': 'Producto A',
                'price': 21,
                'stock': 3,
                'barcode': 'AA-1',
              },
            ],
            'workers': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'W-A1',
                'username': 'AdminUno',
                'name': 'Admin Uno',
                'password': '1234',
                'permissions': <String>['admin.panel'],
                'isAdmin': true,
              },
              <String, dynamic>{
                'id': 'W-A2',
                'username': 'AdminDos',
                'name': 'Admin Dos',
                'password': '1234',
                'permissions': <String>['admin.panel'],
                'isAdmin': true,
              },
            ],
            'currencies': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'CUR-A2',
                'name': 'Peso',
                'code': 'CUP',
                'rateToBase': 500,
              },
              <String, dynamic>{
                'id': 'CUR-A1',
                'name': 'Dolar',
                'code': 'USD',
                'rateToBase': 1,
              },
            ],
            'baseCurrencyId': 'CUR-NO-EXISTE',
            'sales': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'S-777',
                'receiptNumber': 777,
                'customerName': 'Cliente JSON',
                'total': 42,
                'paymentMethod': 'cash',
                'cashAmount': 42,
                'transferAmount': 0,
                'lines': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'productId': 'P-A1',
                    'productName': 'Producto A',
                    'quantity': 2,
                    'unitPrice': 21,
                  },
                ],
                'createdAt': nowIso,
              },
            ],
            'receipts': <Map<String, dynamic>>[],
          }),
        });

        final dbHelper = DatabaseHelper(databaseName: dbName);
        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        expect(controller.nextId(), greaterThanOrEqualTo(1001));

        final admins = controller.workers
            .where((WorkerItem worker) => worker.isAdmin)
            .toList();
        expect(admins.length, 1);
        expect(
          controller.workers.any((WorkerItem worker) => !worker.isAdmin),
          isTrue,
        );

        expect(controller.baseCurrency.id, 'CUR-A2');
        expect(controller.baseCurrency.rateToBase, closeTo(1, 0.000001));
        final usd = controller.currencies.firstWhere(
          (CurrencyItem currency) => currency.code == 'USD',
        );
        expect(usd.rateToBase, closeTo(1, 0.000001));

        expect(controller.receipts.length, 1);
        expect(controller.receipts.first.saleId, 'S-777');

        final saleOk = controller.recordSale(
          customerName: 'Cliente Nuevo',
          lines: <SaleLineItem>[
            SaleLineItem(
              productId: 'P-A1',
              productName: 'Producto A',
              quantity: 1,
              unitPrice: 21,
            ),
          ],
        );
        expect(saleOk, isTrue);
        expect(controller.sales.first.receiptNumber, greaterThan(777));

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
      },
    );
  });
}
