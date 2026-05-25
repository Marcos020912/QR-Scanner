import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ventas_express/app/home/app_data_controller.dart';
import 'package:ventas_express/core/db/database_helper.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  test('crea usuarios con hash y autentica con contraseña original', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final dbHelper = DatabaseHelper(
      databaseName: 'test_local_auth_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    final controller = AppDataController(dbHelper: dbHelper);
    await controller.ready;
    addTearDown(() async {
      controller.dispose();
      await dbHelper.close();
      final dbPath = await dbHelper.databasePath;
      for (final suffix in <String>['', '-wal', '-shm', '-journal']) {
        final file = File('$dbPath$suffix');
        try {
          await file.delete();
        } on FileSystemException {
          // Ignore: another handle may have removed the sidecar already.
        }
      }
    });

    final created = controller.createInitialAdmin(
      username: 'admin',
      name: 'Administrador',
      password: 'secreto123',
    );

    expect(created, isTrue);
    expect(controller.workers.single.passwordHash, isNot('secreto123'));
    expect(controller.workers.single.passwordHash, startsWith('pbkdf2_sha256'));
    expect(
      controller.authenticateUser(username: 'admin', password: 'secreto123'),
      isNotNull,
    );
    expect(
      controller.authenticateUser(username: 'admin', password: 'incorrecta'),
      isNull,
    );
  });
}
