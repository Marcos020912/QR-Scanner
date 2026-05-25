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
          'test_app_data_controller_providers_block1_${tag}_${DateTime.now().microsecondsSinceEpoch}.db',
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

  group('AppDataController: Proveedores (bloque 1)', () {
    test('addProvider agrega proveedor con ofertas', () async {
      final controller = await buildController('add_provider');
      controller.addProduct(name: 'Producto A', price: 100);
      controller.addProduct(name: 'Producto B', price: 200);
      final productA = controller.products[0].id;
      final productB = controller.products[1].id;

      controller.addProvider(
        name: 'Proveedor Uno',
        offers: <ProviderProductOffer>[
          ProviderProductOffer(
            productId: productA,
            purchasePrice: 80,
            deliveryPrice: 5,
          ),
          ProviderProductOffer(productId: productB, purchasePrice: 150),
        ],
      );

      expect(controller.providers.length, 1);
      final provider = controller.providers.first;
      expect(provider.id.startsWith('PR-'), isTrue);
      expect(provider.name, 'Proveedor Uno');
      expect(provider.offers.length, 2);
      expect(provider.offers.first.productId, productA);
      expect(provider.offers.first.purchasePrice, 80);
      expect(provider.offers.first.deliveryPrice, 5);
      expect(provider.offers[1].productId, productB);
      expect(provider.offers[1].deliveryPrice, isNull);
    });

    test(
      'updateProvider actualiza nombre/ofertas y retorna false si no existe',
      () async {
        final controller = await buildController('update_provider');
        controller.addProduct(name: 'Producto A', price: 100);
        controller.addProduct(name: 'Producto B', price: 200);
        final productA = controller.products[0].id;
        final productB = controller.products[1].id;

        controller.addProvider(
          name: 'Proveedor Viejo',
          offers: <ProviderProductOffer>[
            ProviderProductOffer(productId: productA, purchasePrice: 90),
          ],
        );
        final providerId = controller.providers.first.id;

        final updated = controller.updateProvider(
          providerId: providerId,
          name: 'Proveedor Nuevo',
          offers: <ProviderProductOffer>[
            ProviderProductOffer(
              productId: productB,
              purchasePrice: 140,
              deliveryPrice: 10,
            ),
          ],
        );
        expect(updated, isTrue);

        final edited = controller.providers.firstWhere(
          (ProviderItem provider) => provider.id == providerId,
        );
        expect(edited.name, 'Proveedor Nuevo');
        expect(edited.offers.length, 1);
        expect(edited.offers.first.productId, productB);
        expect(edited.offers.first.purchasePrice, 140);
        expect(edited.offers.first.deliveryPrice, 10);

        final missing = controller.updateProvider(
          providerId: 'PR-404',
          name: 'No existe',
          offers: <ProviderProductOffer>[],
        );
        expect(missing, isFalse);
      },
    );

    test(
      'deleteProvider elimina proveedor y retorna false si no existe',
      () async {
        final controller = await buildController('delete_provider');
        controller.addProvider(
          name: 'Proveedor 1',
          offers: <ProviderProductOffer>[],
        );
        controller.addProvider(
          name: 'Proveedor 2',
          offers: <ProviderProductOffer>[],
        );
        final providerId = controller.providers.first.id;

        final deleted = controller.deleteProvider(providerId);
        expect(deleted, isTrue);
        expect(
          controller.providers.any(
            (ProviderItem provider) => provider.id == providerId,
          ),
          isFalse,
        );

        final missing = controller.deleteProvider('PR-404');
        expect(missing, isFalse);
      },
    );

    test('providers getter retorna lista inmutable', () async {
      final controller = await buildController('providers_getter');
      controller.addProvider(
        name: 'Proveedor',
        offers: <ProviderProductOffer>[],
      );

      final providers = controller.providers;
      expect(
        () => providers.add(
          ProviderItem(id: 'PR-X', name: 'X', offers: <ProviderProductOffer>[]),
        ),
        throwsUnsupportedError,
      );
    });
  });
}
