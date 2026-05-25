import '../../domain/entities/license_token.dart';
import '../../domain/entities/license_validation_result.dart';
import '../../domain/repositories/license_repository.dart';
import '../../domain/value_objects/license_status.dart';
import '../models/license_token_model.dart';
import '../services/license_signature_verifier.dart';
import '../services/local_license_store.dart';
import '../services/license_clock_watermark_service.dart';

typedef DeviceFingerprintProvider = Future<String?> Function();

class LocalLicenseRepository implements LicenseRepository {
  LocalLicenseRepository({
    required LocalLicenseStore store,
    required LicenseSignatureVerifier signatureVerifier,
    DeviceFingerprintProvider? deviceFingerprintProvider,
    LicenseClockWatermarkService? clockWatermark,
  }) : _store = store,
       _signatureVerifier = signatureVerifier,
       _deviceFingerprintProvider = deviceFingerprintProvider,
       _clockWatermark = clockWatermark ?? LicenseClockWatermarkService();

  final LocalLicenseStore _store;
  final LicenseSignatureVerifier _signatureVerifier;
  final DeviceFingerprintProvider? _deviceFingerprintProvider;
  final LicenseClockWatermarkService _clockWatermark;

  @override
  Future<LicenseToken?> getActiveLicense() {
    return _store.load();
  }

  @override
  Future<void> saveImportedLicense(LicenseToken token) async {
    final model = token is LicenseTokenModel
        ? token
        : LicenseTokenModel(
            licenseId: token.licenseId,
            businessId: token.businessId,
            deviceBinding: token.deviceBinding,
            plan: token.plan,
            enabledModules: token.enabledModules,
            issuedAt: token.issuedAt,
            validUntil: token.validUntil,
            nonce: token.nonce,
            signature: token.signature,
            algorithm: token.algorithm,
          );

    await _store.save(model);
  }

  @override
  Future<LicenseValidationResult> validateActiveLicense() async {
    final token = await _store.load();
    if (token == null) {
      return LicenseValidationResult.notFound();
    }

    final nowUtc = DateTime.now().toUtc();
    final maxTrusted = await _clockWatermark.readMaxTimestamp();
    if (maxTrusted != null && nowUtc.isBefore(maxTrusted)) {
      return LicenseValidationResult.invalid(
        LicenseStatus.clockRollbackDetected,
        'Se detecto retroceso del reloj del dispositivo.',
      );
    }
    await _clockWatermark.updateAllTimestamps(nowUtc);
    await _store.saveLastTrustedWallClock(nowUtc);

    final isSignatureValid = await _signatureVerifier.verify(token);
    if (!isSignatureValid) {
      return LicenseValidationResult.invalid(
        LicenseStatus.invalidSignature,
        'La firma de la licencia no es válida.',
      );
    }

    final bindingResult = await _validateDeviceBinding(token.deviceBinding);
    if (!bindingResult.isValid) {
      return bindingResult;
    }

    if (nowUtc.isAfter(token.validUntil)) {
      return LicenseValidationResult(
        status: LicenseStatus.expired,
        isValid: false,
        message: 'La licencia está vencida.',
        licenseId: token.licenseId,
        businessId: token.businessId,
        validUntil: token.validUntil,
        enabledModules: token.enabledModules,
      );
    }

    return LicenseValidationResult(
      status: LicenseStatus.valid,
      isValid: true,
      message: 'Licencia válida.',
      licenseId: token.licenseId,
      businessId: token.businessId,
      validUntil: token.validUntil,
      enabledModules: token.enabledModules,
    );
  }

  Future<LicenseValidationResult> _validateDeviceBinding(
    String deviceBinding,
  ) async {
    final normalizedBinding = deviceBinding.trim().toLowerCase();
    if (normalizedBinding.isEmpty ||
        normalizedBinding == '*' ||
        normalizedBinding == 'any' ||
        normalizedBinding == 'unbound' ||
        normalizedBinding == 'legacy-no-binding') {
      return const LicenseValidationResult(
        status: LicenseStatus.valid,
        isValid: true,
      );
    }

    final localFingerprint = await _deviceFingerprintProvider?.call();
    final normalizedLocal = localFingerprint?.trim().toLowerCase();
    if (normalizedLocal == null || normalizedLocal.isEmpty) {
      return LicenseValidationResult.invalid(
        LicenseStatus.invalidBinding,
        'No se pudo obtener la huella del dispositivo para validar la licencia.',
      );
    }

    if (normalizedLocal != normalizedBinding) {
      return LicenseValidationResult.invalid(
        LicenseStatus.invalidBinding,
        'La licencia no corresponde a este dispositivo.',
      );
    }

    return const LicenseValidationResult(
      status: LicenseStatus.valid,
      isValid: true,
    );
  }
}
