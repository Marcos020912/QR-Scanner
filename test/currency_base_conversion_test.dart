import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ventas_express/app/home/app_data_controller.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('cambiar moneda base convierte precios y recalcula tasas', () async {
    final controller = AppDataController();
    await controller.ready;

    controller.addCurrency(
      name: 'Dolar estadounidense',
      code: 'USD',
      rateToBase: 1,
    );
    controller.addCurrency(
      name: 'Peso cubano',
      code: 'CUP',
      rateToBase: 1 / 500,
    );
    controller.addCurrency(name: 'Euro', code: 'EUR', rateToBase: 1.08);
    controller.addProduct(name: 'Arroz 1kg', price: 1);

    final cup = controller.currencies.firstWhere(
      (CurrencyItem currency) => currency.code == 'CUP',
    );
    final changed = controller.setBaseCurrency(cup.id);

    expect(changed, isTrue);
    expect(controller.baseCurrency.code, 'CUP');
    expect(controller.products.first.price, closeTo(500, 0.0001));

    final usd = controller.currencies.firstWhere(
      (CurrencyItem currency) => currency.code == 'USD',
    );
    final updatedCup = controller.currencies.firstWhere(
      (CurrencyItem currency) => currency.code == 'CUP',
    );
    final eur = controller.currencies.firstWhere(
      (CurrencyItem currency) => currency.code == 'EUR',
    );

    expect(updatedCup.rateToBase, closeTo(1, 0.0001));
    expect(usd.rateToBase, closeTo(500, 0.0001));
    expect(eur.rateToBase, closeTo(540, 0.0001));
  });
}
