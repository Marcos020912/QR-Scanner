import '../value_objects/license_status.dart';

class LicenseValidationResult {
  const LicenseValidationResult({
    required this.status,
    required this.isValid,
    this.message,
    this.licenseId,
    this.businessId,
    this.validUntil,
    this.enabledModules = const <String>[],
  });

  final LicenseStatus status;
  final bool isValid;
  final String? message;
  final String? licenseId;
  final String? businessId;
  final DateTime? validUntil;
  final List<String> enabledModules;

  factory LicenseValidationResult.notFound() {
    return const LicenseValidationResult(
      status: LicenseStatus.notFound,
      isValid: false,
      message: 'No existe licencia activa importada.',
    );
  }

  factory LicenseValidationResult.invalid(
    LicenseStatus status,
    String message,
  ) {
    return LicenseValidationResult(
      status: status,
      isValid: false,
      message: message,
    );
  }
}
