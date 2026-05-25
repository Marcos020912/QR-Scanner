import 'package:flutter/material.dart';

import '../../core/db/database_helper.dart';
import '../../core/device/device_fingerprint_service.dart';
import '../../features/auth/data/services/local_auth_service.dart';
import '../../features/auth/domain/entities/auth_user.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/licenciamiento/data/repositories/local_license_repository.dart';
import '../../features/licenciamiento/data/services/license_signature_verifier.dart';
import '../../features/licenciamiento/data/services/local_license_store.dart';
import '../../features/licenciamiento/domain/entities/license_validation_result.dart';
import '../../features/licenciamiento/domain/usecases/validate_active_license_use_case.dart';
import '../../features/licenciamiento/presentation/license_gate_screen.dart';
import '../home/app_data_controller.dart';
import '../home/app_home_screen.dart';

class AppStartupScreen extends StatefulWidget {
  const AppStartupScreen({
    super.key,
    this.dbHelper,
    this.currentThemeMode = ThemeMode.light,
    this.onToggleThemeMode,
  });

  final DatabaseHelper? dbHelper;
  final ThemeMode currentThemeMode;
  final Future<void> Function()? onToggleThemeMode;

  @override
  State<AppStartupScreen> createState() => _AppStartupScreenState();
}

class _AppStartupScreenState extends State<AppStartupScreen> {
  late final ValidateActiveLicenseUseCase _validateLicense;
  late final AppDataController _dataController;
  late final LocalAuthService _authService;
  LicenseValidationResult? _licenseResult;
  bool _dataReady = false;
  bool _controllerTransferred = false;

  @override
  void initState() {
    super.initState();
    final repository = LocalLicenseRepository(
      store: LocalLicenseStore(),
      signatureVerifier: Ed25519LicenseSignatureVerifier(),
      deviceFingerprintProvider: DeviceFingerprintService().currentFingerprint,
    );
    _validateLicense = ValidateActiveLicenseUseCase(repository);
    _dataController = AppDataController(dbHelper: widget.dbHelper);
    _authService = LocalAuthService(_dataController);
    _checkLicense();
  }

  @override
  void dispose() {
    if (!_controllerTransferred) {
      _dataController.dispose();
    }
    super.dispose();
  }

  Future<void> _checkLicense() async {
    final result = await _validateLicense();
    await _dataController.ready;
    if (!mounted) {
      return;
    }

    setState(() {
      _licenseResult = result;
      _dataReady = true;
    });
  }

  void _handleAuthenticated(AuthUser user) {
    _controllerTransferred = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => AppHomeScreen(
          currentUser: user,
          controller: _dataController,
          currentThemeMode: widget.currentThemeMode,
          onToggleThemeMode: widget.onToggleThemeMode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final result = _licenseResult;
    if (result == null || !_dataReady) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (!result.isValid) {
      return LicenseGateScreen(onLicenseActivated: _checkLicense);
    }

    return LoginScreen(
      authService: _authService,
      onAuthenticated: _handleAuthenticated,
      businessId: result.businessId,
    );
  }
}
