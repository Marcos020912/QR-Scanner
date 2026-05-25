import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ventas_express/app/app.dart';
import 'package:ventas_express/core/db/database_helper.dart';

void main() {
  sqfliteFfiInit();
  TestWidgetsFlutterBinding.ensureInitialized();

  const deviceChannel = MethodChannel('ventas_express/device');

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(deviceChannel, (MethodCall call) async {
          if (call.method == 'androidId') {
            return 'test-android-id';
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(deviceChannel, null);
  });

  testWidgets('app starts and shows license state title', (
    WidgetTester tester,
  ) async {
    final dbHelper = DatabaseHelper(databaseName: 'test_ventas_express.db');
    await tester.pumpWidget(VentasExpressApp(dbHelper: dbHelper));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pumpAndSettle();

    expect(find.text('Estado de licencia'), findsOneWidget);

    await dbHelper.close();
  });
}
