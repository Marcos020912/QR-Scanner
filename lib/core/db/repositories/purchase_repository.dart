
import 'package:sqflite/sqflite.dart';

import '../../../app/home/app_data_controller.dart';
import '../database_helper.dart';

class PurchaseRepository {
  PurchaseRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper();

  final DatabaseHelper _dbHelper;

  Future<List<PurchaseRecord>> findAll() async {
    final db = await _dbHelper.database;
    final rows = await db.query('purchases', orderBy: 'created_at DESC');
    final purchases = <PurchaseRecord>[];
    for (final row in rows) {
      final items = await _findItems(row['id'] as String);
      final delivery = await _findDelivery(row['id'] as String);
      purchases.add(_rowToPurchase(row, items, delivery));
    }
    return purchases;
  }

  Future<void> insert(PurchaseRecord purchase) async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      await txn.insert('purchases', <String, Object?>{
        'id': purchase.id,
        'provider_id': purchase.providerId,
        'currency_id': purchase.currencyId,
        'currency_rate_to_base': purchase.currencyRateToBase,
        'status': purchase.status.name,
        'created_at': purchase.createdAt.toUtc().toIso8601String(),
        'resolved_at': purchase.resolvedAt?.toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      for (final line in purchase.lines) {
        await txn.insert('purchase_items', <String, Object?>{
          'id': 'PI-${purchase.id}-${line.productId}',
          'purchase_id': purchase.id,
          'product_id': line.productId,
          'quantity': line.quantity,
          'unit_price_minor': _doubleToMinor(line.purchasePrice),
        });
      }
      if (purchase.destination != null || purchase.resolvedAt != null) {
        await txn.insert('deliveries', <String, Object?>{
          'id': 'D-${purchase.id}',
          'purchase_id': purchase.id,
          'status': purchase.status.name,
          'destination_location_id': purchase.destination?.name,
          'created_at': purchase.createdAt.toUtc().toIso8601String(),
          'resolved_at': purchase.resolvedAt?.toUtc().toIso8601String(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<void> updateStatus({
    required String purchaseId,
    required DeliveryStatus status,
    InventoryDestination? destination,
    DateTime? resolvedAt,
  }) async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      await txn.update(
        'purchases',
        <String, Object?>{
          'status': status.name,
          'resolved_at': resolvedAt?.toUtc().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: <Object?>[purchaseId],
      );
      if (destination == null && resolvedAt == null) {
        return;
      }

      final existing = await txn.query(
        'deliveries',
        columns: <String>['id'],
        where: 'purchase_id = ?',
        whereArgs: <Object?>[purchaseId],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        await txn.update(
          'deliveries',
          <String, Object?>{
            'status': status.name,
            'destination_location_id': destination?.name,
            'resolved_at': resolvedAt?.toUtc().toIso8601String(),
          },
          where: 'purchase_id = ?',
          whereArgs: <Object?>[purchaseId],
        );
      } else {
        final purchaseRow = await txn.query(
          'purchases',
          columns: <String>['created_at'],
          where: 'id = ?',
          whereArgs: <Object?>[purchaseId],
          limit: 1,
        );
        final createdAt = purchaseRow.isNotEmpty
            ? purchaseRow.first['created_at'] as String
            : DateTime.now().toUtc().toIso8601String();
        await txn.insert('deliveries', <String, Object?>{
          'id': 'D-$purchaseId',
          'purchase_id': purchaseId,
          'status': status.name,
          'destination_location_id': destination?.name,
          'created_at': createdAt,
          'resolved_at': resolvedAt?.toUtc().toIso8601String(),
        });
      }
    });
  }

  Future<List<PurchaseLineItem>> _findItems(String purchaseId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'purchase_items',
      where: 'purchase_id = ?',
      whereArgs: <Object?>[purchaseId],
    );
    return rows.map(_rowToLineItem).toList();
  }

  Future<Map<String, dynamic>?> _findDelivery(String purchaseId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'deliveries',
      where: 'purchase_id = ?',
      whereArgs: <Object?>[purchaseId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first;
  }

  PurchaseRecord _rowToPurchase(
    Map<String, dynamic> row,
    List<PurchaseLineItem> items,
    Map<String, dynamic>? delivery,
  ) {
    return PurchaseRecord(
      id: row['id'] as String,
      providerId: row['provider_id'] as String,
      providerName: '',
      currencyId: row['currency_id'] as String,
      currencyCode: '',
      currencyRateToBase: (row['currency_rate_to_base'] as num).toDouble(),
      lines: items,
      createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
      status: _parseStatus(row['status'] as String),
      destination: delivery != null && delivery['destination_location_id'] != null
          ? _parseDestination(delivery['destination_location_id'] as String)
          : null,
      resolvedAt: row['resolved_at'] != null
          ? DateTime.parse(row['resolved_at'] as String).toLocal()
          : null,
    );
  }

  PurchaseLineItem _rowToLineItem(Map<String, dynamic> row) {
    return PurchaseLineItem(
      productId: row['product_id'] as String,
      productName: '',
      quantity: row['quantity'] as int,
      purchasePrice: _minorToDouble(row['unit_price_minor'] as int),
    );
  }

  DeliveryStatus _parseStatus(String status) {
    switch (status) {
      case 'completed':
        return DeliveryStatus.completed;
      case 'canceled':
        return DeliveryStatus.canceled;
      default:
        return DeliveryStatus.pending;
    }
  }

  InventoryDestination? _parseDestination(String destination) {
    switch (destination) {
      case 'warehouse':
        return InventoryDestination.warehouse;
      case 'store':
        return InventoryDestination.store;
      default:
        return null;
    }
  }

  int _doubleToMinor(double value) => (value * 100).round();
  double _minorToDouble(int minor) => minor / 100.0;
}
