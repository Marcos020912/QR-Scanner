
import 'package:sqflite/sqflite.dart';

import '../../../app/home/app_data_controller.dart';
import '../database_helper.dart';

class SaleRepository {
  SaleRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper();

  final DatabaseHelper _dbHelper;

  Future<List<SaleRecord>> findAll() async {
    final db = await _dbHelper.database;
    final rows = await db.query('sales', orderBy: 'created_at DESC');
    final sales = <SaleRecord>[];
    for (final row in rows) {
      final items = await _findItems(row['id'] as String);
      final payments = await _findPayments(row['id'] as String);
      sales.add(_rowToSale(row, items, payments));
    }
    return sales;
  }

  Future<List<ReceiptRecord>> findAllReceipts() async {
    final db = await _dbHelper.database;
    final rows = await db.query('receipts', orderBy: 'created_at DESC');
    return rows.map(_rowToReceipt).toList();
  }

  Future<void> insertSale(SaleRecord sale) async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      String? customerId = sale.customerId;
      if (customerId != null && customerId.isNotEmpty) {
        final customerRows = await txn.query(
          'customers',
          columns: <String>['id'],
          where: 'id = ?',
          whereArgs: <Object?>[customerId],
          limit: 1,
        );
        if (customerRows.isEmpty) {
          customerId = null;
        }
      } else {
        customerId = null;
      }

      await txn.insert('sales', <String, Object?>{
        'id': sale.id,
        'receipt_number': sale.receiptNumber,
        'customer_id': customerId,
        'customer_name_snapshot': sale.customerName,
        'total_minor': _doubleToMinor(sale.total),
        'created_at': sale.createdAt.toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      for (final line in sale.lines) {
        await txn.insert('sale_items', <String, Object?>{
          'id': 'SI-${sale.id}-${line.productId}',
          'sale_id': sale.id,
          'product_id': line.productId,
          'product_name_snapshot': line.productName,
          'quantity': line.quantity,
          'unit_price_minor': _doubleToMinor(line.unitPrice),
          'line_total_minor': _doubleToMinor(line.lineTotal),
        });
      }
      if (sale.cashAmount > 0) {
        await txn.insert('sale_payments', <String, Object?>{
          'id': 'SP-${sale.id}-cash',
          'sale_id': sale.id,
          'method': 'cash',
          'amount_minor': _doubleToMinor(sale.cashAmount),
          'created_at': sale.createdAt.toUtc().toIso8601String(),
        });
      }
      if (sale.transferAmount > 0) {
        await txn.insert('sale_payments', <String, Object?>{
          'id': 'SP-${sale.id}-transfer',
          'sale_id': sale.id,
          'method': 'transfer',
          'amount_minor': _doubleToMinor(sale.transferAmount),
          'created_at': sale.createdAt.toUtc().toIso8601String(),
        });
      }
      await txn.insert('receipts', <String, Object?>{
        'id': 'R-${sale.receiptNumber}',
        'sale_id': sale.id,
        'receipt_number': sale.receiptNumber,
        'customer_name_snapshot': sale.customerName,
        'total_minor': _doubleToMinor(sale.total),
        'created_at': sale.createdAt.toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<List<SaleLineItem>> _findItems(String saleId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'sale_items',
      where: 'sale_id = ?',
      whereArgs: <Object?>[saleId],
    );
    return rows.map(_rowToLineItem).toList();
  }

  Future<List<Map<String, dynamic>>> _findPayments(String saleId) async {
    final db = await _dbHelper.database;
    return db.query(
      'sale_payments',
      where: 'sale_id = ?',
      whereArgs: <Object?>[saleId],
    );
  }

  SaleRecord _rowToSale(
    Map<String, dynamic> row,
    List<SaleLineItem> items,
    List<Map<String, dynamic>> payments,
  ) {
    var cashAmount = 0.0;
    var transferAmount = 0.0;
    for (final payment in payments) {
      final amount = _minorToDouble(payment['amount_minor'] as int);
      if (payment['method'] == 'cash') {
        cashAmount = amount;
      } else if (payment['method'] == 'transfer') {
        transferAmount = amount;
      }
    }
    final paymentMethod = transferAmount > 0 && cashAmount == 0
        ? PaymentMethod.transfer
        : PaymentMethod.cash;
    return SaleRecord(
      id: row['id'] as String,
      receiptNumber: row['receipt_number'] as int,
      customerName: row['customer_name_snapshot'] as String,
      customerId: row['customer_id'] as String?,
      total: _minorToDouble(row['total_minor'] as int),
      paymentMethod: paymentMethod,
      cashAmount: cashAmount,
      transferAmount: transferAmount,
      lines: items,
      createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
    );
  }

  SaleLineItem _rowToLineItem(Map<String, dynamic> row) {
    return SaleLineItem(
      productId: row['product_id'] as String,
      productName: row['product_name_snapshot'] as String,
      quantity: row['quantity'] as int,
      unitPrice: _minorToDouble(row['unit_price_minor'] as int),
    );
  }

  ReceiptRecord _rowToReceipt(Map<String, dynamic> row) {
    return ReceiptRecord(
      id: row['id'] as String,
      saleId: row['sale_id'] as String,
      receiptNumber: row['receipt_number'] as int,
      customerName: row['customer_name_snapshot'] as String,
      total: _minorToDouble(row['total_minor'] as int),
      createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
    );
  }

  int _doubleToMinor(double value) => (value * 100).round();
  double _minorToDouble(int minor) => minor / 100.0;
}
