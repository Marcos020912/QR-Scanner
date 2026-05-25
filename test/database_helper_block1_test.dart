import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ventas_express/core/db/database_helper.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> cleanup(DatabaseHelper helper) async {
    await helper.close();
    final dbPath = await helper.databasePath;
    for (final suffix in <String>['', '-wal', '-shm', '-journal']) {
      final file = File('$dbPath$suffix');
      try {
        await file.delete();
      } on FileSystemException {
        // Ignore: another handle may have removed the sidecar already.
      }
    }
  }

  Future<DatabaseHelper> build(String tag) async {
    final helper = DatabaseHelper(
      databaseName:
          'test_database_helper_block1_${tag}_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    addTearDown(() async => cleanup(helper));
    return helper;
  }

  group('DatabaseHelper', () {
    test('database getter abre DB y crea schema/migraciones', () async {
      final helper = await build('open_create');
      final db = await helper.database;
      expect(db.isOpen, isTrue);

      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table'",
      );
      final tableNames = tables
          .map((Map<String, Object?> row) => row['name'] as String)
          .toSet();
      expect(tableNames.contains('users'), isTrue);
      expect(tableNames.contains('products'), isTrue);
      expect(tableNames.contains('currency_exchanges'), isTrue);
      expect(tableNames.contains('schema_migrations'), isTrue);

      final locations = await db.query('inventory_locations');
      final locationIds = locations
          .map((Map<String, Object?> row) => row['id'] as String)
          .toSet();
      expect(locationIds, containsAll(<String>{'warehouse', 'store'}));

      final migrations = await db.query('schema_migrations');
      expect(migrations.isNotEmpty, isTrue);
    });

    test('databasePath getter retorna ruta correcta', () async {
      final helper = await build('path');
      final path = await helper.databasePath;
      expect(path, endsWith('.db'));
      expect(p.basename(path), startsWith('test_database_helper_block1_path_'));
    });

    test('close cierra conexion', () async {
      final helper = await build('close');
      final db = await helper.database;
      expect(db.isOpen, isTrue);
      await helper.close();
      expect(db.isOpen, isFalse);
    });

    test('createBackup crea .vxb y metadata .meta', () async {
      final helper = await build('backup_create');
      final db = await helper.database;
      await db.insert('counters', <String, Object?>{
        'key': 'counter',
        'value': 5,
      });

      final backupPath = await helper.createBackup(
        directoryPath: Directory.systemTemp.path,
      );
      expect(backupPath, isNotNull);
      final backupFile = File(backupPath!);
      final metaFile = File('$backupPath.meta');
      expect(await backupFile.exists(), isTrue);
      expect(await metaFile.exists(), isTrue);

      final meta =
          jsonDecode(await metaFile.readAsString()) as Map<String, dynamic>;
      expect(meta['sha256'], isA<String>());
      expect((meta['sha256'] as String).length, 64);
      expect(meta['schema_version'], 4);
      expect(meta['app_version'], '0.1.0');
      expect(meta['created_at'], isA<String>());

      addTearDown(() async {
        if (await backupFile.exists()) await backupFile.delete();
        if (await metaFile.exists()) await metaFile.delete();
      });
    });

    test(
      'validateBackup: valido/no sqlite/hash invalido/schema incompatible',
      () async {
        final helper = await build('backup_validate');
        await helper.database;
        final backupPath = await helper.createBackup(
          directoryPath: Directory.systemTemp.path,
        );
        expect(backupPath, isNotNull);
        final backupFile = File(backupPath!);
        final metaFile = File('$backupPath.meta');

        var result = await helper.validateBackup(backupPath);
        expect(result.isSQLite, isTrue);
        expect(result.isHashValid, isTrue);
        expect(result.isSchemaCompatible, isTrue);
        expect(result.isValid, isTrue);

        final notSqlite = File(
          '${Directory.systemTemp.path}/ve_not_sql_${DateTime.now().microsecondsSinceEpoch}.txt',
        );
        await notSqlite.writeAsString('not-sqlite');
        result = await helper.validateBackup(notSqlite.path);
        expect(result.isSQLite, isFalse);

        final brokenMeta = <String, dynamic>{
          'sha256': '0' * 64,
          'schema_version': 3,
          'app_version': '0.1.0',
          'created_at': DateTime.now().toUtc().toIso8601String(),
        };
        await metaFile.writeAsString(jsonEncode(brokenMeta));
        result = await helper.validateBackup(backupPath);
        expect(result.isHashValid, isFalse);
        expect(result.isValid, isFalse);

        brokenMeta['sha256'] = brokenMeta['sha256'];
        brokenMeta['schema_version'] = 99;
        await metaFile.writeAsString(jsonEncode(brokenMeta));
        result = await helper.validateBackup(backupPath);
        expect(result.isSchemaCompatible, isFalse);

        addTearDown(() async {
          if (await backupFile.exists()) await backupFile.delete();
          if (await metaFile.exists()) await metaFile.delete();
          if (await notSqlite.exists()) await notSqlite.delete();
        });
      },
    );

    test('restoreBackup reemplaza DB y reabre', () async {
      final helper = await build('backup_restore');
      final db = await helper.database;
      await db.insert('counters', <String, Object?>{
        'key': 'counter',
        'value': 9,
      });
      final backupPath = await helper.createBackup(
        directoryPath: Directory.systemTemp.path,
      );
      expect(backupPath, isNotNull);

      await db.insert('counters', <String, Object?>{
        'key': 'counter',
        'value': 100,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      final restored = await helper.restoreBackup(backupPath!);
      expect(restored, isTrue);
      final reopened = await helper.database;
      final rows = await reopened.query(
        'counters',
        where: 'key = ?',
        whereArgs: <Object?>['counter'],
      );
      expect(rows.single['value'], 9);

      final backupFile = File(backupPath);
      final metaFile = File('$backupPath.meta');
      addTearDown(() async {
        if (await backupFile.exists()) await backupFile.delete();
        if (await metaFile.exists()) await metaFile.delete();
      });
    });

    test(
      'createBackup fallback a systemTemp con directorio invalido',
      () async {
        final helper = await build('backup_fallback');
        await helper.database;
        final path = await helper.createBackup(
          directoryPath: '/proc/forbidden/dir',
        );
        expect(path, isNotNull);
        expect(path!.contains(Directory.systemTemp.path), isTrue);

        final backupFile = File(path);
        final metaFile = File('$path.meta');
        addTearDown(() async {
          if (await backupFile.exists()) await backupFile.delete();
          if (await metaFile.exists()) await metaFile.delete();
        });
      },
    );

    test('restoreBackup retorna false con ruta vacia/inexistente', () async {
      final helper = await build('backup_restore_invalid');
      expect(await helper.restoreBackup(''), isFalse);
      expect(
        await helper.restoreBackup(
          '/tmp/no_exists_${DateTime.now().microsecondsSinceEpoch}.vxb',
        ),
        isFalse,
      );
    });

    test('validateBackup retorna invalido cuando archivo no existe', () async {
      final helper = await build('validate_missing');
      final result = await helper.validateBackup(
        '/tmp/not_found_${DateTime.now().microsecondsSinceEpoch}.vxb',
      );
      expect(result.isValid, isFalse);
      expect(result.error, contains('no existe'));
    });

    test(
      'backup timestamp format YYYYMMDD_HHMMSS via file name pattern',
      () async {
        final helper = await build('backup_timestamp');
        await helper.database;
        final path = await helper.createBackup(
          directoryPath: Directory.systemTemp.path,
        );
        expect(path, isNotNull);
        final name = p.basename(path!);
        final regex = RegExp(r'^ventas_express_sqlite_\d{8}_\d{6}\.vxb$');
        expect(regex.hasMatch(name), isTrue);

        final backupFile = File(path);
        final metaFile = File('$path.meta');
        addTearDown(() async {
          if (await backupFile.exists()) await backupFile.delete();
          if (await metaFile.exists()) await metaFile.delete();
        });
      },
    );

    test('schema contiene indices esperados', () async {
      final helper = await build('schema_indices');
      final db = await helper.database;
      final indices = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='index'",
      );
      final names = indices.map((row) => row['name'] as String).toSet();
      expect(names.contains('idx_products_name'), isTrue);
      expect(names.contains('idx_sales_created_at'), isTrue);
      expect(names.contains('idx_operation_logs_type'), isTrue);
    });

    test('migracion v1->v2 agrega opening_stock_json en cash_sessions', () async {
      final helper = await build('migration_v1_v2');
      final path = await helper.databasePath;
      await deleteDatabase(path);

      final legacyDb = await openDatabase(
        path,
        version: 1,
        onCreate: (Database db, int version) async {
          await db.execute(
            'CREATE TABLE cash_sessions (id TEXT PRIMARY KEY, opened_at TEXT NOT NULL, closed_at TEXT, opening_balance_minor INTEGER NOT NULL, theoretical_cash_minor INTEGER NOT NULL, real_cash_minor INTEGER, cash_difference_minor INTEGER, theoretical_stock_json TEXT, real_stock_json TEXT, stock_difference_json TEXT, opened_by_user_id TEXT, closed_by_user_id TEXT, status TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE currency_exchanges (id TEXT PRIMARY KEY, to_currency_id TEXT NOT NULL, from_amount_minor INTEGER NOT NULL, to_amount_minor INTEGER NOT NULL, rate_snapshot REAL NOT NULL, created_at TEXT NOT NULL, created_by_user_id TEXT)',
          );
        },
      );
      await legacyDb.close();

      final upgraded = await helper.database;
      final columns = await upgraded.rawQuery(
        'PRAGMA table_info(cash_sessions)',
      );
      final names = columns.map((row) => row['name'] as String).toSet();
      expect(names.contains('opening_stock_json'), isTrue);
    });

    test(
      'migracion v2->v3 agrega from_currency_id y affects_cash en currency_exchanges',
      () async {
        final helper = await build('migration_v2_v3');
        final path = await helper.databasePath;
        await deleteDatabase(path);

        final legacyDb = await openDatabase(
          path,
          version: 2,
          onCreate: (Database db, int version) async {
            await db.execute(
              'CREATE TABLE currency_exchanges (id TEXT PRIMARY KEY, to_currency_id TEXT NOT NULL, from_amount_minor INTEGER NOT NULL, to_amount_minor INTEGER NOT NULL, rate_snapshot REAL NOT NULL, created_at TEXT NOT NULL, created_by_user_id TEXT)',
            );
          },
        );
        await legacyDb.close();

        final upgraded = await helper.database;
        final columns = await upgraded.rawQuery(
          'PRAGMA table_info(currency_exchanges)',
        );
        final names = columns.map((row) => row['name'] as String).toSet();
        expect(names.contains('from_currency_id'), isTrue);
        expect(names.contains('affects_cash'), isTrue);
      },
    );
  });
}
