import '../entities/license_validation_result.dart';
import '../repositories/license_repository.dart';
import '../services/license_token_parser.dart';

class ActivatePastedLicenseUseCase {
  const ActivatePastedLicenseUseCase(this._repository, this._parser);

  final LicenseRepository _repository;
  final LicenseTokenParser _parser;

  Future<LicenseValidationResult> call(String rawLicense) async {
    final token = _parser.parse(rawLicense);
    await _repository.saveImportedLicense(token);
    return _repository.validateActiveLicense();
  }
}
