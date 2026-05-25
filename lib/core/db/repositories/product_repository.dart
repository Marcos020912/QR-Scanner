import 'package:sqflite/sqflite.dart';

import '../../../app/home/app_data_controller.dart';
import '../database_helper.dart';

class ProductRepository {
  ProductRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper();

  final DatabaseHelper _dbHelper;

  Future<List<ProductItem>> findAll() async {
    final db = await _dbHelper.database;
    final rows = await db.query('products', orderBy: 'name');
    final products = <ProductItem>[];
    for (final row in rows) {
      final stock = await _getStoreStock(row['id'] as String);
      products.add(_rowToProduct(row, stock));
    }
    return products;
  }

  Future<ProductItem?> findById(String id) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'products',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final stock = await _getStoreStock(rows.first['id'] as String);
    return _rowToProduct(rows.first, stock);
  }

  Future<void> insert(ProductItem product) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert('products', <String, Object?>{
      'id': product.id,
      'name': product.name,
      'sale_price_minor': _doubleToMinor(product.price),
      'barcode': product.barcode,
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    if (product.stock > 0) {
      await _setStoreStock(product.id, product.stock);
    }
  }

  Future<void> update(ProductItem product) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'products',
      <String, Object?>{
        'name': product.name,
        'sale_price_minor': _doubleToMinor(product.price),
        'barcode': product.barcode,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: <Object?>[product.id],
    );
    await _setStoreStock(product.id, product.stock);
  }

  Future<void> delete(String productId) async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      await txn.delete(
        'inventory_balances',
        where: 'product_id = ?',
        whereArgs: <Object?>[productId],
      );
      await txn.delete(
        'provider_product_offers',
        where: 'product_id = ?',
        whereArgs: <Object?>[productId],
      );
      await txn.delete(
        'purchase_items',
        where: 'product_id = ?',
        whereArgs: <Object?>[productId],
      );
      await txn.delete(
        'sale_items',
        where: 'product_id = ?',
        whereArgs: <Object?>[productId],
      );
      await txn.delete(
        'inventory_movements',
        where: 'product_id = ?',
        whereArgs: <Object?>[productId],
      );
      await txn.delete(
        'products',
        where: 'id = ?',
        whereArgs: <Object?>[productId],
      );
    });
  }

  Future<int> getStoreStock(String productId) async {
    return _getStoreStock(productId);
  }

  Future<void> setStoreStock(String productId, int quantity) async {
    await _setStoreStock(productId, quantity);
  }

  Future<int> getWarehouseStock(String productId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'inventory_balances',
      columns: <String>['quantity'],
      where: 'product_id = ? AND location_id = ?',
      whereArgs: <Object?>[productId, 'warehouse'],
      limit: 1,
    );
    if (rows.isEmpty) return 0;
    return rows.first['quantity'] as int;
  }

  Future<void> setWarehouseStock(String productId, int quantity) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert('inventory_balances', <String, Object?>{
      'product_id': productId,
      'location_id': 'warehouse',
      'quantity': quantity,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> _getStoreStock(String productId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'inventory_balances',
      columns: <String>['quantity'],
      where: 'product_id = ? AND location_id = ?',
      whereArgs: <Object?>[productId, 'store'],
      limit: 1,
    );
    if (rows.isEmpty) return 0;
    return rows.first['quantity'] as int;
  }

  Future<void> _setStoreStock(String productId, int quantity) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert('inventory_balances', <String, Object?>{
      'product_id': productId,
      'location_id': 'store',
      'quantity': quantity,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  ProductItem _rowToProduct(Map<String, dynamic> row, int stock) {
    return ProductItem(
      id: row['id'] as String,
      name: row['name'] as String,
      price: _minorToDouble(row['sale_price_minor'] as int),
      stock: stock,
      barcode: row['barcode'] as String?,
    );
  }

  int _doubleToMinor(double value) => (value * 100).round();
  double _minorToDouble(int minor) => minor / 100.0;
}
