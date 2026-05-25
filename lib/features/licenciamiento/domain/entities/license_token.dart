class LicenseToken {
  const LicenseToken({
    required this.licenseId,
    required this.businessId,
    required this.deviceBinding,
    required this.plan,
    required this.enabledModules,
    required this.issuedAt,
    required this.validUntil,
    required this.nonce,
    required this.signature,
    required this.algorithm,
  });

  final String licenseId;
  final String businessId;
  final String deviceBinding;
  final String plan;
  final List<String> enabledModules;
  final DateTime issuedAt;
  final DateTime validUntil;
  final String nonce;
  final String signature;
  final String algorithm;
}
