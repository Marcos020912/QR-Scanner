import 'package:sqflite/sqflite.dart';

import '../database_helper.dart';

class AppMetadataRepository {
  AppMetadataRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper();

  final DatabaseHelper _dbHelper;

  Future<int> getCounter(String key) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'counters',
      columns: <String>['value'],
      where: 'key = ?',
      whereArgs: <Object?>[key],
      limit: 1,
    );
    if (rows.isEmpty) return 0;
    return rows.first['value'] as int;
  }

  Future<void> setCounter(String key, int value) async {
    final db = await _dbHelper.database;
    await db.insert('counters', <String, Object?>{
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> incrementCounter(String key) async {
    final current = await getCounter(key);
    final next = current + 1;
    await setCounter(key, next);
    return next;
  }

  Future<String?> get(String key) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'app_metadata',
      columns: <String>['value'],
      where: 'key = ?',
      whereArgs: <Object?>[key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String;
  }

  Future<void> set(String key, String value) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert('app_metadata', <String, Object?>{
      'key': key,
      'value': value,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getModuleNote(String moduleId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'module_notes',
      columns: <String>['note'],
      where: 'module_id = ?',
      whereArgs: <Object?>[moduleId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['note'] as String;
  }

  Future<Map<String, String>> getAllModuleNotes() async {
    final db = await _dbHelper.database;
    final rows = await db.query('module_notes');
    final notes = <String, String>{};
    for (final row in rows) {
      notes[row['module_id'] as String] = row['note'] as String;
    }
    return notes;
  }

  Future<void> setModuleNote(String moduleId, String note) async {
    final db = await _dbHelper.database;
    await db.insert('module_notes', <String, Object?>{
      'module_id': moduleId,
      'note': note,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<bool> hasMigratedLegacyJson() async {
    final value = await get('legacy_shared_preferences_migrated');
    return value == 'true';
  }

  Future<void> markMigratedLegacyJson() async {
    await set('legacy_shared_preferences_migrated', 'true');
  }
}
