import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ventas_express/features/licenciamiento/data/services/json_license_token_parser.dart';

void main() {
  group('JsonLicenseTokenParser', () {
    final parser = JsonLicenseTokenParser();

    test('parsea licencia en JSON plano', () {
      const raw =
          '{"license_id":"L-1","business_id":"BIZ-1","device_binding":"DEV-1","plan":"pro","features":["ventas","inventario"],"issued_at":"2026-05-14T00:00:00Z","valid_until":"2027-05-14T00:00:00Z","nonce":"N-1","signature":"abc123","alg":"Ed25519"}';

      final token = parser.parse(raw);

      expect(token.licenseId, 'L-1');
      expect(token.businessId, 'BIZ-1');
      expect(token.enabledModules, <String>['ventas', 'inventario']);
    });

    test('parsea licencia con prefijo VXL1 en base64', () {
      const jsonLicense =
          '{"license_id":"L-2","business_id":"BIZ-2","device_binding":"DEV-2","plan":"basic","features":["ventas"],"issued_at":"2026-05-14T00:00:00Z","valid_until":"2026-12-14T00:00:00Z","nonce":"N-2","signature":"xyz987","alg":"Ed25519"}';
      final encoded = base64Encode(utf8.encode(jsonLicense));

      final token = parser.parse('VXL1:$encoded');

      expect(token.licenseId, 'L-2');
      expect(token.plan, 'basic');
      expect(token.enabledModules, <String>['ventas']);
    });

    test('falla si la licencia está vacía', () {
      expect(() => parser.parse('   '), throwsA(isA<FormatException>()));
    });

    test('parsea licencia legacy con formato segmentado', () {
      const legacy =
          'XING6-2RUBV-BA7NU-IXMDF-LMJUM-JU653-6ENIL-HZRAG-KBZGK-ZBQGM-3B12856F';

      final token = parser.parse(legacy);

      expect(token.businessId, 'Pred03');
      expect(token.algorithm, 'LEGACY-HMAC-SHA256-8HEX');
    });
  });
}
