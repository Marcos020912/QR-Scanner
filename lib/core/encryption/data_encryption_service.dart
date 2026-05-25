import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

typedef DeviceFingerprintProvider = Future<String?> Function();

class DataEncryptionService {
  DataEncryptionService({
    DeviceFingerprintProvider? fingerprintProvider,
    Uint8List? encryptionKey,
  }) : _fingerprintProvider = fingerprintProvider,
       _encryptionKey = encryptionKey;

  final DeviceFingerprintProvider? _fingerprintProvider;
  final Uint8List? _encryptionKey;
  SecretKey? _cachedKey;

  static const String _fixedSalt = 'ventas-express-field-encryption-salt-v1';
  static const int _pbkdf2Iterations = 50000;

  Future<SecretKey> _deriveKey() async {
    final cached = _cachedKey;
    if (cached != null) {
      return cached;
    }
    if (_encryptionKey != null) {
      final key = SecretKey(_encryptionKey);
      _cachedKey = key;
      return key;
    }
    if (_fingerprintProvider == null) {
      throw StateError(
        'No device fingerprint provider available for key derivation.',
      );
    }

    final fingerprint = await _fingerprintProvider();
    if (fingerprint == null || fingerprint.isEmpty) {
      throw StateError(
        'Device fingerprint is not available for key derivation.',
      );
    }

    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: _pbkdf2Iterations,
      bits: 256,
    );

    _cachedKey = await pbkdf2.deriveKey(
      secretKey: SecretKey(fingerprint.codeUnits),
      nonce: _fixedSalt.codeUnits,
    );
    return _cachedKey!;
  }

  Future<String> encrypt(String plaintext) async {
    if (plaintext.isEmpty) return '';

    final key = await _deriveKey();
    final algorithm = AesGcm.with256bits();

    final box = await algorithm.encrypt(
      plaintext.codeUnits,
      secretKey: key,
    );

    final combined = Uint8List.fromList(
      box.nonce + box.mac.bytes + box.cipherText,
    );
    return base64Encode(combined);
  }

  Future<String> decrypt(String encoded) async {
    if (encoded.isEmpty) return '';

    final key = await _deriveKey();
    final algorithm = AesGcm.with256bits();

    final combined = base64Decode(encoded);
    if (combined.length < 28) {
      throw FormatException('Invalid encrypted data length.');
    }
    final nonce = combined.sublist(0, 12);
    final mac = combined.sublist(12, 28);
    final cipherText = combined.sublist(28);

    final box = SecretBox(cipherText, nonce: nonce, mac: Mac(mac));
    final decrypted = await algorithm.decrypt(box, secretKey: key);

    return String.fromCharCodes(decrypted);
  }
}
