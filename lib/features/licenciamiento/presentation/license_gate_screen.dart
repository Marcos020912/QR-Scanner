import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/device/device_fingerprint_service.dart';
import '../../../shared/widgets/brand_logo.dart';
import '../data/repositories/local_license_repository.dart';
import '../data/services/json_license_token_parser.dart';
import '../data/services/license_signature_verifier.dart';
import '../data/services/local_license_store.dart';
import '../domain/entities/license_validation_result.dart';
import '../domain/usecases/activate_pasted_license_use_case.dart';
import '../domain/usecases/validate_active_license_use_case.dart';
import 'widgets/license_state_card.dart';

class _DeviceFingerprintCard extends StatelessWidget {
  const _DeviceFingerprintCard({required this.fingerprint});

  final String? fingerprint;

  @override
  Widget build(BuildContext context) {
    final value = fingerprint?.trim();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Huella del dispositivo',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            SelectableText(
              value == null || value.isEmpty
                  ? 'No disponible en este entorno.'
                  : value,
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: value == null || value.isEmpty
                    ? null
                    : () async {
                        await Clipboard.setData(ClipboardData(text: value));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Huella copiada.')),
                          );
                        }
                      },
                icon: const Icon(Icons.copy),
                label: const Text('Copiar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LicenseGateScreen extends StatefulWidget {
  const LicenseGateScreen({this.onLicenseActivated, super.key});

  final VoidCallback? onLicenseActivated;

  @override
  State<LicenseGateScreen> createState() => _LicenseGateScreenState();
}

class _LicenseGateScreenState extends State<LicenseGateScreen> {
  late final LocalLicenseRepository _repository;
  late final ValidateActiveLicenseUseCase _validate;
  late final ActivatePastedLicenseUseCase _activate;
  final TextEditingController _licenseController = TextEditingController();

  LicenseValidationResult? _result;
  String? _deviceFingerprint;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _repository = LocalLicenseRepository(
      store: LocalLicenseStore(),
      signatureVerifier: Ed25519LicenseSignatureVerifier(),
      deviceFingerprintProvider: DeviceFingerprintService().currentFingerprint,
    );

    _validate = ValidateActiveLicenseUseCase(_repository);
    _activate = ActivatePastedLicenseUseCase(
      _repository,
      JsonLicenseTokenParser(),
    );

    _load();
  }

  @override
  void dispose() {
    _licenseController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final result = await _validate();
    final fingerprint = await DeviceFingerprintService().currentFingerprint();
    if (!mounted) {
      return;
    }

    setState(() {
      _result = result;
      _deviceFingerprint = fingerprint;
    });
  }

  Future<void> _activateFromPaste() async {
    final rawLicense = _licenseController.text;
    if (rawLicense.trim().isEmpty) {
      _showMessage('Pega una licencia antes de validar.');
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    try {
      final result = await _activate(rawLicense);
      if (!mounted) {
        return;
      }

      setState(() {
        _result = result;
      });

      if (result.isValid) {
        _showMessage('Licencia activada correctamente.');
        widget.onLicenseActivated?.call();
      } else {
        _showMessage(result.message ?? 'Licencia inválida.');
      }
    } on FormatException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('No se pudo procesar la licencia pegada.');
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BrandLogo(height: 30, semanticLabel: 'Ventas Express'),
      ),
      body: _result == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Center(
                    child: BrandLogo(
                      height: 72,
                      semanticLabel: 'Ventas Express',
                      showAppName: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Estado de licencia',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  LicenseStateCard(result: _result!),
                  const SizedBox(height: 12),
                  _DeviceFingerprintCard(fingerprint: _deviceFingerprint),
                  const SizedBox(height: 20),
                  Text(
                    'Activar licencia pegada',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Pega aquí la licencia (JSON o texto VXL) para validarla y activarla.',
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _licenseController,
                    minLines: 6,
                    maxLines: 10,
                    textInputAction: TextInputAction.newline,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: 'Pega aquí la licencia...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _isProcessing ? null : _activateFromPaste,
                      child: _isProcessing
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Validar y activar licencia'),
                    ),
                  ),
                  if (_result?.isValid == true &&
                      widget.onLicenseActivated != null) ...<Widget>[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: widget.onLicenseActivated,
                        child: const Text('Continuar'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    'La licencia Ed25519 se verifica localmente con clave pública; la clave privada nunca debe estar dentro de la APK.',
                  ),
                ],
              ),
            ),
    );
  }
}
