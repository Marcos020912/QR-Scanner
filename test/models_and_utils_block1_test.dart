import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ventas_express/app/home/app_data_controller.dart';
import 'package:ventas_express/core/db/database_helper.dart';
import 'package:ventas_express/core/db/repositories/repositories.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('Pruebas unitarias — Modelos y utilidades (bloques 1 a 9)', () {
    test(
      'ProductItem.copyWith actualiza campos, preserva no especificados y clearBarcode funciona',
      () {
        final product = ProductItem(
          id: 'P-1',
          name: 'Cafe',
          price: 120,
          stock: 8,
          barcode: '123456',
        );

        final updated = product.copyWith(name: 'Cafe molido', price: 135);
        expect(updated.id, product.id);
        expect(updated.name, 'Cafe molido');
        expect(updated.price, 135);
        expect(updated.stock, product.stock);
        expect(updated.barcode, product.barcode);

        final cleared = product.copyWith(barcode: '999999', clearBarcode: true);
        expect(cleared.barcode, isNull);
      },
    );

    test(
      'CustomerItem.copyWith actualiza y preserva campos no especificados',
      () {
        final customer = CustomerItem(id: 'C-1', name: 'Ana', phone: '5551234');

        final updated = customer.copyWith(name: 'Ana Maria');
        expect(updated.id, customer.id);
        expect(updated.name, 'Ana Maria');
        expect(updated.phone, customer.phone);
      },
    );

    test(
      'ProviderItem.copyWith actualiza campos y preserva los no especificados',
      () {
        final original = ProviderItem(
          id: 'V-1',
          name: 'Proveedor Uno',
          offers: <ProviderProductOffer>[
            ProviderProductOffer(
              productId: 'P-1',
              purchasePrice: 45,
              deliveryPrice: 2,
            ),
          ],
        );

        final updated = original.copyWith(
          name: 'Proveedor Renovado',
          offers: <ProviderProductOffer>[
            ProviderProductOffer(productId: 'P-2', purchasePrice: 50),
          ],
        );

        expect(updated.id, original.id);
        expect(updated.name, 'Proveedor Renovado');
        expect(updated.offers.length, 1);
        expect(updated.offers.first.productId, 'P-2');

        final preserved = original.copyWith();
        expect(preserved.id, original.id);
        expect(preserved.name, original.name);
        expect(preserved.offers.length, original.offers.length);
        expect(
          preserved.offers.first.productId,
          original.offers.first.productId,
        );
      },
    );

    test(
      'ProviderItem.offers es inmutable y no se puede modificar externamente',
      () {
        final sourceOffers = <ProviderProductOffer>[
          ProviderProductOffer(productId: 'P-1', purchasePrice: 12),
        ];

        final provider = ProviderItem(
          id: 'V-2',
          name: 'Proveedor Dos',
          offers: sourceOffers,
        );

        expect(
          () => provider.offers.add(
            ProviderProductOffer(productId: 'P-2', purchasePrice: 20),
          ),
          throwsUnsupportedError,
        );

        sourceOffers.add(
          ProviderProductOffer(productId: 'P-3', purchasePrice: 30),
        );

        expect(provider.offers.length, 1);
        expect(provider.offers.first.productId, 'P-1');
      },
    );

    test('ProviderProductOffer soporta campos requeridos y opcionales', () {
      final withDelivery = ProviderProductOffer(
        productId: 'P-1',
        purchasePrice: 100,
        deliveryPrice: 7,
      );

      expect(withDelivery.productId, 'P-1');
      expect(withDelivery.purchasePrice, 100);
      expect(withDelivery.deliveryPrice, 7);

      final withoutDelivery = ProviderProductOffer(
        productId: 'P-2',
        purchasePrice: 80,
      );

      expect(withoutDelivery.productId, 'P-2');
      expect(withoutDelivery.purchasePrice, 80);
      expect(withoutDelivery.deliveryPrice, isNull);
    });

    test('PurchaseLineItem.lineTotal calcula quantity * purchasePrice', () {
      final line = PurchaseLineItem(
        productId: 'P-10',
        productName: 'Harina',
        quantity: 4,
        purchasePrice: 12.5,
      );

      expect(line.lineTotal, 50);
    });

    test('PurchaseRecord.total suma los lineTotal de cada linea', () {
      final record = PurchaseRecord(
        id: 'PO-1',
        providerId: 'V-1',
        providerName: 'Proveedor Uno',
        currencyId: 'CUR-USD',
        currencyCode: 'USD',
        currencyRateToBase: 1,
        lines: <PurchaseLineItem>[
          PurchaseLineItem(
            productId: 'P-1',
            productName: 'Cafe',
            quantity: 2,
            purchasePrice: 10,
          ),
          PurchaseLineItem(
            productId: 'P-2',
            productName: 'Azucar',
            quantity: 3,
            purchasePrice: 5.5,
          ),
        ],
        createdAt: DateTime(2026, 5, 21),
        status: DeliveryStatus.pending,
      );

      expect(record.total, closeTo(36.5, 0.0001));
    });

    test(
      'PurchaseRecord.isPending retorna true solo cuando status es pending',
      () {
        final pending = PurchaseRecord(
          id: 'PO-2',
          providerId: 'V-1',
          providerName: 'Proveedor Uno',
          currencyId: 'CUR-USD',
          currencyCode: 'USD',
          currencyRateToBase: 1,
          lines: const <PurchaseLineItem>[],
          createdAt: DateTime(2026, 5, 21),
          status: DeliveryStatus.pending,
        );

        final completed = pending.copyWith(status: DeliveryStatus.completed);

        expect(pending.isPending, isTrue);
        expect(completed.isPending, isFalse);
      },
    );

    test(
      'PurchaseRecord.copyWith actualiza campos y clearDestination/clearResolvedAt funcionan',
      () {
        final original = PurchaseRecord(
          id: 'PO-3',
          providerId: 'V-2',
          providerName: 'Proveedor Dos',
          currencyId: 'CUR-CUP',
          currencyCode: 'CUP',
          currencyRateToBase: 1,
          lines: const <PurchaseLineItem>[],
          createdAt: DateTime(2026, 5, 20),
          status: DeliveryStatus.completed,
          destination: InventoryDestination.store,
          resolvedAt: DateTime(2026, 5, 21, 10, 30),
        );

        final updated = original.copyWith(
          providerName: 'Proveedor Dos S.A.',
          currencyRateToBase: 1.2,
          destination: InventoryDestination.warehouse,
          resolvedAt: DateTime(2026, 5, 21, 12, 0),
        );
        expect(updated.providerName, 'Proveedor Dos S.A.');
        expect(updated.currencyRateToBase, 1.2);
        expect(updated.destination, InventoryDestination.warehouse);
        expect(updated.resolvedAt, DateTime(2026, 5, 21, 12, 0));

        final cleared = updated.copyWith(
          clearDestination: true,
          clearResolvedAt: true,
        );
        expect(cleared.destination, isNull);
        expect(cleared.resolvedAt, isNull);
      },
    );

    test('SaleLineItem.lineTotal calcula quantity * unitPrice', () {
      final line = SaleLineItem(
        productId: 'P-20',
        productName: 'Leche',
        quantity: 3,
        unitPrice: 18,
      );

      expect(line.lineTotal, 54);
    });

    test(
      'SaleRecord soporta campos requeridos y opcionales como customerId',
      () {
        final createdAt = DateTime(2026, 5, 21, 14, 0);
        final lines = <SaleLineItem>[
          SaleLineItem(
            productId: 'P-1',
            productName: 'Cafe',
            quantity: 2,
            unitPrice: 25,
          ),
        ];

        final withCustomer = SaleRecord(
          id: 'S-1001',
          receiptNumber: 1001,
          customerName: 'Carlos',
          customerId: 'C-9',
          total: 50,
          paymentMethod: PaymentMethod.cash,
          cashAmount: 50,
          transferAmount: 0,
          lines: lines,
          createdAt: createdAt,
        );

        final withoutCustomer = SaleRecord(
          id: 'S-1002',
          receiptNumber: 1002,
          customerName: 'Cliente general',
          total: 30,
          paymentMethod: PaymentMethod.transfer,
          cashAmount: 0,
          transferAmount: 30,
          lines: lines,
          createdAt: createdAt,
        );

        expect(withCustomer.customerId, 'C-9');
        expect(withCustomer.total, 50);
        expect(withCustomer.paymentMethod, PaymentMethod.cash);

        expect(withoutCustomer.customerId, isNull);
        expect(withoutCustomer.paymentMethod, PaymentMethod.transfer);
        expect(withoutCustomer.transferAmount, 30);
      },
    );

    test('CashMovement soporta campos requeridos', () {
      final createdAt = DateTime(2026, 5, 21, 15, 20);
      final movement = CashMovement(
        id: 'CM-1',
        amount: 120,
        reason: 'Apertura de caja',
        isIncome: true,
        createdAt: createdAt,
      );

      expect(movement.id, 'CM-1');
      expect(movement.amount, 120);
      expect(movement.reason, 'Apertura de caja');
      expect(movement.isIncome, isTrue);
      expect(movement.createdAt, createdAt);
    });

    test('StockSnapshot.toJson y fromJson serializan correctamente', () {
      final snapshot = StockSnapshot(
        productId: 'P-33',
        productName: 'Galletas',
        storeStock: 5,
        warehouseStock: 11,
      );

      final json = snapshot.toJson();
      final restored = StockSnapshot.fromJson(json);

      expect(restored.productId, snapshot.productId);
      expect(restored.productName, snapshot.productName);
      expect(restored.storeStock, snapshot.storeStock);
      expect(restored.warehouseStock, snapshot.warehouseStock);
      expect(restored.total, 16);
    });

    test(
      'StockCountDifference calcula difference, storeDifference y warehouseDifference',
      () {
        final diff = StockCountDifference(
          productId: 'P-44',
          productName: 'Arroz',
          storeTheoretical: 10,
          warehouseTheoretical: 20,
          storeReal: 8,
          warehouseReal: 23,
        );

        expect(diff.theoreticalQuantity, 30);
        expect(diff.realQuantity, 31);
        expect(diff.difference, 1);
        expect(diff.storeDifference, -2);
        expect(diff.warehouseDifference, 3);
      },
    );

    test(
      'StockCountDifference.toJson/fromJson soporta formato nuevo y legacy sin store/warehouse',
      () {
        final original = StockCountDifference(
          productId: 'P-55',
          productName: 'Aceite',
          storeTheoretical: 9,
          warehouseTheoretical: 4,
          storeReal: 10,
          warehouseReal: 3,
        );

        final json = original.toJson();
        final restored = StockCountDifference.fromJson(json);

        expect(restored.productId, original.productId);
        expect(restored.productName, original.productName);
        expect(restored.storeTheoretical, original.storeTheoretical);
        expect(restored.warehouseTheoretical, original.warehouseTheoretical);
        expect(restored.storeReal, original.storeReal);
        expect(restored.warehouseReal, original.warehouseReal);

        final legacyJson = <String, dynamic>{
          'productId': 'P-56',
          'productName': 'Frijol',
          'theoreticalQuantity': 12,
          'realQuantity': 9,
        };

        final legacyRestored = StockCountDifference.fromJson(legacyJson);

        expect(legacyRestored.productId, 'P-56');
        expect(legacyRestored.productName, 'Frijol');
        expect(legacyRestored.storeTheoretical, 12);
        expect(legacyRestored.warehouseTheoretical, 0);
        expect(legacyRestored.storeReal, 9);
        expect(legacyRestored.warehouseReal, 0);
        expect(legacyRestored.difference, -3);
      },
    );

    test(
      'CashSession soporta campos requeridos/opcionales y copyWith funciona',
      () {
        final openedAt = DateTime(2026, 5, 21, 8, 0);
        final closedAt = DateTime(2026, 5, 21, 18, 15);
        final movement = CashMovement(
          id: 'CM-10',
          amount: 50,
          reason: 'Ingreso manual',
          isIncome: true,
          createdAt: DateTime(2026, 5, 21, 9, 0),
        );
        final diff = StockCountDifference(
          productId: 'P-90',
          productName: 'Refresco',
          storeTheoretical: 4,
          warehouseTheoretical: 6,
          storeReal: 5,
          warehouseReal: 6,
        );
        final snapshot = StockSnapshot(
          productId: 'P-90',
          productName: 'Refresco',
          storeStock: 4,
          warehouseStock: 6,
        );

        final session = CashSession(
          isOpen: false,
          openingBalance: 200,
          currentBalance: 350,
          sessionId: 'CS-1',
          movements: <CashMovement>[movement],
          openedAt: openedAt,
          closedAt: closedAt,
          realClosingBalance: 360,
          cashDifference: 10,
          stockDifferences: <StockCountDifference>[diff],
          openingStockSnapshots: <StockSnapshot>[snapshot],
        );

        expect(session.isOpen, isFalse);
        expect(session.openingBalance, 200);
        expect(session.currentBalance, 350);
        expect(session.sessionId, 'CS-1');
        expect(session.movements.length, 1);
        expect(session.openedAt, openedAt);
        expect(session.closedAt, closedAt);
        expect(session.realClosingBalance, 360);
        expect(session.cashDifference, 10);
        expect(session.stockDifferences.length, 1);
        expect(session.openingStockSnapshots.length, 1);

        final updated = session.copyWith(isOpen: true, currentBalance: 355);
        expect(updated.isOpen, isTrue);
        expect(updated.currentBalance, 355);
        expect(updated.openingBalance, session.openingBalance);
        expect(updated.sessionId, session.sessionId);
      },
    );

    test(
      'CashSession.cashDifference refleja realClosingBalance - currentBalance',
      () {
        final currentBalance = 500.0;
        final realClosingBalance = 560.5;

        final session = CashSession(
          isOpen: false,
          openingBalance: 100,
          currentBalance: currentBalance,
          movements: const <CashMovement>[],
          realClosingBalance: realClosingBalance,
          cashDifference: realClosingBalance - currentBalance,
        );

        expect(
          session.cashDifference,
          closeTo(session.realClosingBalance! - session.currentBalance, 0.0001),
        );
      },
    );

    test(
      'CurrencyItem.copyWith actualiza campos y preserva no especificados',
      () {
        final currency = CurrencyItem(
          id: 'CUR-1',
          name: 'Peso Cubano',
          code: 'CUP',
          rateToBase: 1,
        );

        final updated = currency.copyWith(name: 'Dolar', code: 'USD');

        expect(updated.id, currency.id);
        expect(updated.name, 'Dolar');
        expect(updated.code, 'USD');
        expect(updated.rateToBase, currency.rateToBase);
      },
    );

    test(
      'CurrencyExchangeRecord soporta campos requeridos y opcional affectsCashBalance',
      () {
        final createdAt = DateTime(2026, 5, 21, 19, 5);

        final defaultFlag = CurrencyExchangeRecord(
          id: 'EX-1',
          fromCurrencyId: 'CUR-CUP',
          fromCurrencyCode: 'CUP',
          toCurrencyCode: 'USD',
          fromAmount: 500,
          toAmount: 1,
          createdAt: createdAt,
        );

        final customFlag = CurrencyExchangeRecord(
          id: 'EX-2',
          fromCurrencyId: 'CUR-USD',
          fromCurrencyCode: 'USD',
          toCurrencyCode: 'EUR',
          fromAmount: 10,
          toAmount: 9.2,
          createdAt: createdAt,
          affectsCashBalance: true,
        );

        expect(defaultFlag.affectsCashBalance, isFalse);
        expect(customFlag.affectsCashBalance, isTrue);
        expect(customFlag.fromCurrencyCode, 'USD');
        expect(customFlag.toCurrencyCode, 'EUR');
      },
    );

    test(
      'OperationLogRecord soporta campos requeridos y opcionales userId/userName',
      () {
        final createdAt = DateTime(2026, 5, 21, 20, 0);

        final withoutUser = OperationLogRecord(
          id: 'LOG-1',
          type: 'venta',
          title: 'Venta registrada',
          details: 'Ticket #1001',
          createdAt: createdAt,
        );

        final withUser = OperationLogRecord(
          id: 'LOG-2',
          type: 'caja',
          title: 'Caja abierta',
          details: 'Monto inicial 200',
          createdAt: createdAt,
          userId: 'U-1',
          userName: 'Admin',
        );

        expect(withoutUser.userId, isNull);
        expect(withoutUser.userName, isNull);
        expect(withUser.userId, 'U-1');
        expect(withUser.userName, 'Admin');
        expect(withUser.type, 'caja');
      },
    );
    test('ReceiptRecord soporta campos requeridos', () {
      final createdAt = DateTime(2026, 5, 21, 21, 10);
      final receipt = ReceiptRecord(
        id: 'R-1001',
        saleId: 'S-1001',
        receiptNumber: 1001,
        customerName: 'Cliente general',
        total: 250.75,
        createdAt: createdAt,
      );

      expect(receipt.id, 'R-1001');
      expect(receipt.saleId, 'S-1001');
      expect(receipt.receiptNumber, 1001);
      expect(receipt.customerName, 'Cliente general');
      expect(receipt.total, 250.75);
      expect(receipt.createdAt, createdAt);
    });

    test('WorkerItem.copyWith actualiza campos y clearPassword funciona', () {
      final worker = WorkerItem(
        id: 'W-1',
        username: 'worker',
        name: 'Trabajador',
        passwordHash: r'pbkdf2_sha256$120000$abc$def',
        permissions: <String>['ventas', 'clientes'],
      );

      final updated = worker.copyWith(name: 'Trabajador Editado');
      expect(updated.id, worker.id);
      expect(updated.username, worker.username);
      expect(updated.name, 'Trabajador Editado');
      expect(updated.passwordHash, worker.passwordHash);
      expect(updated.permissions, worker.permissions);

      final cleared = worker.copyWith(clearPassword: true);
      expect(cleared.passwordHash, isEmpty);
      expect(cleared.name, worker.name);
    });

    test(
      '_normalizePermissions filtra invalidos, lowercases, deduplica y ordena',
      () {
        final worker = WorkerItem(
          id: 'W-2',
          username: 'normalizador',
          name: 'Normalizador',
          passwordHash: 'hash',
          permissions: <String>[
            '  Ventas  ',
            'inventario',
            '',
            'VENTAS',
            '   ',
            'Clientes',
          ],
          isAdmin: false,
        );

        expect(worker.permissions, <String>[
          'clientes',
          'inventario',
          'ventas',
        ]);
      },
    );

    test(
      r'_hashPassword genera formato pbkdf2_sha256$iter$salt$hash',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelper = DatabaseHelper(
          databaseName: 'test_hash_${DateTime.now().microsecondsSinceEpoch}.db',
        );
        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        addTearDown(() async {
          controller.dispose();
          await dbHelper.close();
          final dbFile = File(await dbHelper.databasePath);
          if (await dbFile.exists()) {
            await dbFile.delete();
          }
        });

        final created = controller.createInitialAdmin(
          username: 'adminhash',
          name: 'Admin Hash',
          password: 'secreto123',
        );

        expect(created, isTrue);
        final hash = controller.workers.single.passwordHash;
        expect(hash, isNot('secreto123'));
        expect(hash, matches(RegExp(r'^pbkdf2_sha256\$\d+\$[^\$]+\$[^\$]+$')));
      },
    );

    test('_verifyPassword valida hash y maneja formato legacy', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final dbName = 'test_verify_${DateTime.now().microsecondsSinceEpoch}.db';
      final dbHelper = DatabaseHelper(databaseName: dbName);
      final userRepository = UserRepository(dbHelper: dbHelper);

      await userRepository.insert(
        WorkerItem(
          id: 'U-LEG',
          username: 'legacy',
          name: 'Legacy User',
          passwordHash: 'plainpass',
          permissions: const <String>[],
          isAdmin: false,
        ),
      );

      final controller = AppDataController(dbHelper: dbHelper);
      await controller.ready;

      addTearDown(() async {
        controller.dispose();
        await dbHelper.close();
        final dbFile = File(await dbHelper.databasePath);
        if (await dbFile.exists()) {
          await dbFile.delete();
        }
      });

      final hashedCreated = controller.createInitialAdmin(
        username: 'adminverify',
        name: 'Admin Verify',
        password: 'clave1234',
      );
      expect(hashedCreated, isTrue);

      expect(
        controller.authenticateUser(
          username: 'adminverify',
          password: 'clave1234',
        ),
        isNotNull,
      );
      expect(
        controller.authenticateUser(
          username: 'adminverify',
          password: 'incorrecta',
        ),
        isNull,
      );

      expect(
        controller.authenticateUser(username: 'legacy', password: 'plainpass'),
        isNotNull,
      );
      expect(
        controller.authenticateUser(username: 'legacy', password: 'otra'),
        isNull,
      );
    });

    test(
      '_constantTimeEquals via _verifyPassword acepta hash correcto y rechaza hash alterado de igual longitud',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelper = DatabaseHelper(
          databaseName:
              'test_consteq_${DateTime.now().microsecondsSinceEpoch}.db',
        );
        final userRepository = UserRepository(dbHelper: dbHelper);

        AppDataController controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        final created = controller.createInitialAdmin(
          username: 'cmpadmin',
          name: 'Compare Admin',
          password: 'cmp12345',
        );
        expect(created, isTrue);

        final originalHash = controller.workers.single.passwordHash;
        final parts = originalHash.split(r'$');
        final digest = parts[3];
        final lastChar = digest.substring(digest.length - 1);
        final replacement = lastChar == 'A' ? 'B' : 'A';
        final tamperedDigest =
            '${digest.substring(0, digest.length - 1)}$replacement';
        final tamperedHash =
            '${parts[0]}\$${parts[1]}\$${parts[2]}\$$tamperedDigest';

        await userRepository.insert(
          WorkerItem(
            id: 'W-CMP-BAD',
            username: 'cmpbad',
            name: 'Compare Bad',
            passwordHash: tamperedHash,
            permissions: const <String>[],
          ),
        );

        controller.dispose();
        await dbHelper.close();

        controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        addTearDown(() async {
          controller.dispose();
          await dbHelper.close();
          final dbFile = File(await dbHelper.databasePath);
          if (await dbFile.exists()) {
            await dbFile.delete();
          }
        });

        expect(
          controller.authenticateUser(
            username: 'cmpadmin',
            password: 'cmp12345',
          ),
          isNotNull,
        );
        expect(
          controller.authenticateUser(username: 'cmpbad', password: 'cmp12345'),
          isNull,
        );
      },
    );

    test(
      '_normalizeBase64Url permite verificar hashes pbkdf2 sin padding',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelper = DatabaseHelper(
          databaseName:
              'test_b64url_${DateTime.now().microsecondsSinceEpoch}.db',
        );
        final userRepository = UserRepository(dbHelper: dbHelper);

        AppDataController controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        final created = controller.createInitialAdmin(
          username: 'padadmin',
          name: 'Pad Admin',
          password: 'pad12345',
        );
        expect(created, isTrue);

        final originalHash = controller.workers.single.passwordHash;
        final parts = originalHash.split(r'$');
        final noPaddingHash =
            '${parts[0]}\$${parts[1]}\$${parts[2].replaceAll('=', '')}\$${parts[3].replaceAll('=', '')}';

        await userRepository.insert(
          WorkerItem(
            id: 'W-PAD',
            username: 'paduser',
            name: 'Pad User',
            passwordHash: noPaddingHash,
            permissions: const <String>[],
          ),
        );

        controller.dispose();
        await dbHelper.close();

        controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        addTearDown(() async {
          controller.dispose();
          await dbHelper.close();
          final dbFile = File(await dbHelper.databasePath);
          if (await dbFile.exists()) {
            await dbFile.delete();
          }
        });

        expect(
          controller.authenticateUser(
            username: 'paduser',
            password: 'pad12345',
          ),
          isNotNull,
        );
      },
    );

    test('_normalizeCurrencyCode aplica trim + uppercase', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final dbHelper = DatabaseHelper(
        databaseName:
            'test_currency_norm_${DateTime.now().microsecondsSinceEpoch}.db',
      );
      final controller = AppDataController(dbHelper: dbHelper);
      await controller.ready;

      addTearDown(() async {
        controller.dispose();
        await dbHelper.close();
        final dbFile = File(await dbHelper.databasePath);
        if (await dbFile.exists()) {
          await dbFile.delete();
        }
      });

      final addedBase = controller.addCurrency(
        name: 'Peso Cubano',
        code: '  cup  ',
        rateToBase: 1,
      );
      final addedSecond = controller.addCurrency(
        name: 'Dolar',
        code: '  usd',
        rateToBase: 1 / 500,
      );

      expect(addedBase, isTrue);
      expect(addedSecond, isTrue);
      expect(controller.currencies[0].code, 'CUP');
      expect(controller.currencies[1].code, 'USD');
    });

    test('_normalizeUsername aplica trim + lowercase', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final dbHelper = DatabaseHelper(
        databaseName:
            'test_username_norm_${DateTime.now().microsecondsSinceEpoch}.db',
      );
      final controller = AppDataController(dbHelper: dbHelper);
      await controller.ready;

      addTearDown(() async {
        controller.dispose();
        await dbHelper.close();
        final dbFile = File(await dbHelper.databasePath);
        if (await dbFile.exists()) {
          await dbFile.delete();
        }
      });

      final created = controller.createInitialAdmin(
        username: '  AdMiN  ',
        name: 'Administrador',
        password: 'clave1234',
      );

      expect(created, isTrue);
      expect(controller.workers.single.username, 'admin');
      expect(
        controller.authenticateUser(
          username: '  ADMIN ',
          password: 'clave1234',
        ),
        isNotNull,
      );

      final duplicate = controller.addWorker(
        username: ' Admin ',
        name: 'Duplicado',
        password: 'abcd1234',
        permissions: <String>['ventas'],
      );
      expect(duplicate, isFalse);
    });

    test(
      '_normalizeOptionalBarcode retorna null si vacio y trim si tiene valor',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelper = DatabaseHelper(
          databaseName:
              'test_barcode_norm_${DateTime.now().microsecondsSinceEpoch}.db',
        );
        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        addTearDown(() async {
          controller.dispose();
          await dbHelper.close();
          final dbFile = File(await dbHelper.databasePath);
          if (await dbFile.exists()) {
            await dbFile.delete();
          }
        });

        controller.addProduct(name: 'Cafe', price: 100, barcode: '  ABC-123  ');
        final product = controller.products.single;
        expect(product.barcode, 'ABC-123');

        final updated = controller.updateProduct(
          productId: product.id,
          name: product.name,
          price: product.price,
          barcode: '   ',
        );

        expect(updated, isTrue);
        expect(controller.products.single.barcode, isNull);
      },
    );

    test(
      '_normalizeOptionalText retorna null si vacio y trim si tiene valor',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelper = DatabaseHelper(
          databaseName:
              'test_optional_text_${DateTime.now().microsecondsSinceEpoch}.db',
        );
        AppDataController controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        controller.saveModuleNote(moduleId: 'm1', note: '   ');
        expect(controller.noteForModule('m1'), '');

        controller.saveModuleNote(moduleId: 'm1', note: '  nota interna  ');
        expect(controller.noteForModule('m1'), 'nota interna');
        await Future<void>.delayed(const Duration(milliseconds: 80));

        controller.dispose();
        await dbHelper.close();

        controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        addTearDown(() async {
          controller.dispose();
          await dbHelper.close();
          final dbFile = File(await dbHelper.databasePath);
          if (await dbFile.exists()) {
            await dbFile.delete();
          }
        });

        expect(controller.noteForModule('m1'), 'nota interna');
      },
    );

    test(
      '_startOfDay via purge incluye registros de la misma fecha desde 00:00',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelper = DatabaseHelper(
          databaseName:
              'test_start_day_${DateTime.now().microsecondsSinceEpoch}.db',
        );
        final logRepository = OperationLogRepository(dbHelper: dbHelper);

        await logRepository.insert(
          OperationLogRecord(
            id: 'L-IN-START',
            type: 'test',
            title: 'In range by day start',
            details: 'Debe eliminarse',
            createdAt: DateTime(2026, 6, 10, 0, 5),
          ),
        );
        await logRepository.insert(
          OperationLogRecord(
            id: 'L-OUT-START',
            type: 'test',
            title: 'Out of range previous day',
            details: 'Debe permanecer',
            createdAt: DateTime(2026, 6, 9, 23, 59),
          ),
        );

        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        addTearDown(() async {
          controller.dispose();
          await dbHelper.close();
          final dbFile = File(await dbHelper.databasePath);
          if (await dbFile.exists()) {
            await dbFile.delete();
          }
        });

        final removed = controller.purgeOperationalData(
          startDate: DateTime(2026, 6, 10, 15, 0),
          endDate: DateTime(2026, 6, 10, 18, 0),
        );

        expect(removed, 1);
        expect(
          controller.operationLogs.any(
            (OperationLogRecord log) => log.id == 'L-IN-START',
          ),
          isFalse,
        );
        expect(
          controller.operationLogs.any(
            (OperationLogRecord log) => log.id == 'L-OUT-START',
          ),
          isTrue,
        );
      },
    );

    test(
      '_endOfDay via purge incluye registros de la misma fecha hasta 23:59',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelper = DatabaseHelper(
          databaseName:
              'test_end_day_${DateTime.now().microsecondsSinceEpoch}.db',
        );
        final logRepository = OperationLogRepository(dbHelper: dbHelper);

        await logRepository.insert(
          OperationLogRecord(
            id: 'L-IN-END',
            type: 'test',
            title: 'In range by day end',
            details: 'Debe eliminarse',
            createdAt: DateTime(2026, 6, 11, 23, 50),
          ),
        );
        await logRepository.insert(
          OperationLogRecord(
            id: 'L-OUT-END',
            type: 'test',
            title: 'Out of range next day',
            details: 'Debe permanecer',
            createdAt: DateTime(2026, 6, 12, 0, 1),
          ),
        );

        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        addTearDown(() async {
          controller.dispose();
          await dbHelper.close();
          final dbFile = File(await dbHelper.databasePath);
          if (await dbFile.exists()) {
            await dbFile.delete();
          }
        });

        final removed = controller.purgeOperationalData(
          startDate: DateTime(2026, 6, 11, 9, 0),
          endDate: DateTime(2026, 6, 11, 10, 0),
        );

        expect(removed, 1);
        expect(
          controller.operationLogs.any(
            (OperationLogRecord log) => log.id == 'L-IN-END',
          ),
          isFalse,
        );
        expect(
          controller.operationLogs.any(
            (OperationLogRecord log) => log.id == 'L-OUT-END',
          ),
          isTrue,
        );
      },
    );

    test(
      '_isWithinRange via purge es inclusivo en limites y excluye fuera de rango',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelper = DatabaseHelper(
          databaseName:
              'test_range_bounds_${DateTime.now().microsecondsSinceEpoch}.db',
        );
        final logRepository = OperationLogRepository(dbHelper: dbHelper);

        await logRepository.insert(
          OperationLogRecord(
            id: 'L-START-BOUND',
            type: 'test',
            title: 'Start bound',
            details: 'Debe eliminarse',
            createdAt: DateTime(2026, 6, 12, 0, 0, 0, 0),
          ),
        );
        await logRepository.insert(
          OperationLogRecord(
            id: 'L-END-BOUND',
            type: 'test',
            title: 'End bound',
            details: 'Debe eliminarse',
            createdAt: DateTime(2026, 6, 12, 23, 59, 59, 999),
          ),
        );
        await logRepository.insert(
          OperationLogRecord(
            id: 'L-OUT-BOUND',
            type: 'test',
            title: 'Outside',
            details: 'Debe permanecer',
            createdAt: DateTime(2026, 6, 13, 0, 0, 0, 0),
          ),
        );

        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        addTearDown(() async {
          controller.dispose();
          await dbHelper.close();
          final dbFile = File(await dbHelper.databasePath);
          if (await dbFile.exists()) {
            await dbFile.delete();
          }
        });

        final removed = controller.purgeOperationalData(
          startDate: DateTime(2026, 6, 12, 12, 0),
          endDate: DateTime(2026, 6, 12, 12, 0),
        );

        expect(removed, 2);
        expect(
          controller.operationLogs.any(
            (OperationLogRecord log) => log.id == 'L-START-BOUND',
          ),
          isFalse,
        );
        expect(
          controller.operationLogs.any(
            (OperationLogRecord log) => log.id == 'L-END-BOUND',
          ),
          isFalse,
        );
        expect(
          controller.operationLogs.any(
            (OperationLogRecord log) => log.id == 'L-OUT-BOUND',
          ),
          isTrue,
        );
      },
    );

    test(
      '_formatShortDate via purge usa formato DD/MM/YYYY en detalles',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelper = DatabaseHelper(
          databaseName:
              'test_format_date_${DateTime.now().microsecondsSinceEpoch}.db',
        );
        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        addTearDown(() async {
          controller.dispose();
          await dbHelper.close();
          final dbFile = File(await dbHelper.databasePath);
          if (await dbFile.exists()) {
            await dbFile.delete();
          }
        });

        controller.purgeOperationalData(
          startDate: DateTime(2026, 7, 2, 9, 0),
          endDate: DateTime(2026, 7, 3, 18, 0),
        );

        final purgeLog = controller.operationLogs.firstWhere(
          (OperationLogRecord log) => log.type == 'almacenamiento_purga',
        );
        expect(purgeLog.details, contains('Rango 02/07/2026 - 03/07/2026'));
      },
    );

    test(
      '_removeWhereCount via purge cuenta elementos eliminados correctamente',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelper = DatabaseHelper(
          databaseName:
              'test_remove_count_${DateTime.now().microsecondsSinceEpoch}.db',
        );
        final logRepository = OperationLogRepository(dbHelper: dbHelper);

        await logRepository.insert(
          OperationLogRecord(
            id: 'RW-1',
            type: 'test',
            title: 'remove 1',
            details: 'in range',
            createdAt: DateTime(2026, 8, 10, 1, 0),
          ),
        );
        await logRepository.insert(
          OperationLogRecord(
            id: 'RW-2',
            type: 'test',
            title: 'remove 2',
            details: 'in range',
            createdAt: DateTime(2026, 8, 10, 12, 0),
          ),
        );
        await logRepository.insert(
          OperationLogRecord(
            id: 'RW-3',
            type: 'test',
            title: 'remove 3',
            details: 'in range',
            createdAt: DateTime(2026, 8, 10, 22, 0),
          ),
        );
        await logRepository.insert(
          OperationLogRecord(
            id: 'RW-OUT',
            type: 'test',
            title: 'keep',
            details: 'out of range',
            createdAt: DateTime(2026, 8, 11, 10, 0),
          ),
        );

        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        addTearDown(() async {
          controller.dispose();
          await dbHelper.close();
          final dbFile = File(await dbHelper.databasePath);
          if (await dbFile.exists()) {
            await dbFile.delete();
          }
        });

        final removed = controller.purgeOperationalData(
          startDate: DateTime(2026, 8, 10, 9, 0),
          endDate: DateTime(2026, 8, 10, 18, 0),
        );

        expect(removed, 3);
        expect(
          controller.operationLogs.any(
            (OperationLogRecord log) => log.id == 'RW-1',
          ),
          isFalse,
        );
        expect(
          controller.operationLogs.any(
            (OperationLogRecord log) => log.id == 'RW-2',
          ),
          isFalse,
        );
        expect(
          controller.operationLogs.any(
            (OperationLogRecord log) => log.id == 'RW-3',
          ),
          isFalse,
        );
        expect(
          controller.operationLogs.any(
            (OperationLogRecord log) => log.id == 'RW-OUT',
          ),
          isTrue,
        );
      },
    );

    test(
      '_replaceList via restore reemplaza lista y limpia elementos previos',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelper = DatabaseHelper(
          databaseName:
              'test_replace_list_${DateTime.now().microsecondsSinceEpoch}.db',
        );
        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        controller.addProduct(name: 'Prod A', price: 10);
        controller.addProduct(name: 'Prod B', price: 20);
        final oldIds = controller.products.map((p) => p.id).toList();

        final restoreFile = File(
          '${Directory.systemTemp.path}/ve_restore_list_${DateTime.now().microsecondsSinceEpoch}.json',
        );
        await restoreFile.writeAsString(
          jsonEncode(<String, dynamic>{
            'products': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'P-9001',
                'name': 'Producto Restaurado',
                'price': 77.5,
                'stock': 0,
                'barcode': null,
              },
            ],
            'warehouseStockByProductId': <String, dynamic>{'P-9001': 4},
          }),
        );

        addTearDown(() async {
          controller.dispose();
          await dbHelper.close();
          if (await restoreFile.exists()) {
            await restoreFile.delete();
          }
          final dbFile = File(await dbHelper.databasePath);
          if (await dbFile.exists()) {
            await dbFile.delete();
          }
        });

        final restored = await controller.restoreBackupFromPath(
          restoreFile.path,
        );
        expect(restored, isTrue);
        expect(controller.products.length, 1);
        expect(controller.products.single.id, 'P-9001');
        for (final oldId in oldIds) {
          expect(
            controller.products.any(
              (ProductItem product) => product.id == oldId,
            ),
            isFalse,
          );
        }
      },
    );

    test(
      '_replaceMapInt via restore reemplaza mapa de stock y limpia claves previas',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelper = DatabaseHelper(
          databaseName:
              'test_replace_map_${DateTime.now().microsecondsSinceEpoch}.db',
        );
        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        controller.addProduct(name: 'Viejo', price: 12);
        final oldId = controller.products.single.id;
        final oldSet = controller.setWarehouseStock(
          productId: oldId,
          quantity: 9,
        );
        expect(oldSet, isTrue);

        final restoreFile = File(
          '${Directory.systemTemp.path}/ve_restore_map_${DateTime.now().microsecondsSinceEpoch}.json',
        );
        await restoreFile.writeAsString(
          jsonEncode(<String, dynamic>{
            'products': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'P-9100',
                'name': 'Nuevo',
                'price': 15,
                'stock': 0,
                'barcode': null,
              },
            ],
            'warehouseStockByProductId': <String, dynamic>{'P-9100': 11},
          }),
        );

        addTearDown(() async {
          controller.dispose();
          await dbHelper.close();
          if (await restoreFile.exists()) {
            await restoreFile.delete();
          }
          final dbFile = File(await dbHelper.databasePath);
          if (await dbFile.exists()) {
            await dbFile.delete();
          }
        });

        final restored = await controller.restoreBackupFromPath(
          restoreFile.path,
        );
        expect(restored, isTrue);
        expect(controller.warehouseStockFor(oldId), 0);
        expect(controller.warehouseStockFor('P-9100'), 11);
      },
    );

    test(
      '_asList via restore usa lista vacia cuando el campo no es lista',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelper = DatabaseHelper(
          databaseName:
              'test_as_list_${DateTime.now().microsecondsSinceEpoch}.db',
        );
        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        controller.addProduct(name: 'Producto previo', price: 99);
        expect(controller.products, isNotEmpty);

        final restoreFile = File(
          '${Directory.systemTemp.path}/ve_restore_as_list_${DateTime.now().microsecondsSinceEpoch}.json',
        );
        await restoreFile.writeAsString(
          jsonEncode(<String, dynamic>{
            'products': <String, dynamic>{'id': 'NO-LIST', 'name': 'No lista'},
          }),
        );

        addTearDown(() async {
          controller.dispose();
          await dbHelper.close();
          if (await restoreFile.exists()) {
            await restoreFile.delete();
          }
          final dbFile = File(await dbHelper.databasePath);
          if (await dbFile.exists()) {
            await dbFile.delete();
          }
        });

        final restored = await controller.restoreBackupFromPath(
          restoreFile.path,
        );
        expect(restored, isTrue);
        expect(controller.products, isEmpty);
      },
    );

    test(
      '_asMap via restore retorna mapa vacio para valor no-map en cash',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelper = DatabaseHelper(
          databaseName:
              'test_as_map_${DateTime.now().microsecondsSinceEpoch}.db',
        );
        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        controller.openCash(openingBalance: 250);
        expect(controller.cash.isOpen, isTrue);

        final restoreFile = File(
          '${Directory.systemTemp.path}/ve_restore_as_map_${DateTime.now().microsecondsSinceEpoch}.json',
        );
        await restoreFile.writeAsString(
          jsonEncode(<String, dynamic>{
            'cash': <dynamic>['invalid-cash-map'],
            'moduleNotes': <String, dynamic>{'alpha': 123},
          }),
        );

        addTearDown(() async {
          controller.dispose();
          await dbHelper.close();
          if (await restoreFile.exists()) {
            await restoreFile.delete();
          }
          final dbFile = File(await dbHelper.databasePath);
          if (await dbFile.exists()) {
            await dbFile.delete();
          }
        });

        final restored = await controller.restoreBackupFromPath(
          restoreFile.path,
        );
        expect(restored, isTrue);
        expect(controller.cash.isOpen, isFalse);
        expect(controller.cash.openingBalance, 0);
        expect(controller.cash.currentBalance, 0);
        expect(controller.noteForModule('alpha'), '123');
      },
    );

    test('_asString via restore retorna string o fallback vacio', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final dbHelper = DatabaseHelper(
        databaseName:
            'test_as_string_${DateTime.now().microsecondsSinceEpoch}.db',
      );
      final controller = AppDataController(dbHelper: dbHelper);
      await controller.ready;

      final restoreFile = File(
        '${Directory.systemTemp.path}/ve_restore_as_string_${DateTime.now().microsecondsSinceEpoch}.json',
      );
      await restoreFile.writeAsString(
        jsonEncode(<String, dynamic>{
          'products': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 123,
              'name': 456,
              'price': 10,
              'stock': 0,
              'barcode': null,
            },
          ],
        }),
      );

      addTearDown(() async {
        controller.dispose();
        await dbHelper.close();
        if (await restoreFile.exists()) {
          await restoreFile.delete();
        }
        final dbFile = File(await dbHelper.databasePath);
        if (await dbFile.exists()) {
          await dbFile.delete();
        }
      });

      final restored = await controller.restoreBackupFromPath(restoreFile.path);
      expect(restored, isTrue);
      expect(controller.products.single.id, '');
      expect(controller.products.single.name, '');
      expect(controller.products.single.price, 10);
    });

    test('_asInt via restore convierte int/num/string y usa fallback', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final dbHelper = DatabaseHelper(
        databaseName: 'test_as_int_${DateTime.now().microsecondsSinceEpoch}.db',
      );
      final controller = AppDataController(dbHelper: dbHelper);
      await controller.ready;

      final restoreFile = File(
        '${Directory.systemTemp.path}/ve_restore_as_int_${DateTime.now().microsecondsSinceEpoch}.json',
      );
      await restoreFile.writeAsString(
        jsonEncode(<String, dynamic>{
          'products': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'P-I1',
              'name': 'Int from string',
              'price': 1,
              'stock': '7',
              'barcode': null,
            },
            <String, dynamic>{
              'id': 'P-I2',
              'name': 'Int from num',
              'price': 1,
              'stock': 9.8,
              'barcode': null,
            },
            <String, dynamic>{
              'id': 'P-I3',
              'name': 'Int fallback',
              'price': 1,
              'stock': 'oops',
              'barcode': null,
            },
          ],
        }),
      );

      addTearDown(() async {
        controller.dispose();
        await dbHelper.close();
        if (await restoreFile.exists()) {
          await restoreFile.delete();
        }
        final dbFile = File(await dbHelper.databasePath);
        if (await dbFile.exists()) {
          await dbFile.delete();
        }
      });

      final restored = await controller.restoreBackupFromPath(restoreFile.path);
      expect(restored, isTrue);
      final byId = <String, ProductItem>{
        for (final product in controller.products) product.id: product,
      };
      expect(byId['P-I1']!.stock, 7);
      expect(byId['P-I2']!.stock, 9);
      expect(byId['P-I3']!.stock, 0);
    });

    test(
      '_asDouble via restore convierte double/num/string y usa fallback',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelper = DatabaseHelper(
          databaseName:
              'test_as_double_${DateTime.now().microsecondsSinceEpoch}.db',
        );
        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        final restoreFile = File(
          '${Directory.systemTemp.path}/ve_restore_as_double_${DateTime.now().microsecondsSinceEpoch}.json',
        );
        await restoreFile.writeAsString(
          jsonEncode(<String, dynamic>{
            'products': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'P-D1',
                'name': 'Double from string',
                'price': '19.5',
                'stock': 0,
                'barcode': null,
              },
              <String, dynamic>{
                'id': 'P-D2',
                'name': 'Double from num',
                'price': 7,
                'stock': 0,
                'barcode': null,
              },
              <String, dynamic>{
                'id': 'P-D3',
                'name': 'Double fallback',
                'price': 'nope',
                'stock': 0,
                'barcode': null,
              },
            ],
          }),
        );

        addTearDown(() async {
          controller.dispose();
          await dbHelper.close();
          if (await restoreFile.exists()) {
            await restoreFile.delete();
          }
          final dbFile = File(await dbHelper.databasePath);
          if (await dbFile.exists()) {
            await dbFile.delete();
          }
        });

        final restored = await controller.restoreBackupFromPath(
          restoreFile.path,
        );
        expect(restored, isTrue);
        final byId = <String, ProductItem>{
          for (final product in controller.products) product.id: product,
        };
        expect(byId['P-D1']!.price, closeTo(19.5, 0.0001));
        expect(byId['P-D2']!.price, closeTo(7, 0.0001));
        expect(byId['P-D3']!.price, closeTo(0, 0.0001));
      },
    );

    test(
      '_asBool via restore retorna bool real y fallback para no-bool',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelper = DatabaseHelper(
          databaseName:
              'test_as_bool_${DateTime.now().microsecondsSinceEpoch}.db',
        );
        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        final restoreFile = File(
          '${Directory.systemTemp.path}/ve_restore_as_bool_${DateTime.now().microsecondsSinceEpoch}.json',
        );
        await restoreFile.writeAsString(
          jsonEncode(<String, dynamic>{
            'workers': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'W-B1',
                'username': 'wb1',
                'name': 'Bool true',
                'passwordHash': 'plain',
                'permissions': <String>[],
                'isAdmin': true,
              },
              <String, dynamic>{
                'id': 'W-B2',
                'username': 'wb2',
                'name': 'Bool fallback',
                'passwordHash': 'plain',
                'permissions': <String>[],
                'isAdmin': 'true',
              },
            ],
          }),
        );

        addTearDown(() async {
          controller.dispose();
          await dbHelper.close();
          if (await restoreFile.exists()) {
            await restoreFile.delete();
          }
          final dbFile = File(await dbHelper.databasePath);
          if (await dbFile.exists()) {
            await dbFile.delete();
          }
        });

        final restored = await controller.restoreBackupFromPath(
          restoreFile.path,
        );
        expect(restored, isTrue);
        final byUser = <String, WorkerItem>{
          for (final worker in controller.workers) worker.username: worker,
        };
        expect(byUser['wb1']!.isAdmin, isTrue);
        expect(byUser['wb2']!.isAdmin, isFalse);
      },
    );

    test(
      '_asDateTime via restore parsea fecha valida y usa now si falla',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelper = DatabaseHelper(
          databaseName:
              'test_as_datetime_${DateTime.now().microsecondsSinceEpoch}.db',
        );
        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        final restoreFile = File(
          '${Directory.systemTemp.path}/ve_restore_as_datetime_${DateTime.now().microsecondsSinceEpoch}.json',
        );
        await restoreFile.writeAsString(
          jsonEncode(<String, dynamic>{
            'receipts': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'R-DT1',
                'saleId': 'S-DT1',
                'receiptNumber': 1,
                'customerName': 'Fecha valida',
                'total': 10,
                'createdAt': '2026-01-02T03:04:05.000Z',
              },
              <String, dynamic>{
                'id': 'R-DT2',
                'saleId': 'S-DT2',
                'receiptNumber': 2,
                'customerName': 'Fecha invalida',
                'total': 20,
                'createdAt': 'invalid-date',
              },
            ],
          }),
        );
        final before = DateTime.now();

        addTearDown(() async {
          controller.dispose();
          await dbHelper.close();
          if (await restoreFile.exists()) {
            await restoreFile.delete();
          }
          final dbFile = File(await dbHelper.databasePath);
          if (await dbFile.exists()) {
            await dbFile.delete();
          }
        });

        final restored = await controller.restoreBackupFromPath(
          restoreFile.path,
        );
        final after = DateTime.now();
        expect(restored, isTrue);

        final byId = <String, ReceiptRecord>{
          for (final receipt in controller.receipts) receipt.id: receipt,
        };
        expect(byId['R-DT1']!.createdAt.year, 2026);
        expect(byId['R-DT1']!.createdAt.month, 1);
        expect(byId['R-DT1']!.createdAt.day, 2);

        final fallbackDate = byId['R-DT2']!.createdAt;
        expect(
          fallbackDate.isAfter(before.subtract(const Duration(seconds: 1))),
          isTrue,
        );
        expect(
          fallbackDate.isBefore(after.add(const Duration(seconds: 1))),
          isTrue,
        );
      },
    );

    test('_asStringIntMap via restore convierte mapa a Map<String,int>', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final dbHelper = DatabaseHelper(
        databaseName:
            'test_as_string_int_map_${DateTime.now().microsecondsSinceEpoch}.db',
      );
      final controller = AppDataController(dbHelper: dbHelper);
      await controller.ready;

      final restoreFile = File(
        '${Directory.systemTemp.path}/ve_restore_as_string_int_map_${DateTime.now().microsecondsSinceEpoch}.json',
      );
      await restoreFile.writeAsString(
        jsonEncode(<String, dynamic>{
          'products': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'P-M1',
              'name': 'M1',
              'price': 1,
              'stock': 0,
              'barcode': null,
            },
            <String, dynamic>{
              'id': 'P-M2',
              'name': 'M2',
              'price': 1,
              'stock': 0,
              'barcode': null,
            },
            <String, dynamic>{
              'id': 'P-M3',
              'name': 'M3',
              'price': 1,
              'stock': 0,
              'barcode': null,
            },
          ],
          'warehouseStockByProductId': <String, dynamic>{
            'P-M1': '8',
            'P-M2': 4.9,
            'P-M3': 'oops',
          },
        }),
      );

      addTearDown(() async {
        controller.dispose();
        await dbHelper.close();
        if (await restoreFile.exists()) {
          await restoreFile.delete();
        }
        final dbFile = File(await dbHelper.databasePath);
        if (await dbFile.exists()) {
          await dbFile.delete();
        }
      });

      final restored = await controller.restoreBackupFromPath(restoreFile.path);
      expect(restored, isTrue);
      expect(controller.warehouseStockFor('P-M1'), 8);
      expect(controller.warehouseStockFor('P-M2'), 4);
      expect(controller.warehouseStockFor('P-M3'), 0);
    });

    test(
      '_asStringStringMap via restore convierte mapa a Map<String,String>',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelper = DatabaseHelper(
          databaseName:
              'test_as_string_string_map_${DateTime.now().microsecondsSinceEpoch}.db',
        );
        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        final restoreFile = File(
          '${Directory.systemTemp.path}/ve_restore_as_string_string_map_${DateTime.now().microsecondsSinceEpoch}.json',
        );
        await restoreFile.writeAsString(
          jsonEncode(<String, dynamic>{
            'moduleNotes': <String, dynamic>{'n1': 123, 'n2': true, 'n3': null},
          }),
        );

        addTearDown(() async {
          controller.dispose();
          await dbHelper.close();
          if (await restoreFile.exists()) {
            await restoreFile.delete();
          }
          final dbFile = File(await dbHelper.databasePath);
          if (await dbFile.exists()) {
            await dbFile.delete();
          }
        });

        final restored = await controller.restoreBackupFromPath(
          restoreFile.path,
        );
        expect(restored, isTrue);
        expect(controller.noteForModule('n1'), '123');
        expect(controller.noteForModule('n2'), 'true');
        expect(controller.noteForModule('n3'), '');
      },
    );

    test(
      '_receiptNumberFromSaleId via restore extrae numeros tipo S-1234',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final dbHelper = DatabaseHelper(
          databaseName:
              'test_receipt_from_sale_id_${DateTime.now().microsecondsSinceEpoch}.db',
        );
        final controller = AppDataController(dbHelper: dbHelper);
        await controller.ready;

        final restoreFile = File(
          '${Directory.systemTemp.path}/ve_restore_receipt_from_sale_id_${DateTime.now().microsecondsSinceEpoch}.json',
        );
        await restoreFile.writeAsString(
          jsonEncode(<String, dynamic>{
            'sales': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'S-1234',
                'customerName': 'A',
                'total': 10,
                'paymentMethod': 'cash',
                'cashAmount': 10,
                'transferAmount': 0,
                'lines': <dynamic>[],
                'createdAt': '2026-01-01T00:00:00.000Z',
              },
              <String, dynamic>{
                'id': 'NO_DIGITS',
                'customerName': 'B',
                'total': 20,
                'paymentMethod': 'transfer',
                'cashAmount': 0,
                'transferAmount': 20,
                'lines': <dynamic>[],
                'createdAt': '2026-01-01T00:00:00.000Z',
              },
            ],
          }),
        );

        addTearDown(() async {
          controller.dispose();
          await dbHelper.close();
          if (await restoreFile.exists()) {
            await restoreFile.delete();
          }
          final dbFile = File(await dbHelper.databasePath);
          if (await dbFile.exists()) {
            await dbFile.delete();
          }
        });

        final restored = await controller.restoreBackupFromPath(
          restoreFile.path,
        );
        expect(restored, isTrue);
        final byId = <String, SaleRecord>{
          for (final sale in controller.sales) sale.id: sale,
        };
        expect(byId['S-1234']!.receiptNumber, 1234);
        expect(byId['NO_DIGITS']!.receiptNumber, 0);
      },
    );
  });
}
