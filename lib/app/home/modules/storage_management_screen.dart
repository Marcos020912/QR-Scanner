import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../app_data_controller.dart';
import '../../../core/db/database_helper.dart';

class StorageManagementScreen extends StatefulWidget {
  const StorageManagementScreen({required this.controller, super.key});

  final AppDataController controller;

  @override
  State<StorageManagementScreen> createState() =>
      _StorageManagementScreenState();
}

class _StorageManagementScreenState extends State<StorageManagementScreen> {
  final TextEditingController _restorePathController = TextEditingController();
  bool _isBusy = false;
  DateTime _purgeStart = DateTime.now();
  DateTime _purgeEnd = DateTime.now();
  String? _lastBackupPath;

  @override
  void dispose() {
    _restorePathController.dispose();
    super.dispose();
  }

  Future<void> _createBackup() async {
    setState(() => _isBusy = true);
    final path = await widget.controller.createBackup();
    if (!mounted) {
      return;
    }
    setState(() {
      _isBusy = false;
      _lastBackupPath = path;
    });
    _showMessage(
      path == null
          ? 'No se pudo crear el backup.'
          : 'Backup creado correctamente.',
    );
  }

  Future<void> _pickBackupFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: <String>['vxb'],
      allowMultiple: false,
    );
    if (!mounted || result == null || result.files.isEmpty) {
      return;
    }
    final path = result.files.single.path;
    if (path != null) {
      _restorePathController.text = path;
    }
  }

  Future<void> _restoreBackup() async {
    final path = _restorePathController.text.trim();
    if (path.isEmpty) {
      _showMessage('Ingresa la ruta del archivo backup.');
      return;
    }

    setState(() => _isBusy = true);
    final validation = await widget.controller.validateBackup(path);
    if (!mounted) {
      setState(() => _isBusy = false);
      return;
    }

    if (!validation.isValid) {
      setState(() => _isBusy = false);
      _showValidationErrors(validation);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Restaurar backup'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Esta accion reemplazara la informacion local actual. ¿Deseas continuar?',
            ),
            const SizedBox(height: 12),
            if (validation.backupTimestamp != null)
              Text('Creado: ${validation.backupTimestamp}'),
            if (validation.backupAppVersion != null)
              Text('Version app: ${validation.backupAppVersion}'),
            if (validation.backupSchemaVersion != null)
              Text('Schema: v${validation.backupSchemaVersion}'),
            const SizedBox(height: 4),
            const Text(
              'Hash: valido ✓',
              style: TextStyle(color: Colors.green),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Restaurar'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) {
      setState(() => _isBusy = false);
      return;
    }

    final ok = await widget.controller.restoreBackupFromPath(path);
    if (!mounted) {
      setState(() => _isBusy = false);
      return;
    }
    setState(() => _isBusy = false);
    _showMessage(ok ? 'Backup restaurado.' : 'No se pudo restaurar.');
  }

  void _showValidationErrors(BackupValidationResult validation) {
    final errors = validation.errors;
    showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Backup invalido'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: errors
              .map(
                (e) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('• $e'),
                ),
              )
              .toList(),
        ),
        actions: <Widget>[
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickPurgeDate({required bool isStart}) async {
    final initial = isStart ? _purgeStart : _purgeEnd;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (!mounted || picked == null) {
      return;
    }
    setState(() {
      if (isStart) {
        _purgeStart = picked;
        if (_purgeEnd.isBefore(_purgeStart)) {
          _purgeEnd = _purgeStart;
        }
      } else {
        _purgeEnd = picked;
        if (_purgeEnd.isBefore(_purgeStart)) {
          _purgeStart = _purgeEnd;
        }
      }
    });
  }

  Future<void> _purgeData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Purgar data operativa'),
        content: Text(
          'Se eliminarán ventas, compras, entregas, movimientos de caja, cambios de divisas y trazas entre ${_formatDate(_purgeStart)} y ${_formatDate(_purgeEnd)}.\n\nNo se eliminarán usuarios, productos ni proveedores. ¿Continuar?',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Purgar'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) {
      return;
    }

    final removed = widget.controller.purgeOperationalData(
      startDate: _purgeStart,
      endDate: _purgeEnd,
    );
    _showMessage('Purga completada. Registros eliminados: $removed.');
  }

  void _showMessage(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text(
          'Gestión de almacenamiento',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(
          'Herramientas locales de backup, restauración y purga operativa. Acceso exclusivo del super admin.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        _BackupCard(
          isBusy: _isBusy,
          lastBackupPath: _lastBackupPath,
          onCreateBackup: _createBackup,
        ),
        const SizedBox(height: 12),
        _RestoreCard(
          isBusy: _isBusy,
          pathController: _restorePathController,
          onPickFile: _pickBackupFile,
          onRestore: _restoreBackup,
        ),
        const SizedBox(height: 12),
        _PurgeCard(
          startDate: _purgeStart,
          endDate: _purgeEnd,
          onPickStart: () => _pickPurgeDate(isStart: true),
          onPickEnd: () => _pickPurgeDate(isStart: false),
          onPurge: _purgeData,
        ),
      ],
    );
  }
}

class _BackupCard extends StatelessWidget {
  const _BackupCard({
    required this.isBusy,
    required this.lastBackupPath,
    required this.onCreateBackup,
  });

  final bool isBusy;
  final String? lastBackupPath;
  final VoidCallback onCreateBackup;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Hacer backup',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            const Text(
              'Crea un archivo .vxb con una copia completa de la data local actual.',
            ),
            if (lastBackupPath != null) ...<Widget>[
              const SizedBox(height: 8),
              SelectableText('Último backup: $lastBackupPath'),
            ],
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: isBusy ? null : onCreateBackup,
                icon: const Icon(Icons.backup_outlined),
                label: const Text('Hacer backup'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RestoreCard extends StatelessWidget {
  const _RestoreCard({
    required this.isBusy,
    required this.pathController,
    required this.onPickFile,
    required this.onRestore,
  });

  final bool isBusy;
  final TextEditingController pathController;
  final VoidCallback onPickFile;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Restaurar backup',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            const Text('Selecciona o pega la ruta del archivo .vxb.'),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: pathController,
                    decoration: const InputDecoration(
                      labelText: 'Ruta del archivo backup',
                      hintText: '/storage/emulated/0/Download/...',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: isBusy ? null : onPickFile,
                  icon: const Icon(Icons.folder_open),
                  tooltip: 'Seleccionar archivo',
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: isBusy ? null : onRestore,
                icon: const Icon(Icons.restore),
                label: const Text('Restaurar backup'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PurgeCard extends StatelessWidget {
  const _PurgeCard({
    required this.startDate,
    required this.endDate,
    required this.onPickStart,
    required this.onPickEnd,
    required this.onPurge,
  });

  final DateTime startDate;
  final DateTime endDate;
  final VoidCallback onPickStart;
  final VoidCallback onPickEnd;
  final VoidCallback onPurge;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Purgar data', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            const Text(
              'Elimina registros operativos dentro del rango seleccionado. Conserva usuarios, productos y proveedores.',
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: onPickStart,
                  icon: const Icon(Icons.date_range),
                  label: Text('Desde: ${_formatDate(startDate)}'),
                ),
                OutlinedButton.icon(
                  onPressed: onPickEnd,
                  icon: const Icon(Icons.date_range),
                  label: Text('Hasta: ${_formatDate(endDate)}'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onPurge,
                icon: const Icon(Icons.delete_sweep_outlined),
                label: const Text('Purgar data'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatDate(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(date.day)}/${two(date.month)}/${date.year}';
}
