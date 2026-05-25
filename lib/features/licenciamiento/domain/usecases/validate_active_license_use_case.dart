import '../entities/license_validation_result.dart';
import '../repositories/license_repository.dart';

class ValidateActiveLicenseUseCase {
  const ValidateActiveLicenseUseCase(this._repository);

  final LicenseRepository _repository;

  Future<LicenseValidationResult> call() {
    return _repository.validateActiveLicense();
  }
}
