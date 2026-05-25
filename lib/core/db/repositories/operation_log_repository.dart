import 'package:sqflite/sqflite.dart';

import '../../../app/home/app_data_controller.dart';
import '../database_helper.dart';

class OperationLogRepository {
  OperationLogRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper();

  final DatabaseHelper _dbHelper;

  Future<List<OperationLogRecord>> findAll() async {
    final db = await _dbHelper.database;
    final rows = await db.query('operation_logs', orderBy: 'created_at DESC');
    return rows.map(_rowToRecord).toList();
  }

  Future<void> insert(OperationLogRecord record) async {
    final db = await _dbHelper.database;
    String? userId = record.userId;
    if (userId != null && userId.isNotEmpty) {
      final userRows = await db.query(
        'users',
        columns: <String>['id'],
        where: 'id = ?',
        whereArgs: <Object?>[userId],
        limit: 1,
      );
      if (userRows.isEmpty) {
        userId = null;
      }
    } else {
      userId = null;
    }

    await db.insert('operation_logs', <String, Object?>{
      'id': record.id,
      'type': record.type,
      'title': record.title,
      'details': record.details,
      'created_by_user_id': userId,
      'created_at': record.createdAt.toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteRange(DateTime start, DateTime end) async {
    final db = await _dbHelper.database;
    await db.delete(
      'operation_logs',
      where: 'created_at >= ? AND created_at <= ?',
      whereArgs: <Object?>[
        start.toUtc().toIso8601String(),
        end.toUtc().toIso8601String(),
      ],
    );
  }

  OperationLogRecord _rowToRecord(Map<String, dynamic> row) {
    return OperationLogRecord(
      id: row['id'] as String,
      type: row['type'] as String,
      title: row['title'] as String,
      details: row['details'] as String,
      createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
      userId: row['created_by_user_id'] as String?,
      userName: null,
    );
  }
}
