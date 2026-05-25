import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../../app/home/app_data_controller.dart';
import '../database_helper.dart';

class CashRepository {
  CashRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper();

  final DatabaseHelper _dbHelper;

  Future<CashSession?> findActiveSession() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'cash_sessions',
      where: 'status = ?',
      whereArgs: <Object?>['open'],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final movements = await _findMovements(rows.first['id'] as String);
    return _rowToCashSession(rows.first, movements);
  }

  Future<void> openSession({
    required String sessionId,
    required double openingBalance,
    String? openedByUserId,
    String? openingStockJson,
  }) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toUtc().toIso8601String();
    final balanceMinor = _doubleToMinor(openingBalance);
    await db.insert('cash_sessions', <String, Object?>{
      'id': sessionId,
      'opened_at': now,
      'opening_balance_minor': balanceMinor,
      'theoretical_cash_minor': balanceMinor,
      'status': 'open',
      'opened_by_user_id': openedByUserId,
      'opening_stock_json': openingStockJson,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> closeSession({
    required String sessionId,
    required double realClosingBalance,
    required double cashDifference,
    String? theoreticalStockJson,
    String? realStockJson,
    String? stockDifferenceJson,
    String? closedByUserId,
  }) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'cash_sessions',
      <String, Object?>{
        'closed_at': now,
        'real_cash_minor': _doubleToMinor(realClosingBalance),
        'cash_difference_minor': _doubleToMinor(cashDifference),
        'theoretical_stock_json': theoreticalStockJson,
        'real_stock_json': realStockJson,
        'stock_difference_json': stockDifferenceJson,
        'status': 'closed',
        'closed_by_user_id': closedByUserId,
      },
      where: 'id = ?',
      whereArgs: <Object?>[sessionId],
    );
  }

  Future<void> addMovement({
    required String sessionId,
    required String movementId,
    required double amount,
    required String reason,
    required bool isIncome,
    String? createdById,
  }) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert('cash_movements', <String, Object?>{
      'id': movementId,
      'cash_session_id': sessionId,
      'amount_minor': _doubleToMinor(amount),
      'direction': isIncome ? 'income' : 'expense',
      'reason': reason,
      'created_at': now,
      'created_by_user_id': createdById,
    });
    await db.rawUpdate(
      'UPDATE cash_sessions SET theoretical_cash_minor = theoretical_cash_minor + ? WHERE id = ?',
      <Object?>[_doubleToMinor(isIncome ? amount : -amount), sessionId],
    );
  }

  Future<List<CashMovement>> _findMovements(String sessionId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'cash_movements',
      where: 'cash_session_id = ?',
      whereArgs: <Object?>[sessionId],
      orderBy: 'created_at',
    );
    return rows.map(_rowToMovement).toList();
  }

  CashSession _rowToCashSession(
    Map<String, dynamic> row,
    List<CashMovement> movements,
  ) {
    final stockDiffJson = row['stock_difference_json'] as String?;
    List<StockCountDifference> stockDifferences = const [];
    if (stockDiffJson != null && stockDiffJson.isNotEmpty) {
      try {
        final list = jsonDecode(stockDiffJson) as List;
        stockDifferences = list
            .map(
              (e) => StockCountDifference.fromJson(e as Map<String, dynamic>),
            )
            .toList();
      } catch (_) {}
    }

    final openingStockJson = row['opening_stock_json'] as String?;
    List<StockSnapshot> openingStockSnapshots = const [];
    if (openingStockJson != null && openingStockJson.isNotEmpty) {
      try {
        final list = jsonDecode(openingStockJson) as List;
        openingStockSnapshots = list
            .map(
              (e) => StockSnapshot.fromJson(e as Map<String, dynamic>),
            )
            .toList();
      } catch (_) {}
    }

    return CashSession(
      isOpen: (row['status'] as String) == 'open',
      openingBalance: _minorToDouble(row['opening_balance_minor'] as int),
      currentBalance: _minorToDouble(row['theoretical_cash_minor'] as int),
      sessionId: row['id'] as String,
      movements: movements,
      openedAt: row['opened_at'] != null
          ? DateTime.parse(row['opened_at'] as String).toLocal()
          : null,
      closedAt: row['closed_at'] != null
          ? DateTime.parse(row['closed_at'] as String).toLocal()
          : null,
      realClosingBalance: row['real_cash_minor'] != null
          ? _minorToDouble(row['real_cash_minor'] as int)
          : null,
      cashDifference: row['cash_difference_minor'] != null
          ? _minorToDouble(row['cash_difference_minor'] as int)
          : null,
      stockDifferences: stockDifferences,
      openingStockSnapshots: openingStockSnapshots,
    );
  }

  CashMovement _rowToMovement(Map<String, dynamic> row) {
    return CashMovement(
      id: row['id'] as String,
      amount: _minorToDouble(row['amount_minor'] as int),
      reason: row['reason'] as String,
      isIncome: (row['direction'] as String) == 'income',
      createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
    );
  }

  int _doubleToMinor(double value) => (value * 100).round();
  double _minorToDouble(int minor) => minor / 100.0;
}
