import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ventas_express/app/home/app_data_controller.dart';
import 'package:ventas_express/core/db/database_helper.dart';
import 'package:ventas_express/core/encryption/data_encryption_service.dart';
import 'package:ventas_express/core/export_import/qsr_export_service.dart';
import 'package:ventas_express/features/auth/domain/entities/auth_user.dart';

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
          'test_data_encryption_auth_qsr_${tag}_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    final controller = AppDataController(dbHelper: dbHelper);
    await controller.ready;
    addTearDown(() async {
      controller.dispose();
      await cleanupDb(dbHelper);
    });
    return controller;
  }

  group('DataEncryptionService', () {
    test(
      'constructor+key caching+encrypt/decrypt+empty+invalid input',
      () async {
        var fingerprintCalls = 0;
        final service = DataEncryptionService(
          fingerprintProvider: () async {
            fingerprintCalls += 1;
            return 'fp-123';
          },
        );

        final encrypted = await service.encrypt('hola mundo');
        expect(encrypted, isNot('hola mundo'));
        final decrypted = await service.decrypt(encrypted);
        expect(decrypted, 'hola mundo');
        expect(fingerprintCalls, 1);

        final encrypted2 = await service.encrypt('otro texto');
        expect(await service.decrypt(encrypted2), 'otro texto');
        expect(fingerprintCalls, 1, reason: 'Debe reutilizar clave cacheada');

        expect(await service.encrypt(''), '');
        expect(await service.decrypt(''), '');
        expect(
          () => service.decrypt('%%%base64-invalido%%%'),
          throwsA(isA<FormatException>()),
        );
      },
    );

    test('constructor con encryptionKey fija funciona', () async {
      final service = DataEncryptionService(
        encryptionKey: Uint8List.fromList(List<int>.filled(32, 3)),
      );
      final encrypted = await service.encrypt('texto fijo');
      expect(await service.decrypt(encrypted), 'texto fijo');
    });
  });

  group('AuthUser', () {
    test('hasPermission: admin todo, trabajador solo asignados', () {
      const admin = AuthUser(
        userId: 'A1',
        username: 'admin',
        displayName: 'Admin',
        isAdmin: true,
        permissions: <String>[],
      );
      const worker = AuthUser(
        userId: 'W1',
        username: 'worker',
        displayName: 'Worker',
        isAdmin: false,
        permissions: <String>['ops.pos'],
      );

      expect(admin.hasPermission('cualquier.cosa'), isTrue);
      expect(worker.hasPermission('ops.pos'), isTrue);
      expect(worker.hasPermission('admin.usuarios'), isFalse);
    });

    test('role retorna admin o trabajador', () {
      const admin = AuthUser(
        userId: 'A1',
        username: 'admin',
        displayName: 'Admin',
        isAdmin: true,
        permissions: <String>[],
      );
      const worker = AuthUser(
        userId: 'W1',
        username: 'worker',
        displayName: 'Worker',
        isAdmin: false,
        permissions: <String>[],
      );
      expect(admin.role, 'admin');
      expect(worker.role, 'trabajador');
    });
  });

  group('QsrExportService', () {
    test(
      'export genera qsr_v1 con secciones y mapeos requeridos + fecha',
      () async {
        final controller = await buildController('qsr_export');

        controller.addCurrency(name: 'Dolar', code: 'USD', rateToBase: 1);
        final usdId = controller.currencies.first.id;
        controller.addProduct(name: 'Prod', price: 20, barcode: 'P20');
        final productId = controller.products.first.id;
        controller.setStoreStock(productId: productId, quantity: 10);
        controller.setWarehouseStock(productId: productId, quantity: 5);

        controller.addCustomer(name: 'Cliente 1', phone: '555');
        controller.addProvider(
          name: 'Prov 1',
          offers: <ProviderProductOffer>[
            ProviderProductOffer(
              productId: productId,
              purchasePrice: 8,
              deliveryPrice: 10,
            ),
          ],
        );
        final providerId = controller.providers.first.id;

        controller.openCash(openingBalance: 50);
        controller.recordSale(
          customerName: controller.customers.first.name,
          customerId: controller.customers.first.id,
          lines: <SaleLineItem>[
            SaleLineItem(
              productId: productId,
              productName: 'Prod',
              quantity: 2,
              unitPrice: 20,
            ),
          ],
          paymentMethod: PaymentMethod.cash,
        );
        controller.recordPurchase(
          providerId: providerId,
          currencyId: usdId,
          quantitiesByProductId: <String, int>{productId: 3},
        );
        controller.recordCurrencyExchange(
          fromCurrencyId: usdId,
          toCurrencyId: usdId,
          fromAmount: 5,
          affectsCashBalance: false,
        );
        controller.closeCash(
          realClosingBalance: controller.cash.currentBalance,
          realStoreStockByProductId: <String, int>{},
          realWarehouseStockByProductId: <String, int>{},
        );

        final service = QsrExportService(
          controller: controller,
          storeName: 'Mi Tienda',
        );
        final path = await service.export(
          startDate: DateTime.now().subtract(const Duration(days: 1)),
          endDate: DateTime.now().add(const Duration(days: 1)),
          directoryPath: Directory.systemTemp.path,
        );
        final file = File(path);
        expect(await file.exists(), isTrue);
        expect(path.endsWith('.qsr'), isTrue);

        final payload =
            jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        expect(payload['format'], 'qsr_v1');
        expect(payload['sales'], isA<List<dynamic>>());
        expect(payload['receipts'], isA<List<dynamic>>());
        expect(payload['cash_sessions'], isA<List<dynamic>>());
        expect(payload['currency_exchanges'], isA<List<dynamic>>());
        expect(payload['inventory'], isA<List<dynamic>>());
        expect(payload['customers'], isA<List<dynamic>>());
        expect(payload['providers'], isA<List<dynamic>>());
        expect(payload['purchases'], isA<List<dynamic>>());

        final sales = payload['sales'] as List<dynamic>;
        final sale = sales.first as Map<String, dynamic>;
        expect(sale['customer_id'], isNotNull);
        final receipts = payload['receipts'] as List<dynamic>;
        expect(
          (receipts.first as Map<String, dynamic>)['receipt_number'],
          isA<int>(),
        );
        final sessions = payload['cash_sessions'] as List<dynamic>;
        if (sessions.isNotEmpty) {
          expect(
            (sessions.first as Map<String, dynamic>)['movements'],
            isA<List<dynamic>>(),
          );
        }
        final exchanges = payload['currency_exchanges'] as List<dynamic>;
        if (exchanges.isNotEmpty) {
          expect(
            (exchanges.first as Map<String, dynamic>)['affects_cash_balance'],
            isA<bool>(),
          );
        }
        final providers = payload['providers'] as List<dynamic>;
        expect(
          (providers.first as Map<String, dynamic>)['offers'],
          isA<List<dynamic>>(),
        );
        final purchases = payload['purchases'] as List<dynamic>;
        expect(
          (purchases.first as Map<String, dynamic>)['items'],
          isA<List<dynamic>>(),
        );

        final name = path.split('/').last;
        expect(RegExp(r'\d{8}_\d{8}\.qsr$').hasMatch(name), isTrue);

        await file.delete();
      },
    );

    test('export filtra por periodo', () async {
      final controller = await buildController('qsr_range');
      controller.addProduct(name: 'P', price: 10);
      final p = controller.products.first.id;
      controller.setStoreStock(productId: p, quantity: 10);
      controller.recordSale(
        customerName: 'C',
        lines: <SaleLineItem>[
          SaleLineItem(
            productId: p,
            productName: 'P',
            quantity: 1,
            unitPrice: 10,
          ),
        ],
      );

      final service = QsrExportService(controller: controller);
      final path = await service.export(
        startDate: DateTime.now().add(const Duration(days: 2)),
        endDate: DateTime.now().add(const Duration(days: 3)),
        directoryPath: Directory.systemTemp.path,
      );
      final payload =
          jsonDecode(await File(path).readAsString()) as Map<String, dynamic>;
      expect((payload['sales'] as List<dynamic>), isEmpty);
      await File(path).delete();
    });
  });
}
