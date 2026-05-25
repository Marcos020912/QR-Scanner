import '../../domain/entities/license_token.dart';

class LicenseTokenModel extends LicenseToken {
  const LicenseTokenModel({
    required super.licenseId,
    required super.businessId,
    required super.deviceBinding,
    required super.plan,
    required super.enabledModules,
    required super.issuedAt,
    required super.validUntil,
    required super.nonce,
    required super.signature,
    required super.algorithm,
    this.signedPayload,
    this.providedSignature,
  });

  final String? signedPayload;
  final String? providedSignature;

  factory LicenseTokenModel.fromJson(Map<String, dynamic> json) {
    return LicenseTokenModel(
      licenseId: json['license_id'] as String,
      businessId: json['business_id'] as String,
      deviceBinding: json['device_binding'] as String,
      plan: json['plan'] as String,
      enabledModules: (json['features'] as List<dynamic>).cast<String>(),
      issuedAt: DateTime.parse(json['issued_at'] as String).toUtc(),
      validUntil: DateTime.parse(json['valid_until'] as String).toUtc(),
      nonce: json['nonce'] as String,
      signature: json['signature'] as String,
      algorithm: json['alg'] as String,
      signedPayload: json['signed_payload'] as String?,
      providedSignature: json['provided_signature'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'license_id': licenseId,
      'business_id': businessId,
      'device_binding': deviceBinding,
      'plan': plan,
      'features': enabledModules,
      'issued_at': issuedAt.toIso8601String(),
      'valid_until': validUntil.toIso8601String(),
      'nonce': nonce,
      'signature': signature,
      'alg': algorithm,
      'signed_payload': signedPayload,
      'provided_signature': providedSignature,
    };
  }
}
