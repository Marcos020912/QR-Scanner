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
          'test_app_data_controller_customers_block1_${tag}_${DateTime.now().microsecondsSinceEpoch}.db',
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

  group('AppDataController: Clientes (bloque 1)', () {
    test(
      'addCustomer agrega cliente y usa telefono "-" cuando llega vacio',
      () async {
        final controller = await buildController('add_customer');

        controller.addCustomer(name: 'Ana', phone: '');
        controller.addCustomer(name: 'Luis', phone: '5355511111');

        expect(controller.customers.length, 2);

        final first = controller.customers.first;
        final second = controller.customers[1];

        expect(first.id.startsWith('C-'), isTrue);
        expect(first.name, 'Ana');
        expect(first.phone, '-');

        expect(second.id.startsWith('C-'), isTrue);
        expect(second.name, 'Luis');
        expect(second.phone, '5355511111');
      },
    );

    test(
      'updateCustomer actualiza nombre/telefono y retorna false si no existe',
      () async {
        final controller = await buildController('update_customer');
        controller.addCustomer(name: 'Marta', phone: '1111');
        final customerId = controller.customers.first.id;

        final updated = controller.updateCustomer(
          customerId: customerId,
          name: 'Marta Perez',
          phone: '2222',
        );
        expect(updated, isTrue);

        final edited = controller.customers.firstWhere(
          (CustomerItem customer) => customer.id == customerId,
        );
        expect(edited.name, 'Marta Perez');
        expect(edited.phone, '2222');

        final missing = controller.updateCustomer(
          customerId: 'C-404',
          name: 'No existe',
          phone: '0000',
        );
        expect(missing, isFalse);
      },
    );

    test(
      'deleteCustomer elimina cliente y retorna false si no existe',
      () async {
        final controller = await buildController('delete_customer');
        controller.addCustomer(name: 'Pepe', phone: '9999');
        controller.addCustomer(name: 'Yani', phone: '8888');

        final customerId = controller.customers.first.id;

        final deleted = controller.deleteCustomer(customerId);
        expect(deleted, isTrue);
        expect(
          controller.customers.any(
            (CustomerItem customer) => customer.id == customerId,
          ),
          isFalse,
        );

        final missing = controller.deleteCustomer('C-404');
        expect(missing, isFalse);
      },
    );

    test('salesByCustomer filtra ventas por customerId', () async {
      final controller = await buildController('sales_by_customer');
      controller.addCustomer(name: 'Cliente 1', phone: '1111');
      controller.addCustomer(name: 'Cliente 2', phone: '2222');
      final customerOne = controller.customers[0];
      final customerTwo = controller.customers[1];

      controller.addProduct(name: 'Producto A', price: 100);
      final productId = controller.products.first.id;
      controller.setStoreStock(productId: productId, quantity: 20);

      controller.recordSale(
        customerName: customerOne.name,
        customerId: customerOne.id,
        lines: <SaleLineItem>[
          SaleLineItem(
            productId: productId,
            productName: 'Producto A',
            quantity: 2,
            unitPrice: 100,
          ),
        ],
        paymentMethod: PaymentMethod.cash,
      );

      controller.recordSale(
        customerName: customerTwo.name,
        customerId: customerTwo.id,
        lines: <SaleLineItem>[
          SaleLineItem(
            productId: productId,
            productName: 'Producto A',
            quantity: 1,
            unitPrice: 100,
          ),
        ],
        paymentMethod: PaymentMethod.cash,
      );

      final salesForOne = controller.salesByCustomer(customerOne.id);
      expect(salesForOne.length, 1);
      expect(salesForOne.first.customerId, customerOne.id);
      expect(salesForOne.first.customerName, customerOne.name);
    });

    test('totalSpentByCustomer suma totales de ventas del cliente', () async {
      final controller = await buildController('total_spent_by_customer');
      controller.addCustomer(name: 'Cliente A', phone: '3333');
      controller.addCustomer(name: 'Cliente B', phone: '4444');
      final customerA = controller.customers[0];
      final customerB = controller.customers[1];

      controller.addProduct(name: 'Producto B', price: 50);
      final productId = controller.products.first.id;
      controller.setStoreStock(productId: productId, quantity: 50);

      controller.recordSale(
        customerName: customerA.name,
        customerId: customerA.id,
        lines: <SaleLineItem>[
          SaleLineItem(
            productId: productId,
            productName: 'Producto B',
            quantity: 2,
            unitPrice: 50,
          ),
        ],
        paymentMethod: PaymentMethod.cash,
      );

      controller.recordSale(
        customerName: customerA.name,
        customerId: customerA.id,
        lines: <SaleLineItem>[
          SaleLineItem(
            productId: productId,
            productName: 'Producto B',
            quantity: 3,
            unitPrice: 50,
          ),
        ],
        paymentMethod: PaymentMethod.cash,
      );

      controller.recordSale(
        customerName: customerB.name,
        customerId: customerB.id,
        lines: <SaleLineItem>[
          SaleLineItem(
            productId: productId,
            productName: 'Producto B',
            quantity: 1,
            unitPrice: 50,
          ),
        ],
        paymentMethod: PaymentMethod.cash,
      );

      expect(
        controller.totalSpentByCustomer(customerA.id),
        closeTo(250, 0.0001),
      );
      expect(
        controller.totalSpentByCustomer(customerB.id),
        closeTo(50, 0.0001),
      );
      expect(controller.totalSpentByCustomer('C-404'), 0);
    });

    test('customers getter retorna lista inmutable', () async {
      final controller = await buildController('customers_getter');
      controller.addCustomer(name: 'Cliente Inmutable', phone: '7777');

      final customers = controller.customers;
      expect(
        () => customers.add(CustomerItem(id: 'C-X', name: 'X', phone: 'X')),
        throwsUnsupportedError,
      );
    });
  });
}
