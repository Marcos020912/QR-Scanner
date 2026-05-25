import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ventas_express/app/home/app_data_controller.dart';
import 'package:ventas_express/core/db/database_helper.dart';
import 'package:ventas_express/features/auth/domain/entities/auth_user.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<AppDataController> buildController(String tag) async {
    final dbHelper = DatabaseHelper(
      databaseName:
          'test_app_data_controller_workers_auth_block1_${tag}_${DateTime.now().microsecondsSinceEpoch}.db',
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

    return controller;
  }

  group('AppDataController: Trabajadores y auth (bloque 1)', () {
    test(
      'createInitialAdmin crea admin hasheado y valida casos invalidos/duplicados',
      () async {
        final controller = await buildController('create_initial_admin');

        expect(
          controller.createInitialAdmin(
            username: '  Admin Root  ',
            name: 'Super Admin',
            password: '1234',
          ),
          isTrue,
        );
        expect(controller.hasAdmin, isTrue);

        final admin = controller.adminUser;
        expect(admin, isNotNull);
        expect(admin!.isAdmin, isTrue);
        expect(admin.username, 'admin root');
        expect(admin.passwordHash.startsWith('pbkdf2_sha256\$'), isTrue);
        expect(admin.passwordHash, isNot('1234'));

        expect(
          controller.createInitialAdmin(
            username: 'otro',
            name: 'Otro',
            password: '1234',
          ),
          isFalse,
        );

        final secondController = await buildController(
          'create_initial_admin_duplicate_username',
        );
        secondController.addWorker(
          username: 'usuario1',
          name: 'Trabajador',
          password: '1234',
          permissions: <String>['inventario'],
        );
        expect(
          secondController.createInitialAdmin(
            username: ' USUARIO1 ',
            name: 'Admin',
            password: '1234',
          ),
          isFalse,
        );
        expect(
          secondController.createInitialAdmin(
            username: 'admin',
            name: 'Admin',
            password: '123',
          ),
          isFalse,
        );
      },
    );

    test(
      'addWorker agrega trabajador y retorna false si username duplicado',
      () async {
        final controller = await buildController('add_worker');

        final created = controller.addWorker(
          username: ' Trabajador1 ',
          name: 'Trabajador Uno',
          password: '1234',
          permissions: <String>['inventario', 'inventario', 'REPORTES'],
        );
        expect(created, isTrue);
        expect(controller.workers.length, 1);

        final worker = controller.workers.first;
        expect(worker.username, 'trabajador1');
        expect(worker.name, 'Trabajador Uno');
        expect(worker.passwordHash.startsWith('pbkdf2_sha256\$'), isTrue);
        expect(worker.permissions, <String>['inventario', 'reportes']);

        final duplicated = controller.addWorker(
          username: 'TRABAJADOR1',
          name: 'Duplicado',
          password: '1234',
          permissions: <String>['caja'],
        );
        expect(duplicated, isFalse);
      },
    );

    test(
      'updateWorker actualiza nombre/password/permisos y retorna false si no existe',
      () async {
        final controller = await buildController('update_worker');
        controller.addWorker(
          username: 'user1',
          name: 'Usuario 1',
          password: '1234',
          permissions: <String>['inventario'],
        );
        final workerId = controller.workers.first.id;

        final updated = controller.updateWorker(
          workerId: workerId,
          username: 'user.updated',
          name: 'Usuario Actualizado',
          password: '4321',
          permissions: <String>['reportes', 'caja'],
        );
        expect(updated, isTrue);

        final edited = controller.workers.firstWhere(
          (WorkerItem worker) => worker.id == workerId,
        );
        expect(edited.username, 'user.updated');
        expect(edited.name, 'Usuario Actualizado');
        expect(edited.permissions, <String>['caja', 'reportes']);

        final authOld = controller.authenticateUser(
          username: 'user.updated',
          password: '1234',
        );
        final authNew = controller.authenticateUser(
          username: 'user.updated',
          password: '4321',
        );
        expect(authOld, isNull);
        expect(authNew, isNotNull);

        final missing = controller.updateWorker(
          workerId: 'W-404',
          username: 'x',
          name: 'x',
          password: '1234',
          permissions: <String>[],
        );
        expect(missing, isFalse);
      },
    );

    test(
      'deleteWorker elimina trabajador, falla si no existe y no permite borrar admin',
      () async {
        final controller = await buildController('delete_worker');
        controller.createInitialAdmin(
          username: 'admin',
          name: 'Admin',
          password: '1234',
        );
        controller.addWorker(
          username: 'user2',
          name: 'User Dos',
          password: '1234',
          permissions: <String>['caja'],
        );

        final adminId = controller.adminUser!.id;
        final workerId = controller.workers.firstWhere((w) => !w.isAdmin).id;

        expect(controller.deleteWorker(adminId), isFalse);
        expect(controller.deleteWorker(workerId), isTrue);
        expect(controller.deleteWorker('W-404'), isFalse);
      },
    );

    test('_ensureSingleAdmin mantiene solo un admin (via restore)', () async {
      final controller = await buildController('ensure_single_admin');

      final restoreFile = File(
        '${Directory.systemTemp.path}/ve_restore_ensure_single_admin_${DateTime.now().microsecondsSinceEpoch}.json',
      );
      await restoreFile.writeAsString(
        jsonEncode(<String, dynamic>{
          'workers': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'W-1',
              'username': 'admin1',
              'name': 'Admin 1',
              'password': '1234',
              'permissions': <String>[],
              'isAdmin': true,
            },
            <String, dynamic>{
              'id': 'W-2',
              'username': 'admin2',
              'name': 'Admin 2',
              'password': '1234',
              'permissions': <String>['caja'],
              'isAdmin': true,
            },
            <String, dynamic>{
              'id': 'W-3',
              'username': 'worker3',
              'name': 'Worker 3',
              'password': '1234',
              'permissions': <String>['inventario'],
              'isAdmin': false,
            },
          ],
        }),
      );

      addTearDown(() async {
        if (await restoreFile.exists()) {
          await restoreFile.delete();
        }
      });

      final restored = await controller.restoreBackupFromPath(restoreFile.path);
      expect(restored, isTrue);

      final admins = controller.workers
          .where((WorkerItem worker) => worker.isAdmin)
          .toList();
      expect(admins.length, 1);
      expect(admins.first.id, 'W-1');
    });

    test(
      '_usernameExists detecta existentes e ignora el mismo worker via exceptId',
      () async {
        final controller = await buildController('username_exists');
        controller.addWorker(
          username: 'usuario1',
          name: 'Usuario 1',
          password: '1234',
          permissions: const <String>['caja'],
        );
        controller.addWorker(
          username: 'usuario2',
          name: 'Usuario 2',
          password: '1234',
          permissions: const <String>['inventario'],
        );

        final user1 = controller.workers.firstWhere(
          (WorkerItem worker) => worker.username == 'usuario1',
        );

        final unchanged = controller.updateWorker(
          workerId: user1.id,
          username: ' USUARIO1 ',
          name: 'Usuario 1 editado',
          password: '',
          permissions: const <String>['caja'],
        );
        expect(unchanged, isTrue);

        final duplicate = controller.updateWorker(
          workerId: user1.id,
          username: 'usuario2',
          name: 'Usuario 1 editado',
          password: '',
          permissions: const <String>['caja'],
        );
        expect(duplicate, isFalse);
      },
    );

    test('hasAdmin getter retorna true si hay admin y false si no', () async {
      final controller = await buildController('has_admin_getter');
      expect(controller.hasAdmin, isFalse);

      controller.addWorker(
        username: 'worker.only',
        name: 'Solo worker',
        password: '1234',
        permissions: const <String>['caja'],
      );
      expect(controller.hasAdmin, isFalse);

      controller.createInitialAdmin(
        username: 'admin.master',
        name: 'Admin',
        password: '1234',
      );
      expect(controller.hasAdmin, isTrue);
    });

    test('adminUser getter retorna primer admin o null', () async {
      final controller = await buildController('admin_user_getter');
      expect(controller.adminUser, isNull);

      controller.createInitialAdmin(
        username: 'admin.main',
        name: 'Admin Principal',
        password: '1234',
      );
      controller.addWorker(
        username: 'worker.other',
        name: 'Worker',
        password: '1234',
        permissions: const <String>['inventario'],
      );

      final admin = controller.adminUser;
      expect(admin, isNotNull);
      expect(admin!.isAdmin, isTrue);
      expect(admin.username, 'admin.main');
    });

    test('workers getter retorna lista inmutable', () async {
      final controller = await buildController('workers_getter');
      controller.addWorker(
        username: 'worker.list',
        name: 'Worker List',
        password: '1234',
        permissions: const <String>['reportes'],
      );

      final workers = controller.workers;
      expect(
        () => workers.add(
          WorkerItem(
            id: 'W-X',
            username: 'x',
            name: 'X',
            passwordHash: r'pbkdf2_sha256$1$A$B',
            permissions: const <String>['caja'],
          ),
        ),
        throwsUnsupportedError,
      );
    });

    test('setCurrentUser establece usuario para trazas operativas', () async {
      final controller = await buildController('set_current_user');
      controller.setCurrentUser(
        const AuthUser(
          userId: 'W-TRACE-1',
          username: 'trace.user',
          displayName: 'Trace User',
          isAdmin: false,
          permissions: <String>['caja'],
        ),
      );

      controller.openCash(openingBalance: 120);

      expect(controller.operationLogs, isNotEmpty);
      final firstLog = controller.operationLogs.first;
      expect(firstLog.type, 'caja_apertura');
      expect(firstLog.userId, 'W-TRACE-1');
      expect(firstLog.userName, 'Trace User');
    });

    test('saveModuleNote guarda nota por modulo', () async {
      final controller = await buildController('save_module_note');

      controller.saveModuleNote(
        moduleId: 'inventario',
        note: '  nota inicial  ',
      );
      expect(controller.noteForModule('inventario'), 'nota inicial');

      controller.saveModuleNote(
        moduleId: 'inventario',
        note: 'nota actualizada',
      );
      expect(controller.noteForModule('inventario'), 'nota actualizada');
    });

    test('noteForModule retorna nota o string vacio', () async {
      final controller = await buildController('note_for_module');

      expect(controller.noteForModule('modulo_inexistente'), '');

      controller.saveModuleNote(moduleId: 'ventas', note: '  ');
      expect(controller.noteForModule('ventas'), '');
    });
  });
}
