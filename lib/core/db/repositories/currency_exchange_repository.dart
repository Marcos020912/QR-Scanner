import 'package:sqflite/sqflite.dart';

import '../../../app/home/app_data_controller.dart';
import '../database_helper.dart';

class CurrencyExchangeRepository {
  CurrencyExchangeRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper();

  final DatabaseHelper _dbHelper;

  Future<List<CurrencyExchangeRecord>> findAll() async {
    final db = await _dbHelper.database;
    final rows = await db.query('currency_exchanges', orderBy: 'created_at DESC');
    return rows.map(_rowToRecord).toList();
  }

  Future<void> insert(CurrencyExchangeRecord record) async {
    final db = await _dbHelper.database;
    await db.insert('currency_exchanges', <String, Object?>{
      'id': record.id,
      'from_currency_id': record.fromCurrencyId,
      'to_currency_id': record.toCurrencyCode,
      'from_amount_minor': _doubleToMinor(record.fromAmount),
      'to_amount_minor': _doubleToMinor(record.toAmount),
      'rate_snapshot': record.toAmount > 0
          ? record.fromAmount / record.toAmount
          : 1.0,
      'affects_cash': record.affectsCashBalance ? 1 : 0,
      'created_at': record.createdAt.toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  CurrencyExchangeRecord _rowToRecord(Map<String, dynamic> row) {
    return CurrencyExchangeRecord(
      id: row['id'] as String,
      fromCurrencyId: row['from_currency_id'] as String? ?? row['from_currency_id'] as String? ?? '',
      fromCurrencyCode: row['from_currency_id'] as String,
      toCurrencyCode: row['to_currency_id'] as String,
      fromAmount: _minorToDouble(row['from_amount_minor'] as int),
      toAmount: _minorToDouble(row['to_amount_minor'] as int),
      createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
      affectsCashBalance: (row['affects_cash'] as int?) == 1,
    );
  }

  int _doubleToMinor(double value) => (value * 100).round();
  double _minorToDouble(int minor) => minor / 100.0;
}
