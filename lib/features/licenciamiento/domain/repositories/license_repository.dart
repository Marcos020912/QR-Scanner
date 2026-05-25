import '../entities/license_token.dart';
import '../entities/license_validation_result.dart';

abstract class LicenseRepository {
  Future<LicenseToken?> getActiveLicense();

  Future<void> saveImportedLicense(LicenseToken token);

  Future<LicenseValidationResult> validateActiveLicense();
}
