import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/license_token_model.dart';
import 'license_clock_watermark_service.dart';

class LocalLicenseStore {
  LocalLicenseStore({LicenseClockWatermarkService? watermark})
    : _watermark = watermark ?? LicenseClockWatermarkService();

  static const String _activeLicenseKey = 've_active_license_json';
  static const String _trustedClockKey = 've_last_trusted_utc';

  final LicenseClockWatermarkService _watermark;

  Future<LicenseTokenModel?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_activeLicenseKey);
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      return LicenseTokenModel.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<void> save(LicenseTokenModel token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_activeLicenseKey, jsonEncode(token.toJson()));
    await _watermark.updateAllTimestamps(DateTime.now().toUtc());
  }

  Future<DateTime?> loadLastTrustedWallClock() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_trustedClockKey);
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }

    try {
      return DateTime.parse(raw).toUtc();
    } catch (_) {
      return null;
    }
  }

  Future<void> saveLastTrustedWallClock(DateTime valueUtc) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_trustedClockKey, valueUtc.toUtc().toIso8601String());
  }
}
