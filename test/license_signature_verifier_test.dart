import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ventas_express/features/licenciamiento/data/models/license_token_model.dart';
import 'package:ventas_express/features/licenciamiento/data/services/json_license_token_parser.dart';
import 'package:ventas_express/features/licenciamiento/data/services/license_signature_verifier.dart';

void main() {
  group('Ed25519LicenseSignatureVerifier', () {
    test('valida firma Ed25519 real con payload canónico', () async {
      final algorithm = Ed25519();
      final keyPair = await algorithm.newKeyPairFromSeed(
        List<int>.generate(32, (int index) => index + 1),
      );
      final publicKey = await keyPair.extractPublicKey();

      final unsignedToken = LicenseTokenModel(
        licenseId: 'L-ED-1',
        businessId: 'BIZ-1',
        deviceBinding: 'unbound',
        plan: 'pro',
        enabledModules: const <String>['ventas', 'inventario'],
        issuedAt: DateTime.utc(2026, 5, 20),
        validUntil: DateTime.utc(2027, 5, 20),
        nonce: 'nonce-1',
        signature: '',
        algorithm: 'Ed25519',
      );
      final payload = canonicalLicensePayload(unsignedToken);
      final signature = await algorithm.sign(
        utf8.encode(payload),
        keyPair: keyPair,
      );
      final token = LicenseTokenModel(
        licenseId: unsignedToken.licenseId,
        businessId: unsignedToken.businessId,
        deviceBinding: unsignedToken.deviceBinding,
        plan: unsignedToken.plan,
        enabledModules: unsignedToken.enabledModules,
        issuedAt: unsignedToken.issuedAt,
        validUntil: unsignedToken.validUntil,
        nonce: unsignedToken.nonce,
        signature: base64UrlEncode(signature.bytes),
        algorithm: 'Ed25519',
      );

      final verifier = Ed25519LicenseSignatureVerifier(
        publicKeyBytes: publicKey.bytes,
      );

      expect(await verifier.verify(token), isTrue);
    });

    test('rechaza firma Ed25519 modificada', () async {
      final algorithm = Ed25519();
      final keyPair = await algorithm.newKeyPairFromSeed(
        List<int>.generate(32, (int index) => index + 3),
      );
      final publicKey = await keyPair.extractPublicKey();
      final token = LicenseTokenModel(
        licenseId: 'L-ED-2',
        businessId: 'BIZ-2',
        deviceBinding: 'unbound',
        plan: 'pro',
        enabledModules: const <String>['ventas'],
        issuedAt: DateTime.utc(2026, 5, 20),
        validUntil: DateTime.utc(2027, 5, 20),
        nonce: 'nonce-2',
        signature: base64UrlEncode(List<int>.filled(64, 1)),
        algorithm: 'Ed25519',
      );
      final verifier = Ed25519LicenseSignatureVerifier(
        publicKeyBytes: publicKey.bytes,
      );

      expect(await verifier.verify(token), isFalse);
    });
  });

  group('compatibilidad legacy', () {
    final parser = JsonLicenseTokenParser();
    final verifier = Ed25519LicenseSignatureVerifier();

    test('valida firma legacy correcta', () async {
      const legacy =
          'XING6-2RUBV-BA7NU-IXMDF-LMJUM-JU653-6ENIL-HZRAG-KBZGK-ZBQGM-3B12856F';

      final token = parser.parse(legacy);
      final isValid = await verifier.verify(token as LicenseTokenModel);

      expect(isValid, isTrue);
    });

    test('rechaza firma legacy modificada', () async {
      const legacy =
          'XING6-2RUBV-BA7NU-IXMDF-LMJUM-JU653-6ENIL-HZRAG-KBZGK-ZBQGM-3B12856E';

      final token = parser.parse(legacy);
      final isValid = await verifier.verify(token as LicenseTokenModel);

      expect(isValid, isFalse);
    });
  });
}
