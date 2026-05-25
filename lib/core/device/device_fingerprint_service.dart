import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

class DeviceFingerprintService {
  static const MethodChannel _channel = MethodChannel('ventas_express/device');

  Future<String?> currentFingerprint() async {
    try {
      final androidId = await _channel.invokeMethod<String>('androidId');
      final normalized = androidId?.trim();
      if (normalized == null || normalized.isEmpty) {
        return null;
      }

      final digest = sha256.convert(
        utf8.encode('ventas_express_android:$normalized'),
      );
      return 'android-sha256:${digest.toString()}';
    } catch (_) {
      return null;
    }
  }
}
