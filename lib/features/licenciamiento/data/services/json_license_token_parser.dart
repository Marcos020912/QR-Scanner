import 'dart:convert';
import 'dart:typed_data';

import '../../domain/entities/license_token.dart';
import '../../domain/services/license_token_parser.dart';
import '../models/license_token_model.dart';

class JsonLicenseTokenParser implements LicenseTokenParser {
  static final RegExp _legacyCodePattern = RegExp(r'^[A-Z2-7-]+-[A-F0-9]{8}$');
  static final RegExp _base32DataPattern = RegExp(r'^[A-Z2-7]+$');

  @override
  LicenseToken parse(String rawLicense) {
    final raw = rawLicense.trim();
    if (raw.isEmpty) {
      throw const FormatException('La licencia está vacía.');
    }

    final normalized = raw.replaceAll(' ', '').toUpperCase();
    if (_legacyCodePattern.hasMatch(normalized)) {
      return _parseLegacyLicense(normalized);
    }

    final payload = _extractPayload(raw);
    final decoded = jsonDecode(payload);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Formato de licencia inválido.');
    }

    return LicenseTokenModel.fromJson(decoded);
  }

  String _extractPayload(String raw) {
    if (raw.startsWith('{')) {
      return raw;
    }

    if (raw.startsWith('VXL1:')) {
      return utf8.decode(base64Decode(base64.normalize(raw.substring(5))));
    }

    return utf8.decode(base64Decode(base64.normalize(raw)));
  }

  LicenseTokenModel _parseLegacyLicense(String normalizedCode) {
    final parts = normalizedCode.split('-');
    if (parts.length < 2) {
      throw const FormatException('Formato legacy de licencia inválido.');
    }

    final providedSignature = parts.last;
    final signedPayload = parts.sublist(0, parts.length - 1).join();

    if (!_base32DataPattern.hasMatch(signedPayload)) {
      throw const FormatException(
        'Payload Base32 inválido en licencia legacy.',
      );
    }

    final payloadBytes = _decodeBase32(signedPayload);
    if (payloadBytes.length < 25) {
      throw const FormatException('Datos incompletos en licencia legacy.');
    }

    final buffer = ByteData.sublistView(payloadBytes);
    final createdAtSeconds = buffer.getUint32(16, Endian.big);
    final expiresAtSeconds = buffer.getUint32(20, Endian.big);
    final idLen = payloadBytes[24];
    final required = 25 + idLen;
    if (idLen == 0 || payloadBytes.length < required) {
      throw const FormatException(
        'Identificador de negocio inválido en licencia legacy.',
      );
    }

    final businessId = utf8.decode(payloadBytes.sublist(25, required));
    final issuedAt = DateTime.fromMillisecondsSinceEpoch(
      createdAtSeconds * 1000,
      isUtc: true,
    );
    final validUntil = DateTime.fromMillisecondsSinceEpoch(
      expiresAtSeconds * 1000,
      isUtc: true,
    );

    return LicenseTokenModel(
      licenseId: 'LEGACY-$providedSignature',
      businessId: businessId,
      deviceBinding: 'LEGACY-NO-BINDING',
      plan: 'legacy',
      enabledModules: const <String>['ventas', 'inventario', 'reportes'],
      issuedAt: issuedAt,
      validUntil: validUntil,
      nonce: signedPayload.substring(
        0,
        signedPayload.length > 16 ? 16 : signedPayload.length,
      ),
      signature: providedSignature,
      algorithm: 'LEGACY-HMAC-SHA256-8HEX',
      signedPayload: signedPayload,
      providedSignature: providedSignature,
    );
  }

  Uint8List _decodeBase32(String input) {
    const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
    final output = <int>[];
    var buffer = 0;
    var bitsLeft = 0;

    for (final char in input.split('')) {
      final index = alphabet.indexOf(char);
      if (index == -1) {
        throw const FormatException('Caracter inválido en Base32 de licencia.');
      }

      buffer = (buffer << 5) | index;
      bitsLeft += 5;

      if (bitsLeft >= 8) {
        output.add((buffer >> (bitsLeft - 8)) & 0xFF);
        bitsLeft -= 8;
      }
    }

    return Uint8List.fromList(output);
  }
}
