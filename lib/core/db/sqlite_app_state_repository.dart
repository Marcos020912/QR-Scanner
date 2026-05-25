import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

const String kLegacySharedPreferencesAppDataKey = 'ventas_express_app_data_v1';

class SQLiteAppStateRepository {
  SQLiteAppStateRepository({String databaseName = 'ventas_express.db'})
    : _databaseName = databaseName;

  final String _databaseName;
  Database? _database;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) {
      return existing;
    }

    final path = await databasePath;
    await Directory(p.dirname(path)).create(recursive: true);
    _database = await openDatabase(
      path,
      version: 1,
      onConfigure: (Database db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (Database db, int version) async {
        await _runMigrations(db, fromVersion: 0, toVersion: version);
      },
      onUpgrade: (Database db, int oldVersion, int newVersion) async {
        await _runMigrations(
          db,
          fromVersion: oldVersion,
          toVersion: newVersion,
        );
      },
    );
    return _database!;
  }

  Future<String> get databasePath async {
    final databasesPath = await getDatabasesPath();
    return p.join(databasesPath, _databaseName);
  }

  Future<Map<String, dynamic>?> loadState() async {
    final db = await database;
    final rows = await db.query(
      'app_state',
      columns: <String>['payload'],
      where: 'id = ?',
      whereArgs: <Object?>['main'],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }

    final raw = rows.single['payload']?.toString();
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }

    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    if (decoded is Map) {
      return decoded.map((key, value) => MapEntry(key.toString(), value));
    }
    return null;
  }

  Future<void> saveState(Map<String, Object?> state) async {
    final db = await database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert('app_state', <String, Object?>{
      'id': 'main',
      'payload': jsonEncode(state),
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await db.insert('app_metadata', <String, Object?>{
      'key': 'last_state_persisted_at',
      'value': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<bool> hasMigratedLegacyJson() async {
    final db = await database;
    final rows = await db.query(
      'app_metadata',
      columns: <String>['value'],
      where: 'key = ?',
      whereArgs: <Object?>['legacy_shared_preferences_migrated'],
      limit: 1,
    );
    return rows.isNotEmpty && rows.single['value'] == 'true';
  }

  Future<void> markMigratedLegacyJson() async {
    final db = await database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert('app_metadata', <String, Object?>{
      'key': 'legacy_shared_preferences_migrated',
      'value': 'true',
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> createBackup({String? directoryPath}) async {
    final db = await database;
    try {
      await db.rawQuery('PRAGMA wal_checkpoint(FULL)');
    } catch (_) {
      // Compatible con dispositivos donde este PRAGMA no se ejecuta via execute.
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
      return primaryPath;
    }

    final fallbackDirectory = Directory.systemTemp;
    if (fallbackDirectory.path == primaryDirectory.path) {
      return null;
    }
    return _copyDatabaseBackup(source: source, directory: fallbackDirectory);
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

      final restoredState = await loadState();
      return restoredState != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> close() async {
    final db = _database;
    _database = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }

  Future<void> _runMigrations(
    Database db, {
    required int fromVersion,
    required int toVersion,
  }) async {
    if (fromVersion < 1 && toVersion >= 1) {
      await _createVersion1(db);
      await db.insert('schema_migrations', <String, Object?>{
        'version': 1,
        'applied_at': DateTime.now().toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  Future<void> _createVersion1(Database db) async {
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
CREATE TABLE IF NOT EXISTS app_state (
  id TEXT PRIMARY KEY,
  payload TEXT NOT NULL,
  updated_at TEXT NOT NULL
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS licenses (
  id TEXT PRIMARY KEY,
  business_id TEXT NOT NULL,
  device_binding TEXT NOT NULL,
  plan TEXT NOT NULL,
  enabled_modules_json TEXT NOT NULL,
  issued_at TEXT NOT NULL,
  valid_until TEXT NOT NULL,
  nonce TEXT NOT NULL,
  signature TEXT NOT NULL,
  algorithm TEXT NOT NULL,
  signed_payload TEXT,
  activated_at TEXT NOT NULL,
  last_validated_at TEXT,
  status TEXT NOT NULL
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
CREATE TABLE IF NOT EXISTS cash_sessions (
  id TEXT PRIMARY KEY,
  opened_at TEXT NOT NULL,
  closed_at TEXT,
  opening_balance_minor INTEGER NOT NULL,
  theoretical_cash_minor INTEGER NOT NULL,
  real_cash_minor INTEGER,
  cash_difference_minor INTEGER,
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
  }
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

String _backupTimestamp(DateTime value) {
  String two(int number) => number.toString().padLeft(2, '0');
  return '${value.year}${two(value.month)}${two(value.day)}_${two(value.hour)}${two(value.minute)}${two(value.second)}';
}
