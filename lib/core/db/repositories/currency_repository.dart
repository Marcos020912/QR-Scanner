import 'package:sqflite/sqflite.dart';

import '../../../app/home/app_data_controller.dart';
import '../database_helper.dart';

class CurrencyRepository {
  CurrencyRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper();

  final DatabaseHelper _dbHelper;

  Future<List<CurrencyItem>> findAll() async {
    final db = await _dbHelper.database;
    final rows = await db.query('currencies', orderBy: 'code');
    return rows.map(_rowToCurrency).toList();
  }

  Future<CurrencyItem?> findById(String id) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'currencies',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _rowToCurrency(rows.first);
  }

  Future<String?> findBaseCurrencyId() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'currencies',
      columns: <String>['id'],
      where: 'is_base = ?',
      whereArgs: <Object?>[1],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['id'] as String;
  }

  Future<void> insert(CurrencyItem currency, {bool isBase = false}) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert('currencies', <String, Object?>{
      'id': currency.id,
      'name': currency.name,
      'code': currency.code,
      'rate_to_base': currency.rateToBase,
      'is_base': isBase ? 1 : 0,
      'created_at': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> update(CurrencyItem currency, {bool isBase = false}) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'currencies',
      <String, Object?>{
        'name': currency.name,
        'code': currency.code,
        'rate_to_base': currency.rateToBase,
        'is_base': isBase ? 1 : 0,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: <Object?>[currency.id],
    );
  }

  Future<void> delete(String currencyId) async {
    final db = await _dbHelper.database;
    await db.delete('currencies', where: 'id = ?', whereArgs: <Object?>[currencyId]);
  }

  Future<void> setBaseCurrency(String currencyId) async {
    final db = await _dbHelper.database;
    await db.update(
      'currencies',
      <String, Object?>{'is_base': 0},
      where: 'is_base = ?',
      whereArgs: <Object?>[1],
    );
    await db.update(
      'currencies',
      <String, Object?>{'is_base': 1},
      where: 'id = ?',
      whereArgs: <Object?>[currencyId],
    );
  }

  CurrencyItem _rowToCurrency(Map<String, dynamic> row) {
    return CurrencyItem(
      id: row['id'] as String,
      name: row['name'] as String,
      code: row['code'] as String,
      rateToBase: (row['rate_to_base'] as num).toDouble(),
    );
  }
}
