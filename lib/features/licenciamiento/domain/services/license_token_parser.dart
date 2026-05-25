import '../entities/license_token.dart';

abstract class LicenseTokenParser {
  LicenseToken parse(String rawLicense);
}
