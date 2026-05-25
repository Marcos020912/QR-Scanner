import 'package:sqflite/sqflite.dart';

import '../../../app/home/app_data_controller.dart';
import '../../encryption/data_encryption_service.dart';
import '../database_helper.dart';

class CustomerRepository {
  CustomerRepository({
    DatabaseHelper? dbHelper,
    DataEncryptionService? encryption,
  }) : _dbHelper = dbHelper ?? DatabaseHelper(),
       _encryption = encryption;

  final DatabaseHelper _dbHelper;
  final DataEncryptionService? _encryption;

  Future<List<CustomerItem>> findAll() async {
    final db = await _dbHelper.database;
    final rows = await db.query('customers', orderBy: 'name');
    final customers = <CustomerItem>[];
    for (final row in rows) {
      var customer = _rowToCustomer(row);
      if (_encryption != null) {
        try {
          customer = await _decryptCustomer(customer);
        } catch (_) {
          // Compatibilidad: puede existir telefono legacy no cifrado.
          customer = customer.copyWith(phone: customer.phone);
        }
      }
      customers.add(customer);
    }
    return customers;
  }

  Future<void> insert(CustomerItem customer) async {
    var toInsert = customer;
    if (_encryption != null) {
      toInsert = await _encryptCustomer(customer);
    }
    final db = await _dbHelper.database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert('customers', <String, Object?>{
      'id': toInsert.id,
      'name': toInsert.name,
      'phone': toInsert.phone,
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> update(CustomerItem customer) async {
    var toUpdate = customer;
    if (_encryption != null) {
      toUpdate = await _encryptCustomer(customer);
    }
    final db = await _dbHelper.database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'customers',
      <String, Object?>{
        'name': toUpdate.name,
        'phone': toUpdate.phone,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: <Object?>[toUpdate.id],
    );
  }

  Future<void> delete(String customerId) async {
    final db = await _dbHelper.database;
    await db.delete(
      'customers',
      where: 'id = ?',
      whereArgs: <Object?>[customerId],
    );
  }

  Future<CustomerItem> _encryptCustomer(CustomerItem customer) async {
    final enc = _encryption!;
    return CustomerItem(
      id: customer.id,
      name: customer.name,
      phone: customer.phone.isEmpty ? '' : await enc.encrypt(customer.phone),
    );
  }

  Future<CustomerItem> _decryptCustomer(CustomerItem customer) async {
    final enc = _encryption!;
    return CustomerItem(
      id: customer.id,
      name: customer.name,
      phone: customer.phone.isEmpty ? '' : await enc.decrypt(customer.phone),
    );
  }

  CustomerItem _rowToCustomer(Map<String, dynamic> row) {
    return CustomerItem(
      id: row['id'] as String,
      name: row['name'] as String,
      phone: row['phone'] as String? ?? '',
    );
  }
}
