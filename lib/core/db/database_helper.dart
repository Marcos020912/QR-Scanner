import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

const int _currentSchemaVersion = 4;

class BackupValidationResult {
  BackupValidationResult({
    required this.isValid,
    required this.isSQLite,
    required this.isHashValid,
    required this.isSchemaCompatible,
    this.backupSchemaVersion,
    this.backupAppVersion,
    this.backupTimestamp,
    this.error,
  });

  final bool isValid;
  final bool isSQLite;
  final bool isHashValid;
  final bool isSchemaCompatible;
  final int? backupSchemaVersion;
  final String? backupAppVersion;
  final String? backupTimestamp;
  final String? error;

  List<String> get errors {
    final errs = <String>[];
    if (!isSQLite) {
      errs.add('El archivo no es una base de datos SQLite valida.');
    }
    if (!isHashValid) {
      errs.add(
        'El hash no coincide — el archivo puede estar corrupto o alterado.',
      );
    }
    if (!isSchemaCompatible) {
      errs.add(
        'El schema del backup (v$backupSchemaVersion) es incompatible con la app actual (v$_currentSchemaVersion).',
      );
    }
    if (error != null) errs.add(error!);
    return errs;
  }
}

class DatabaseHelper {
  DatabaseHelper({String databaseName = 'ventas_express.db'})
    : _databaseName = databaseName;

