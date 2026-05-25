import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../../../../core/db/database_helper.dart';

class LicenseClockWatermarkService {
  LicenseClockWatermarkService({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper();

  final DatabaseHelper _dbHelper;

  static const String _spKeyA = 've_last_trusted_utc';
  static const String _spKeyB = '_sys_pref_cache_v2';
  static const String _spKeyC = '.app_state_marker';

  static const String _dbKeyA = 'license_clock_anchor';
  static const String _dbKeyB = 'app_last_active_ts';

  static const String _watermarkDirName = '.ve_cache';
  static const String _watermarkFileName = 'state.dat';

  Future<DateTime?> readMaxTimestamp() async {
    final timestamps = <DateTime>[];

    final spTimestamps = await _readSharedPreferencesTimestamps();
    timestamps.addAll(spTimestamps);

    final dbTimestamps = await _readDatabaseTimestamps();
    timestamps.addAll(dbTimestamps);

    final fileTimestamp = await _readFileWatermark();
    if (fileTimestamp != null) {
      timestamps.add(fileTimestamp);
    }

    if (timestamps.isEmpty) {
      return null;
    }

    DateTime maxTs = timestamps.first;
    for (int i = 1; i < timestamps.length; i++) {
      if (timestamps[i].isAfter(maxTs)) {
        maxTs = timestamps[i];
      }
    }
    return maxTs;
  }

  Future<void> updateAllTimestamps(DateTime utc) async {
    final normalized = utc.toUtc();
    await _writeSharedPreferencesTimestamps(normalized);
    await _writeDatabaseTimestamps(normalized);
    await _writeFileWatermark(normalized);
  }

  Future<List<DateTime>> _readSharedPreferencesTimestamps() async {
    final timestamps = <DateTime>[];
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in <String>[_spKeyA, _spKeyB, _spKeyC]) {
        final raw = prefs.getString(key);
        if (raw != null && raw.isNotEmpty) {
          timestamps.add(DateTime.parse(raw).toUtc());
        }
      }
    } catch (_) {}
    return timestamps;
  }

  Future<void> _writeSharedPreferencesTimestamps(DateTime utc) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final iso = utc.toIso8601String();
      await prefs.setString(_spKeyA, iso);
      await prefs.setString(_spKeyB, iso);
      await prefs.setString(_spKeyC, iso);
    } catch (_) {}
  }

  Future<List<DateTime>> _readDatabaseTimestamps() async {
    final timestamps = <DateTime>[];
    try {
      final db = await _dbHelper.database;
      for (final key in <String>[_dbKeyA, _dbKeyB]) {
        final rows = await db.query(
          'app_metadata',
          columns: <String>['value'],
          where: 'key = ?',
          whereArgs: <Object?>[key],
          limit: 1,
        );
        if (rows.isNotEmpty) {
          final raw = rows.first['value'] as String;
          timestamps.add(DateTime.parse(raw).toUtc());
        }
      }
    } catch (_) {}
    return timestamps;
  }

  Future<void> _writeDatabaseTimestamps(DateTime utc) async {
    try {
      final db = await _dbHelper.database;
      final iso = utc.toUtc().toIso8601String();
      final now = iso;
      for (final key in <String>[_dbKeyA, _dbKeyB]) {
        await db.insert('app_metadata', <String, Object?>{
          'key': key,
          'value': iso,
          'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    } catch (_) {}
  }

  Future<DateTime?> _readFileWatermark() async {
    try {
      final file = await _resolveWatermarkFile();
      if (!await file.exists()) {
        return null;
      }
      final content = await file.readAsString();
      if (content.isNotEmpty) {
        return DateTime.parse(content).toUtc();
      }
      final stat = await file.stat();
      return stat.modified;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeFileWatermark(DateTime utc) async {
    try {
      final file = await _resolveWatermarkFile();
      final dir = file.parent;
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      await file.writeAsString(utc.toUtc().toIso8601String());
      await file.setLastModified(utc.toUtc());
    } catch (_) {}
  }

  Future<File> _resolveWatermarkFile() async {
    final baseDir = await getApplicationDocumentsDirectory();
    return File(p.join(baseDir.path, _watermarkDirName, _watermarkFileName));
  }
}
