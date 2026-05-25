import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ventas_express/core/db/database_helper.dart';
import 'package:ventas_express/core/device/device_fingerprint_service.dart';
import 'package:ventas_express/features/licenciamiento/data/services/license_clock_guard.dart';
import 'package:ventas_express/features/licenciamiento/data/services/license_clock_watermark_service.dart';

class _FakePathProviderPlatform extends Fake
    with MockPlatformInterfaceMixin
    implements PathProviderPlatform {
  _FakePathProviderPlatform(this.docsPath);

  final String docsPath;

  @override
  Future<String?> getApplicationDocumentsPath() async => docsPath;
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel deviceChannel = MethodChannel('ventas_express/device');

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(deviceChannel, null);
  });

  Future<void> cleanupDb(DatabaseHelper dbHelper) async {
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
  }

  test(
    'DeviceFingerprintService.currentFingerprint genera hash estable',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(deviceChannel, (MethodCall call) async {
            if (call.method == 'androidId') {
              return 'android-id-123';
            }
            return null;
          });

      final service = DeviceFingerprintService();
      final first = await service.currentFingerprint();
      final second = await service.currentFingerprint();

      expect(first, isNotNull);
      expect(first, startsWith('android-sha256:'));
      expect(first, second);
    },
  );

  test(
    'DeviceFingerprintService.currentFingerprint cambia con androidId distinto',
    () async {
      var value = 'id-A';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(deviceChannel, (MethodCall call) async {
            return value;
          });

      final service = DeviceFingerprintService();
      final a = await service.currentFingerprint();
      value = 'id-B';
      final b = await service.currentFingerprint();

      expect(a, isNot(equals(b)));
    },
  );

  test('LicenseClockWatermarkService guarda y lee max timestamp', () async {
    final docsDir = Directory(
      p.join(
        Directory.systemTemp.path,
        've_docs_${DateTime.now().microsecondsSinceEpoch}',
      ),
    );
    await docsDir.create(recursive: true);

    final oldPlatform = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _FakePathProviderPlatform(docsDir.path);

    final dbHelper = DatabaseHelper(
      databaseName:
          'test_license_clock_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    await dbHelper.database;

    final service = LicenseClockWatermarkService(dbHelper: dbHelper);
    final ts = DateTime.utc(2026, 5, 21, 12, 0, 0);
    await service.updateAllTimestamps(ts);

    final max = await service.readMaxTimestamp();
    expect(max, isNotNull);
    expect(max!.toUtc(), equals(ts));

    await cleanupDb(dbHelper);
    await docsDir.delete(recursive: true);
    PathProviderPlatform.instance = oldPlatform;
  });

  test('LicenseClockGuard detecta retroceso de reloj', () {
    final guard = LicenseClockGuard();
    final t1 = DateTime.utc(2026, 5, 21, 10);
    final t2 = DateTime.utc(2026, 5, 21, 9);
    expect(guard.hasRollback(t1), isFalse);
    expect(guard.hasRollback(t2), isTrue);
  });
}