  final String _databaseName;
  Database? _database;
  static const Set<String> _criticalTables = <String>{
    'users',
    'products',
    'providers',
    'sales',
    'purchases',
    'currencies',
    'app_metadata',
    'counters',
  };

  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) {
      return existing;
    }

    final path = await databasePath;
    await Directory(p.dirname(path)).create(recursive: true);
    _database = await openDatabase(
      path,
      version: _currentSchemaVersion,
      onConfigure: (Database db) async {
        await db.execute('PRAGMA foreign_keys = ON');
        try {
          await db.rawQuery('PRAGMA journal_mode=WAL');
        } catch (_) {
          // En algunos dispositivos/ROM, PRAGMA journal_mode no admite execute
          // y puede fallar al abrir la DB. Continuamos con modo por defecto.
        }
      },
      onCreate: (Database db, int version) async {
        await _createSchema(db);
      },
      onUpgrade: (Database db, int oldVersion, int newVersion) async {
        await _runMigrations(
          db,
          fromVersion: oldVersion,
          toVersion: newVersion,
        );
      },
    );
    await _ensureSchemaHealth(_database!);
    return _database!;
  }

  Future<String> get databasePath async {
    final databasesPath = await getDatabasesPath();
    return p.join(databasesPath, _databaseName);
  }

  Future<void> close() async {
    final db = _database;
    _database = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }

  Future<void> _ensureSchemaHealth(Database db) async {
    try {
      final rows = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table'",
      );
      final existingTables = rows
          .map((Map<String, Object?> row) => row['name'])
          .whereType<String>()
          .toSet();
      final missingCritical = _criticalTables.difference(existingTables);
      if (missingCritical.isEmpty) {
        return;
      }

      debugPrint(
        'DatabaseHelper: esquema incompleto detectado. '
        'Tablas faltantes: ${missingCritical.join(', ')}. '
        'Se ejecuta autorreparación de schema.',
      );
      await _createSchema(db);
    } catch (error, stackTrace) {
      debugPrint('DatabaseHelper._ensureSchemaHealth error: $error');
      debugPrint('$stackTrace');
    }
  }

  Future<String?> createBackup({String? directoryPath}) async {
    final db = await database;
    try {
      await db.rawQuery('PRAGMA wal_checkpoint(FULL)');
    } catch (_) {
      // Si WAL no esta activo o el driver no soporta este PRAGMA con execute,
      // no bloqueamos el backup.
    }
    final sourcePath = await databasePath;
    final source = File(sourcePath);
    if (!await source.exists()) {
      return null;
    }

    final primaryDirectory = await _resolveBackupDirectory(directoryPath);
    final primaryPath = await _copyDatabaseBackup(
      source: source,
      directory: primaryDirectory,
    );
    if (primaryPath != null) {
      await _writeBackupMetadata(primaryPath);
      return primaryPath;
    }

    final fallbackDirectory = Directory.systemTemp;
    if (fallbackDirectory.path == primaryDirectory.path) {
      return null;
    }
    final fallbackPath = await _copyDatabaseBackup(
      source: source,
      directory: fallbackDirectory,
    );
    if (fallbackPath != null) {
      await _writeBackupMetadata(fallbackPath);
    }
    return fallbackPath;
  }

  Future<BackupValidationResult> validateBackup(String backupPath) async {
    final normalizedPath = backupPath.trim();
    if (normalizedPath.isEmpty) {
      return BackupValidationResult(
        isValid: false,
        isSQLite: false,
        isHashValid: false,
        isSchemaCompatible: false,
        error: 'Ruta de backup vacia.',
      );
    }

    final source = File(normalizedPath);
    if (!await source.exists()) {
      return BackupValidationResult(
        isValid: false,
        isSQLite: false,
        isHashValid: false,
        isSchemaCompatible: false,
        error: 'El archivo no existe.',
      );
    }

    final isSQLite = await _isSQLiteFile(source);
    if (!isSQLite) {
      return BackupValidationResult(
        isValid: false,
        isSQLite: false,
        isHashValid: false,
        isSchemaCompatible: false,
        error: 'El archivo no es una base de datos SQLite.',
      );
    }

    final metaPath = '$normalizedPath.meta';
    final metaFile = File(metaPath);
    bool isHashValid = false;
    int? backupSchemaVersion;
    String? backupAppVersion;
    String? backupTimestamp;

    if (await metaFile.exists()) {
      try {
        final metaContent = await metaFile.readAsString();
        final meta = jsonDecode(metaContent) as Map<String, dynamic>;
        final storedHash = meta['sha256'] as String?;
        backupSchemaVersion = meta['schema_version'] as int?;
        backupAppVersion = meta['app_version'] as String?;
        backupTimestamp = meta['created_at'] as String?;

        if (storedHash != null) {
          final actualHash = await _computeFileHash(source);
          isHashValid = storedHash == actualHash;
        }
      } catch (_) {
        isHashValid = false;
      }
    }

    final isSchemaCompatible = backupSchemaVersion != null
        ? backupSchemaVersion <= _currentSchemaVersion
        : true;

    final isValid = isSQLite && isHashValid && isSchemaCompatible;

    return BackupValidationResult(
      isValid: isValid,
      isSQLite: isSQLite,
      isHashValid: isHashValid,
      isSchemaCompatible: isSchemaCompatible,
      backupSchemaVersion: backupSchemaVersion,
      backupAppVersion: backupAppVersion,
      backupTimestamp: backupTimestamp,
    );
  }

  Future<bool> restoreBackup(String backupPath) async {
    final normalizedPath = backupPath.trim();
    if (normalizedPath.isEmpty) {
      return false;
    }

    final source = File(normalizedPath);
    if (!await source.exists()) {
      return false;
    }

    try {
      await close();
      final destinationPath = await databasePath;
      await Directory(p.dirname(destinationPath)).create(recursive: true);
      await source.copy(destinationPath);

      for (final suffix in <String>['-wal', '-shm', '-journal']) {
        final sidecar = File('$destinationPath$suffix');
        if (await sidecar.exists()) {
          await sidecar.delete();
        }
      }

      final reopened = await database;
      return reopened.isOpen;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _isSQLiteFile(File file) async {
    try {
      final raf = await file.open();
      try {
        final header = await raf.read(16);
        return ascii.decode(header, allowInvalid: true) ==
            'SQLite format 3\x00';
      } finally {
        await raf.close();
      }
    } catch (_) {
      return false;
    }
  }

  Future<String> _computeFileHash(File file) async {
    final raf = await file.open();
    try {
      final length = await raf.length();
      final bytes = await raf.read(length);
      return sha256.convert(bytes).toString();
    } finally {
      await raf.close();
    }
  }

  Future<void> _writeBackupMetadata(String backupPath) async {
    try {
      final file = File(backupPath);
      final hash = await _computeFileHash(file);
      final meta = <String, dynamic>{
        'sha256': hash,
        'schema_version': _currentSchemaVersion,
        'app_version': '0.1.0',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      };
      final metaFile = File('$backupPath.meta');
      await metaFile.writeAsString(jsonEncode(meta));
    } catch (_) {}
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS schema_migrations (
  version INTEGER PRIMARY KEY,
  applied_at TEXT NOT NULL
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS app_metadata (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL,
  updated_at TEXT NOT NULL
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS users (
  id TEXT PRIMARY KEY,
  username TEXT NOT NULL UNIQUE,
  display_name TEXT NOT NULL,
  password_hash TEXT NOT NULL,
  is_admin INTEGER NOT NULL DEFAULT 0,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS user_permissions (
  user_id TEXT NOT NULL,
  permission_key TEXT NOT NULL,
  PRIMARY KEY (user_id, permission_key),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
)
''');
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_single_admin ON users(is_admin) WHERE is_admin = 1',
    );
    await db.execute('''
CREATE TABLE IF NOT EXISTS currencies (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  code TEXT NOT NULL UNIQUE,
  rate_to_base REAL NOT NULL,
  is_base INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
)
''');
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_single_base_currency ON currencies(is_base) WHERE is_base = 1',
    );
    await db.execute('''
CREATE TABLE IF NOT EXISTS products (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  sale_price_minor INTEGER NOT NULL,
  barcode TEXT UNIQUE,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS inventory_locations (
  id TEXT PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS inventory_balances (
  product_id TEXT NOT NULL,
  location_id TEXT NOT NULL,
  quantity INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL,
  PRIMARY KEY (product_id, location_id),
  FOREIGN KEY (product_id) REFERENCES products(id),
  FOREIGN KEY (location_id) REFERENCES inventory_locations(id)
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS inventory_movements (
  id TEXT PRIMARY KEY,
  product_id TEXT NOT NULL,
  from_location_id TEXT,
  to_location_id TEXT,
  quantity INTEGER NOT NULL,
  reason TEXT NOT NULL,
  reference_type TEXT,
  reference_id TEXT,
  created_at TEXT NOT NULL,
  created_by_user_id TEXT,
  FOREIGN KEY (product_id) REFERENCES products(id),
  FOREIGN KEY (from_location_id) REFERENCES inventory_locations(id),
  FOREIGN KEY (to_location_id) REFERENCES inventory_locations(id),
  FOREIGN KEY (created_by_user_id) REFERENCES users(id)
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS providers (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS provider_product_offers (
  provider_id TEXT NOT NULL,
  product_id TEXT NOT NULL,
  purchase_price_minor INTEGER NOT NULL,
  delivery_price_minor INTEGER,
  PRIMARY KEY (provider_id, product_id),
  FOREIGN KEY (provider_id) REFERENCES providers(id) ON DELETE CASCADE,
  FOREIGN KEY (product_id) REFERENCES products(id)
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS customers (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  phone TEXT,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS purchases (
  id TEXT PRIMARY KEY,
  provider_id TEXT NOT NULL,
  currency_id TEXT NOT NULL,
  currency_rate_to_base REAL NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending',
  created_at TEXT NOT NULL,
  resolved_at TEXT,
  created_by_user_id TEXT,
  FOREIGN KEY (provider_id) REFERENCES providers(id),
  FOREIGN KEY (currency_id) REFERENCES currencies(id),
  FOREIGN KEY (created_by_user_id) REFERENCES users(id)
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS purchase_items (
  id TEXT PRIMARY KEY,
  purchase_id TEXT NOT NULL,
  product_id TEXT NOT NULL,
  quantity INTEGER NOT NULL,
  unit_price_minor INTEGER NOT NULL,
  FOREIGN KEY (purchase_id) REFERENCES purchases(id) ON DELETE CASCADE,
  FOREIGN KEY (product_id) REFERENCES products(id)
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS deliveries (
  id TEXT PRIMARY KEY,
  purchase_id TEXT NOT NULL UNIQUE,
  status TEXT NOT NULL DEFAULT 'pending',
  destination_location_id TEXT,
  created_at TEXT NOT NULL,
  resolved_at TEXT,
  resolved_by_user_id TEXT,
  FOREIGN KEY (purchase_id) REFERENCES purchases(id) ON DELETE CASCADE,
  FOREIGN KEY (destination_location_id) REFERENCES inventory_locations(id),
  FOREIGN KEY (resolved_by_user_id) REFERENCES users(id)
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS cash_sessions (
  id TEXT PRIMARY KEY,
  opened_at TEXT NOT NULL,
  closed_at TEXT,
  opening_balance_minor INTEGER NOT NULL,
  theoretical_cash_minor INTEGER NOT NULL,
  real_cash_minor INTEGER,
  cash_difference_minor INTEGER,
  opening_stock_json TEXT,
  theoretical_stock_json TEXT,
  real_stock_json TEXT,
  stock_difference_json TEXT,
  opened_by_user_id TEXT,
  closed_by_user_id TEXT,
  status TEXT NOT NULL,
  FOREIGN KEY (opened_by_user_id) REFERENCES users(id),
  FOREIGN KEY (closed_by_user_id) REFERENCES users(id)
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS cash_movements (
  id TEXT PRIMARY KEY,
  cash_session_id TEXT NOT NULL,
  amount_minor INTEGER NOT NULL,
  direction TEXT NOT NULL,
  reason TEXT NOT NULL,
  created_at TEXT NOT NULL,
  created_by_user_id TEXT,
  FOREIGN KEY (cash_session_id) REFERENCES cash_sessions(id),
  FOREIGN KEY (created_by_user_id) REFERENCES users(id)
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS sales (
  id TEXT PRIMARY KEY,
  receipt_number INTEGER NOT NULL UNIQUE,
  cash_session_id TEXT,
  customer_id TEXT,
  customer_name_snapshot TEXT NOT NULL,
  total_minor INTEGER NOT NULL,
  created_at TEXT NOT NULL,
  created_by_user_id TEXT,
  FOREIGN KEY (cash_session_id) REFERENCES cash_sessions(id),
  FOREIGN KEY (customer_id) REFERENCES customers(id),
  FOREIGN KEY (created_by_user_id) REFERENCES users(id)
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS sale_items (
  id TEXT PRIMARY KEY,
  sale_id TEXT NOT NULL,
  product_id TEXT NOT NULL,
  product_name_snapshot TEXT NOT NULL,
  quantity INTEGER NOT NULL,
  unit_price_minor INTEGER NOT NULL,
  line_total_minor INTEGER NOT NULL,
  FOREIGN KEY (sale_id) REFERENCES sales(id) ON DELETE CASCADE,
  FOREIGN KEY (product_id) REFERENCES products(id)
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS sale_payments (
  id TEXT PRIMARY KEY,
  sale_id TEXT NOT NULL,
  method TEXT NOT NULL,
  currency_id TEXT,
  amount_minor INTEGER NOT NULL,
  created_at TEXT NOT NULL,
  FOREIGN KEY (sale_id) REFERENCES sales(id) ON DELETE CASCADE,
  FOREIGN KEY (currency_id) REFERENCES currencies(id)
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS receipts (
  id TEXT PRIMARY KEY,
  sale_id TEXT NOT NULL UNIQUE,
  receipt_number INTEGER NOT NULL UNIQUE,
  customer_name_snapshot TEXT NOT NULL,
  total_minor INTEGER NOT NULL,
  created_at TEXT NOT NULL,
  FOREIGN KEY (sale_id) REFERENCES sales(id) ON DELETE CASCADE
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS currency_exchanges (
  id TEXT PRIMARY KEY,
  from_currency_id TEXT NOT NULL,
  to_currency_id TEXT NOT NULL,
  from_amount_minor INTEGER NOT NULL,
  to_amount_minor INTEGER NOT NULL,
  rate_snapshot REAL NOT NULL,
  affects_cash INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  created_by_user_id TEXT,
  FOREIGN KEY (from_currency_id) REFERENCES currencies(id),
  FOREIGN KEY (to_currency_id) REFERENCES currencies(id),
  FOREIGN KEY (created_by_user_id) REFERENCES users(id)
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS operation_logs (
  id TEXT PRIMARY KEY,
  type TEXT NOT NULL,
  title TEXT NOT NULL,
  details TEXT NOT NULL,
  reference_type TEXT,
  reference_id TEXT,
  created_at TEXT NOT NULL,
  created_by_user_id TEXT,
  FOREIGN KEY (created_by_user_id) REFERENCES users(id)
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS gift_cards (
  id TEXT PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  recipient_name TEXT NOT NULL,
  amount_minor INTEGER NOT NULL,
  balance_minor INTEGER NOT NULL,
  notes TEXT NOT NULL,
  created_at TEXT NOT NULL
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS module_notes (
  module_id TEXT PRIMARY KEY,
  note TEXT NOT NULL
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS counters (
  key TEXT PRIMARY KEY,
  value INTEGER NOT NULL
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS backup_events (
  id TEXT PRIMARY KEY,
  action TEXT NOT NULL,
  file_name TEXT,
  file_hash TEXT,
  status TEXT NOT NULL,
  created_at TEXT NOT NULL,
  created_by_user_id TEXT,
  FOREIGN KEY (created_by_user_id) REFERENCES users(id)
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS offline_exchange_events (
  id TEXT PRIMARY KEY,
  action TEXT NOT NULL,
  package_id TEXT NOT NULL,
  package_hash TEXT NOT NULL,
  status TEXT NOT NULL,
  summary TEXT,
  created_at TEXT NOT NULL,
  created_by_user_id TEXT,
  FOREIGN KEY (created_by_user_id) REFERENCES users(id)
)
''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_products_name ON products(name)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_products_barcode ON products(barcode)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_sales_created_at ON sales(created_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_purchases_created_at ON purchases(created_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_deliveries_status ON deliveries(status)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_operation_logs_created_at ON operation_logs(created_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_operation_logs_type ON operation_logs(type)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_inventory_movements_product ON inventory_movements(product_id, created_at)',
    );

    await db.insert('schema_migrations', <String, Object?>{
      'version': _currentSchemaVersion,
      'applied_at': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.ignore);

    await db.insert('inventory_locations', <String, Object?>{
      'id': 'warehouse',
      'code': 'WAREHOUSE',
      'name': 'Almacen',
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    await db.insert('inventory_locations', <String, Object?>{
      'id': 'store',
      'code': 'STORE',
      'name': 'Tienda',
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> _runMigrations(
    Database db, {
    required int fromVersion,
    required int toVersion,
  }) async {
    if (fromVersion < 1 && toVersion >= 1) {
      await _createSchema(db);
    }
    if (fromVersion < 2 && toVersion >= 2) {
      await db.execute(
        'ALTER TABLE cash_sessions ADD COLUMN opening_stock_json TEXT',
      );
    }
    if (fromVersion < 3 && toVersion >= 3) {
      try {
        await db.execute(
          'ALTER TABLE currency_exchanges ADD COLUMN from_currency_id TEXT',
        );
      } catch (_) {}
      try {
        await db.execute(
          'ALTER TABLE currency_exchanges ADD COLUMN affects_cash INTEGER NOT NULL DEFAULT 0',
        );
      } catch (_) {}
    }
    if (fromVersion < 4 && toVersion >= 4) {
      try {
        await db.execute(
          'ALTER TABLE currency_exchanges ADD COLUMN affects_cash INTEGER NOT NULL DEFAULT 0',
        );
      } catch (_) {}
    }
  }

  Future<Directory> _resolveBackupDirectory(String? directoryPath) async {
    final normalized = directoryPath?.trim();
    if (normalized != null && normalized.isNotEmpty) {
      return Directory(normalized);
    }
    final downloads = Directory('/storage/emulated/0/Download');
    if (Platform.isAndroid && await downloads.exists()) {
      return downloads;
    }
    return Directory.systemTemp;
  }

  Future<String?> _copyDatabaseBackup({
    required File source,
    required Directory directory,
  }) async {
    try {
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }
      final file = File(
        p.join(
          directory.path,
          'ventas_express_sqlite_${_backupTimestamp(DateTime.now())}.vxb',
        ),
      );
      await source.copy(file.path);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  String _backupTimestamp(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    return '${value.year}${two(value.month)}${two(value.day)}_${two(value.hour)}${two(value.minute)}${two(value.second)}';
  }
}
