import 'package:sqflite/sqflite.dart';

import '../../../app/home/app_data_controller.dart';
import '../database_helper.dart';

class ProviderRepository {
  ProviderRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper();

  final DatabaseHelper _dbHelper;

  Future<List<ProviderItem>> findAll() async {
    final db = await _dbHelper.database;
    final rows = await db.query('providers', orderBy: 'name');
    final providers = <ProviderItem>[];
    for (final row in rows) {
      final offers = await _findOffers(row['id'] as String);
      providers.add(_rowToProvider(row, offers));
    }
    return providers;
  }

  Future<void> insert(ProviderItem provider) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert('providers', <String, Object?>{
      'id': provider.id,
      'name': provider.name,
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    for (final offer in provider.offers) {
      await _insertOffer(provider.id, offer);
    }
  }

  Future<void> update(ProviderItem provider) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'providers',
      <String, Object?>{'name': provider.name, 'updated_at': now},
      where: 'id = ?',
      whereArgs: <Object?>[provider.id],
    );
    await db.delete(
      'provider_product_offers',
      where: 'provider_id = ?',
      whereArgs: <Object?>[provider.id],
    );
    for (final offer in provider.offers) {
      await _insertOffer(provider.id, offer);
    }
  }

  Future<void> delete(String providerId) async {
    final db = await _dbHelper.database;
    await db.delete('providers', where: 'id = ?', whereArgs: <Object?>[providerId]);
  }

  Future<List<ProviderProductOffer>> _findOffers(String providerId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'provider_product_offers',
      where: 'provider_id = ?',
      whereArgs: <Object?>[providerId],
    );
    return rows.map(_rowToOffer).toList();
  }

  Future<void> _insertOffer(String providerId, ProviderProductOffer offer) async {
    final db = await _dbHelper.database;
    await db.insert('provider_product_offers', <String, Object?>{
      'provider_id': providerId,
      'product_id': offer.productId,
      'purchase_price_minor': _doubleToMinor(offer.purchasePrice),
      'delivery_price_minor': offer.deliveryPrice != null
          ? _doubleToMinor(offer.deliveryPrice!)
          : null,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  ProviderItem _rowToProvider(Map<String, dynamic> row, List<ProviderProductOffer> offers) {
    return ProviderItem(
      id: row['id'] as String,
      name: row['name'] as String,
      offers: offers,
    );
  }

  ProviderProductOffer _rowToOffer(Map<String, dynamic> row) {
    return ProviderProductOffer(
      productId: row['product_id'] as String,
      purchasePrice: _minorToDouble(row['purchase_price_minor'] as int),
      deliveryPrice: row['delivery_price_minor'] != null
          ? _minorToDouble(row['delivery_price_minor'] as int)
          : null,
    );
  }

  int _doubleToMinor(double value) => (value * 100).round();
  double _minorToDouble(int minor) => minor / 100.0;
}
