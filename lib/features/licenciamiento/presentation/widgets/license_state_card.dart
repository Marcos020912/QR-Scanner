import 'package:flutter/material.dart';

import '../../domain/entities/license_validation_result.dart';

class LicenseStateCard extends StatelessWidget {
  const LicenseStateCard({required this.result, super.key});

  final LicenseValidationResult result;

  @override
  Widget build(BuildContext context) {
    final valid = result.isValid;
    final color = valid ? Colors.green : Colors.red;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              valid ? 'Licencia activa' : 'Licencia inválida',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(color: color),
            ),
            const SizedBox(height: 8),
            Text(result.message ?? 'Sin detalles.'),
            if (result.validUntil != null) ...<Widget>[
              const SizedBox(height: 8),
              Text('Válida hasta: ${result.validUntil!.toLocal()}'),
            ],
          ],
        ),
      ),
    );
  }
}
