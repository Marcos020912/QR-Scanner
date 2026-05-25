import 'package:sqflite/sqflite.dart';

import '../../../app/home/app_data_controller.dart';
import '../database_helper.dart';

class UserRepository {
  UserRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper();

  final DatabaseHelper _dbHelper;

  Future<List<WorkerItem>> findAll() async {
    final db = await _dbHelper.database;
    final rows = await db.query('users');
    final users = <WorkerItem>[];
    for (final row in rows) {
      final permissions = await _findPermissions(row['id'] as String);
      users.add(_rowToWorker(row, permissions));
    }
    return users;
  }

  Future<void> insert(WorkerItem worker) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert('users', <String, Object?>{
      'id': worker.id,
      'username': worker.username,
      'display_name': worker.name,
      'password_hash': worker.passwordHash,
      'is_admin': worker.isAdmin ? 1 : 0,
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    if (!worker.isAdmin) {
      for (final permission in worker.permissions) {
        await db.insert('user_permissions', <String, Object?>{
          'user_id': worker.id,
          'permission_key': permission,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    }
  }

  Future<void> update(WorkerItem worker) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'users',
      <String, Object?>{
        'username': worker.username,
        'display_name': worker.name,
        'password_hash': worker.passwordHash,
        'is_admin': worker.isAdmin ? 1 : 0,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: <Object?>[worker.id],
    );
    if (!worker.isAdmin) {
      await db.delete('user_permissions', where: 'user_id = ?', whereArgs: <Object?>[worker.id]);
      for (final permission in worker.permissions) {
        await db.insert('user_permissions', <String, Object?>{
          'user_id': worker.id,
          'permission_key': permission,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    }
  }

  Future<void> delete(String userId) async {
    final db = await _dbHelper.database;
    await db.delete('users', where: 'id = ?', whereArgs: <Object?>[userId]);
  }

  Future<List<String>> _findPermissions(String userId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'user_permissions',
      columns: <String>['permission_key'],
      where: 'user_id = ?',
      whereArgs: <Object?>[userId],
    );
    return rows.map((row) => row['permission_key'] as String).toList();
  }

  WorkerItem _rowToWorker(Map<String, dynamic> row, List<String> permissions) {
    return WorkerItem(
      id: row['id'] as String,
      username: row['username'] as String,
      name: row['display_name'] as String,
      passwordHash: row['password_hash'] as String,
      permissions: permissions,
      isAdmin: (row['is_admin'] as int) == 1,
    );
  }
}
