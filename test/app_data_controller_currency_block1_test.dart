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

  Future<AppDataController> buildController(String tag) async {
    final dbHelper = DatabaseHelper(
      databaseName:
          'test_app_data_controller_currency_block1_${tag}_${DateTime.now().microsecondsSinceEpoch}.db',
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

  group('AppDataController: Monedas y conversion (bloque 1)', () {
    test(
      'addCurrency agrega base inicial, agrega segunda y rechaza duplicados/tasa invalida/nombre vacio',
      () async {
        final controller = await buildController('add_currency');

        final addedBase = controller.addCurrency(
          name: '  Dolar estadounidense  ',
          code: ' usd ',
          rateToBase: 999,
        );
        expect(addedBase, isTrue);
        expect(controller.currencies.length, 1);
        expect(controller.baseCurrency.name, 'Dolar estadounidense');
        expect(controller.baseCurrency.code, 'USD');
        expect(controller.baseCurrency.rateToBase, 1);

        final addedSecond = controller.addCurrency(
          name: 'Peso cubano',
          code: ' cup ',
          rateToBase: 1 / 500,
        );
        expect(addedSecond, isTrue);
        expect(controller.currencies.length, 2);

        final cup = controller.currencies.firstWhere(
          (CurrencyItem currency) => currency.code == 'CUP',
        );
        expect(cup.rateToBase, closeTo(1 / 500, 0.000000001));

        expect(
          controller.addCurrency(
            name: 'Duplicada USD',
            code: 'USD',
            rateToBase: 1.1,
          ),
          isFalse,
        );
        expect(
          controller.addCurrency(
            name: 'Tasa invalida',
            code: 'EUR',
            rateToBase: 0,
          ),
          isFalse,
        );
        expect(
          controller.addCurrency(name: '   ', code: 'MXN', rateToBase: 20),
          isFalse,
        );

        expect(controller.currencies.length, 2);
      },
    );

    test(
      'updateCurrency actualiza campos y retorna false si no existe',
      () async {
        final controller = await buildController('update_currency');
        controller.addCurrency(name: 'Dolar', code: 'USD', rateToBase: 1);
        controller.addCurrency(name: 'Euro', code: 'EUR', rateToBase: 1.08);

        final eurId = controller.currencies
            .firstWhere((CurrencyItem currency) => currency.code == 'EUR')
            .id;

        final updated = controller.updateCurrency(
          currencyId: eurId,
          name: '  Euro comercial ',
          code: ' eur ',
          rateToBase: 1.12,
        );
        expect(updated, isTrue);

        final eur = controller.currencies.firstWhere(
          (CurrencyItem currency) => currency.id == eurId,
        );
        expect(eur.name, 'Euro comercial');
        expect(eur.code, 'EUR');
        expect(eur.rateToBase, closeTo(1.12, 0.000000001));

        final usdId = controller.baseCurrency.id;
        final updatedBase = controller.updateCurrency(
          currencyId: usdId,
          name: 'USD base',
          code: 'usd',
          rateToBase: 345,
        );
        expect(updatedBase, isTrue);
        final usd = controller.currencies.firstWhere(
          (CurrencyItem currency) => currency.id == usdId,
        );
        expect(usd.rateToBase, 1);

        final notFound = controller.updateCurrency(
          currencyId: 'CUR-404',
          name: 'Inexistente',
          code: 'ZZZ',
          rateToBase: 1,
        );
        expect(notFound, isFalse);
      },
    );

    test(
      'deleteCurrency elimina moneda y retorna false si no existe',
      () async {
        final controller = await buildController('delete_currency');
        controller.addCurrency(name: 'Dolar', code: 'USD', rateToBase: 1);
        controller.addCurrency(name: 'Euro', code: 'EUR', rateToBase: 1.1);

        final eurId = controller.currencies
            .firstWhere((CurrencyItem currency) => currency.code == 'EUR')
            .id;

        expect(controller.deleteCurrency(eurId), isTrue);
        expect(controller.currencies.length, 1);
        expect(
          controller.currencies.any(
            (CurrencyItem currency) => currency.id == eurId,
          ),
          isFalse,
        );

        expect(controller.deleteCurrency('CUR-404'), isFalse);
      },
    );

    test(
      'setBaseCurrency establece nueva base, recalcula tasas y retorna false si no existe',
      () async {
        final controller = await buildController('set_base_currency');
        controller.addCurrency(name: 'Dolar', code: 'USD', rateToBase: 1);
        controller.addCurrency(
          name: 'Peso cubano',
          code: 'CUP',
          rateToBase: 1 / 500,
        );
        controller.addCurrency(name: 'Euro', code: 'EUR', rateToBase: 1.1);

        final cupId = controller.currencies
            .firstWhere((CurrencyItem currency) => currency.code == 'CUP')
            .id;

        final changed = controller.setBaseCurrency(cupId);
        expect(changed, isTrue);
        expect(controller.baseCurrency.id, cupId);

        final cup = controller.currencies.firstWhere(
          (CurrencyItem currency) => currency.code == 'CUP',
        );
        final usd = controller.currencies.firstWhere(
          (CurrencyItem currency) => currency.code == 'USD',
        );
        final eur = controller.currencies.firstWhere(
          (CurrencyItem currency) => currency.code == 'EUR',
        );

        expect(cup.rateToBase, 1);
        expect(usd.rateToBase, closeTo(500, 0.000000001));
        expect(eur.rateToBase, closeTo(550, 0.000000001));

        expect(controller.setBaseCurrency('CUR-404'), isFalse);
      },
    );

    test(
      'convertCurrency convierte via base y retorna 0 si moneda no existe o tasa <= 0',
      () async {
        final controller = await buildController('convert_currency');
        controller.addCurrency(name: 'Dolar', code: 'USD', rateToBase: 1);
        controller.addCurrency(
          name: 'Peso cubano',
          code: 'CUP',
          rateToBase: 1 / 500,
        );

        final usdId = controller.currencies
            .firstWhere((CurrencyItem currency) => currency.code == 'USD')
            .id;
        final cupId = controller.currencies
            .firstWhere((CurrencyItem currency) => currency.code == 'CUP')
            .id;

        final usdToCup = controller.convertCurrency(
          amount: 10,
          fromCurrencyId: usdId,
          toCurrencyId: cupId,
        );
        expect(usdToCup, closeTo(5000, 0.000000001));

        final cupToUsd = controller.convertCurrency(
          amount: 1000,
          fromCurrencyId: cupId,
          toCurrencyId: usdId,
        );
        expect(cupToUsd, closeTo(2, 0.000000001));

        expect(
          controller.convertCurrency(
            amount: 10,
            fromCurrencyId: 'CUR-UNKNOWN',
            toCurrencyId: cupId,
          ),
          0,
        );

        final restoreFile = File(
          '${Directory.systemTemp.path}/ve_restore_currency_zero_rate_${DateTime.now().microsecondsSinceEpoch}.json',
        );
        await restoreFile.writeAsString(
          jsonEncode(<String, dynamic>{
            'currencies': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'CUR-USD',
                'name': 'Dolar',
                'code': 'USD',
                'rateToBase': 1,
              },
              <String, dynamic>{
                'id': 'CUR-INV',
                'name': 'Invalida',
                'code': 'INV',
                'rateToBase': 0,
              },
            ],
            'baseCurrencyId': 'CUR-USD',
          }),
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

        final invalidRateResult = controller.convertCurrency(
          amount: 5,
          fromCurrencyId: 'CUR-USD',
          toCurrencyId: 'CUR-INV',
        );
        expect(invalidRateResult, 0);
      },
    );

    test(
      'convertBaseToCurrency convierte base a moneda y retorna amount si moneda no existe o tasa <= 0',
      () async {
        final controller = await buildController('convert_base_to_currency');
        controller.addCurrency(name: 'Dolar', code: 'USD', rateToBase: 1);
        controller.addCurrency(
          name: 'Peso cubano',
          code: 'CUP',
          rateToBase: 1 / 500,
        );

        final cupId = controller.currencies
            .firstWhere((CurrencyItem currency) => currency.code == 'CUP')
            .id;

        final converted = controller.convertBaseToCurrency(
          amount: 1,
          currencyId: cupId,
        );
        expect(converted, closeTo(500, 0.000000001));

        expect(
          controller.convertBaseToCurrency(amount: 123.45, currencyId: 'NOPE'),
          123.45,
        );

        final restoreFile = File(
          '${Directory.systemTemp.path}/ve_restore_convert_base_invalid_rate_${DateTime.now().microsecondsSinceEpoch}.json',
        );
        await restoreFile.writeAsString(
          jsonEncode(<String, dynamic>{
            'currencies': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'CUR-USD',
                'name': 'Dolar',
                'code': 'USD',
                'rateToBase': 1,
              },
              <String, dynamic>{
                'id': 'CUR-BAD',
                'name': 'Mala tasa',
                'code': 'BAD',
                'rateToBase': 0,
              },
            ],
            'baseCurrencyId': 'CUR-USD',
          }),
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
        expect(
          controller.convertBaseToCurrency(amount: 10, currencyId: 'CUR-BAD'),
          10,
        );
      },
    );

    test(
      '_ensureValidCurrencies via restore corrige base faltante, fija tasa base=1 e invierte CUP cuando base es USD',
      () async {
        final controller = await buildController('ensure_valid_currencies');

        final restoreFile = File(
          '${Directory.systemTemp.path}/ve_restore_ensure_valid_currencies_${DateTime.now().microsecondsSinceEpoch}.json',
        );
        await restoreFile.writeAsString(
          jsonEncode(<String, dynamic>{
            'currencies': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'CUR-USD',
                'name': 'Dolar',
                'code': 'USD',
                'rateToBase': 5,
              },
              <String, dynamic>{
                'id': 'CUR-CUP',
                'name': 'Peso cubano',
                'code': 'CUP',
                'rateToBase': 500,
              },
            ],
            'baseCurrencyId': 'CUR-MISSING',
          }),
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
        expect(controller.baseCurrency.id, 'CUR-USD');

        final usd = controller.currencies.firstWhere(
          (CurrencyItem currency) => currency.id == 'CUR-USD',
        );
        final cup = controller.currencies.firstWhere(
          (CurrencyItem currency) => currency.id == 'CUR-CUP',
        );

        expect(usd.rateToBase, 1);
        expect(cup.rateToBase, closeTo(1 / 500, 0.000000001));
      },
    );

    test(
      '_currencyCodeExists via updateCurrency detecta duplicado e ignora el mismo id (exceptId)',
      () async {
        final controller = await buildController('currency_code_exists');
        controller.addCurrency(name: 'Dolar', code: 'USD', rateToBase: 1);
        controller.addCurrency(name: 'Euro', code: 'EUR', rateToBase: 1.08);

        final eurId = controller.currencies
            .firstWhere((CurrencyItem currency) => currency.code == 'EUR')
            .id;

        final keepSameCode = controller.updateCurrency(
          currencyId: eurId,
          name: 'Euro actualizado',
          code: 'EUR',
          rateToBase: 1.1,
        );
        expect(keepSameCode, isTrue);

        final duplicateCode = controller.updateCurrency(
          currencyId: eurId,
          name: 'Euro duplicado',
          code: 'USD',
          rateToBase: 1.1,
        );
        expect(duplicateCode, isFalse);
      },
    );

    test(
      'recordCurrencyExchange registra cambios, valida entradas y afecta caja solo cuando corresponde',
      () async {
        final controller = await buildController('record_currency_exchange');
        controller.addCurrency(name: 'Dolar', code: 'USD', rateToBase: 1);
        controller.addCurrency(
          name: 'Peso cubano',
          code: 'CUP',
          rateToBase: 1 / 500,
        );

        final usdId = controller.currencies
            .firstWhere((CurrencyItem currency) => currency.code == 'USD')
            .id;
        final cupId = controller.currencies
            .firstWhere((CurrencyItem currency) => currency.code == 'CUP')
            .id;

        expect(
          controller.recordCurrencyExchange(
            fromCurrencyId: usdId,
            toCurrencyId: usdId,
            fromAmount: 10,
          ),
          isNull,
        );
        expect(
          controller.recordCurrencyExchange(
            fromCurrencyId: usdId,
            toCurrencyId: cupId,
            fromAmount: 0,
          ),
          isNull,
        );
        expect(
          controller.recordCurrencyExchange(
            fromCurrencyId: 'CUR-404',
            toCurrencyId: cupId,
            fromAmount: 1,
          ),
          isNull,
        );

        controller.openCash(openingBalance: 1000);
        expect(controller.cash.currentBalance, 1000);

        final withCashImpact = controller.recordCurrencyExchange(
          fromCurrencyId: usdId,
          toCurrencyId: cupId,
          fromAmount: 2,
          affectsCashBalance: true,
        );
        expect(withCashImpact, isNotNull);
        expect(withCashImpact!.toAmount, closeTo(1000, 0.000000001));
        expect(controller.cash.currentBalance, closeTo(998, 0.000000001));
        expect(controller.cash.movements.length, 1);
        expect(controller.cash.movements.first.isIncome, isFalse);

        final withoutCashImpact = controller.recordCurrencyExchange(
          fromCurrencyId: cupId,
          toCurrencyId: usdId,
          fromAmount: 500,
          affectsCashBalance: false,
        );
        expect(withoutCashImpact, isNotNull);
        expect(withoutCashImpact!.toAmount, closeTo(1, 0.000000001));
        expect(controller.cash.currentBalance, closeTo(998, 0.000000001));
        expect(controller.cash.movements.length, 1);
      },
    );

    test(
      'baseCurrency getter retorna fallback si no hay monedas y la base real cuando existe',
      () async {
        final controller = await buildController('base_currency_getter');

        expect(controller.baseCurrency.id, '');
        expect(controller.baseCurrency.name, 'Sin moneda base');
        expect(controller.baseCurrency.code, '---');
        expect(controller.baseCurrency.rateToBase, 1);

        controller.addCurrency(name: 'Dolar', code: 'USD', rateToBase: 1);
        controller.addCurrency(
          name: 'Peso cubano',
          code: 'CUP',
          rateToBase: 1 / 500,
        );

        expect(controller.baseCurrency.code, 'USD');
      },
    );

    test(
      'baseCurrencyOrNull getter retorna null sin monedas y retorna base cuando existe',
      () async {
        final controller = await buildController('base_currency_or_null');

        expect(controller.baseCurrencyOrNull, isNull);

        controller.addCurrency(name: 'Dolar', code: 'USD', rateToBase: 1);
        final base = controller.baseCurrencyOrNull;
        expect(base, isNotNull);
        expect(base!.code, 'USD');
      },
    );

    test('currencies getter retorna lista inmutable', () async {
      final controller = await buildController('currencies_getter');
      controller.addCurrency(name: 'Dolar', code: 'USD', rateToBase: 1);

      final currencies = controller.currencies;
      expect(
        () => currencies.add(
          CurrencyItem(id: 'CUR-X', name: 'X', code: 'X', rateToBase: 1),
        ),
        throwsUnsupportedError,
      );
    });

    test('currencyExchanges getter retorna lista inmutable', () async {
      final controller = await buildController('currency_exchanges_getter');
      controller.addCurrency(name: 'Dolar', code: 'USD', rateToBase: 1);
      controller.addCurrency(
        name: 'Peso cubano',
        code: 'CUP',
        rateToBase: 1 / 500,
      );

      final usdId = controller.currencies
          .firstWhere((CurrencyItem currency) => currency.code == 'USD')
          .id;
      final cupId = controller.currencies
          .firstWhere((CurrencyItem currency) => currency.code == 'CUP')
          .id;
      controller.recordCurrencyExchange(
        fromCurrencyId: usdId,
        toCurrencyId: cupId,
        fromAmount: 1,
      );

      final exchanges = controller.currencyExchanges;
      expect(
        () => exchanges.add(
          CurrencyExchangeRecord(
            id: 'FX-X',
            fromCurrencyId: usdId,
            fromCurrencyCode: 'USD',
            toCurrencyCode: 'CUP',
            fromAmount: 1,
            toAmount: 500,
            createdAt: DateTime.now(),
          ),
        ),
        throwsUnsupportedError,
      );
    });
  });
}
