import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart'
    show Ed25519, KeyPairType, Signature, SimplePublicKey;

import '../models/license_token_model.dart';

abstract class LicenseSignatureVerifier {
  Future<bool> verify(LicenseTokenModel token);
}

class Ed25519LicenseSignatureVerifier implements LicenseSignatureVerifier {
  Ed25519LicenseSignatureVerifier({
    String? publicKeyBase64,
    List<int>? publicKeyBytes,
    this.allowLegacyCompatibility = true,
  }) : _publicKeyBase64 = publicKeyBase64 ?? _publicKeyFromEnvironment,
       _publicKeyBytes = publicKeyBytes == null
           ? null
           : List<int>.unmodifiable(publicKeyBytes);

  static const String _publicKeyFromEnvironment = String.fromEnvironment(
    'VE_LICENSE_PUBLIC_KEY',
    defaultValue: '',
  );

  static const String _legacySecret =
      'ventas-express-hmac-secret-2025-ultra-secure-change-me';

  final String _publicKeyBase64;
  final List<int>? _publicKeyBytes;
  final bool allowLegacyCompatibility;

  @override
  Future<bool> verify(LicenseTokenModel token) async {
    final algorithm = token.algorithm.trim().toUpperCase();

    if (algorithm == 'ED25519') {
      return _verifyEd25519(token);
    }

    if (allowLegacyCompatibility && algorithm == 'LEGACY-HMAC-SHA256-8HEX') {
      return _verifyLegacy(token);
    }

    return false;
  }

  Future<bool> _verifyEd25519(LicenseTokenModel token) async {
    final publicKeyBytes = _resolvedPublicKeyBytes();
    if (publicKeyBytes == null || publicKeyBytes.length != 32) {
      return false;
    }

    final signatureBytes = _decodeBytes(token.signature);
    if (signatureBytes == null || signatureBytes.length != 64) {
      return false;
    }

    final payload = token.signedPayload ?? canonicalLicensePayload(token);
    final publicKey = SimplePublicKey(
      publicKeyBytes,
      type: KeyPairType.ed25519,
    );
    final signature = Signature(signatureBytes, publicKey: publicKey);

    return Ed25519().verify(utf8.encode(payload), signature: signature);
  }

  bool _verifyLegacy(LicenseTokenModel token) {
    final payload = token.signedPayload;
    final provided = token.providedSignature;
    if (payload == null || provided == null || provided.length != 8) {
      return false;
    }

    final hmac = crypto.Hmac(crypto.sha256, utf8.encode(_legacySecret));
    final digest = hmac.convert(utf8.encode(payload));
    final expected = digest.toString().substring(0, 8).toUpperCase();
    return expected == provided.toUpperCase();
  }

  List<int>? _resolvedPublicKeyBytes() {
    if (_publicKeyBytes != null) {
      return _publicKeyBytes;
    }
    return _decodeBytes(_publicKeyBase64);
  }
}

String canonicalLicensePayload(LicenseTokenModel token) {
  return jsonEncode(<String, Object?>{
    'license_id': token.licenseId,
    'business_id': token.businessId,
    'device_binding': token.deviceBinding,
    'plan': token.plan,
    'features': token.enabledModules,
    'issued_at': token.issuedAt.toUtc().toIso8601String(),
    'valid_until': token.validUntil.toUtc().toIso8601String(),
    'nonce': token.nonce,
  });
}

List<int>? _decodeBytes(String value) {
  final input = value.trim();
  if (input.isEmpty) {
    return null;
  }

  final hexInput = input.startsWith('hex:') ? input.substring(4) : input;
  if (RegExp(r'^[0-9a-fA-F]+$').hasMatch(hexInput) && hexInput.length.isEven) {
    return <int>[
      for (var index = 0; index < hexInput.length; index += 2)
        int.parse(hexInput.substring(index, index + 2), radix: 16),
    ];
  }

  final base64Input = input.startsWith('base64:') ? input.substring(7) : input;
  try {
    return base64Decode(_normalizeBase64(base64Input));
  } catch (_) {
    return null;
  }
}

String _normalizeBase64(String value) {
  var normalized = value.trim().replaceAll('-', '+').replaceAll('_', '/');
  final remainder = normalized.length % 4;
  if (remainder != 0) {
    normalized = normalized.padRight(normalized.length + 4 - remainder, '=');
  }
  return normalized;
}
