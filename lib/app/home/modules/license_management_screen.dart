import 'package:flutter/material.dart';

class LicenseManagementScreen extends StatelessWidget {
  const LicenseManagementScreen({required this.onReopenLicenseGate, super.key});

  final VoidCallback onReopenLicenseGate;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text(
          'Licenciamiento',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 10),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'La activacion de licencia se realiza por texto pegado en la pantalla de licenciamiento.',
            ),
          ),
        ),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: onReopenLicenseGate,
          child: const Text('Abrir pantalla de licencia'),
        ),
      ],
    );
  }
}
