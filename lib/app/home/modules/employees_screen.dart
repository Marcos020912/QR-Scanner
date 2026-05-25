import 'package:flutter/material.dart';

import '../../../features/auth/domain/entities/auth_user.dart';
import '../app_data_controller.dart';
import '../app_module.dart';

class EmployeesScreen extends StatefulWidget {
  const EmployeesScreen({
    required this.controller,
    required this.currentUser,
    super.key,
  });

  final AppDataController controller;
  final AuthUser currentUser;

  @override
  State<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends State<EmployeesScreen> {
  Future<void> _openCreateWorkerDialog() async {
    final result = await showDialog<_WorkerFormResult>(
      context: context,
      builder: (_) => const _WorkerFormDialog(title: 'Nuevo trabajador'),
    );

    if (!mounted || result == null) {
      return;
    }

    final ok = widget.controller.addWorker(
      username: result.username,
      name: result.name,
      password: result.password,
      permissions: result.permissions,
    );
    _showMessage(ok ? 'Trabajador creado.' : 'No se pudo crear.');
  }

  Future<void> _openEditWorkerDialog(WorkerItem worker) async {
    if (worker.isAdmin && !widget.currentUser.isAdmin) {
      _showMessage(
        'Solo el super admin puede modificar su usuario o contraseña.',
      );
      return;
    }

    final result = await showDialog<_WorkerFormResult>(
      context: context,
      builder: (_) => _WorkerFormDialog(
        title: worker.isAdmin ? 'Editar administrador' : 'Editar trabajador',
        worker: worker,
      ),
    );

    if (!mounted || result == null) {
      return;
    }

    final ok = widget.controller.updateWorker(
      workerId: worker.id,
      username: result.username,
      name: result.name,
      password: result.password,
      permissions: result.permissions,
    );
    _showMessage(ok ? 'Trabajador actualizado.' : 'No se pudo actualizar.');
  }

  Future<void> _confirmDeleteWorker(WorkerItem worker) async {
    if (worker.isAdmin) {
      _showMessage('El administrador principal no se puede eliminar.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Eliminar trabajador'),
        content: Text(
          '¿Seguro que deseas eliminar a "${worker.name}"? Esta acción no se puede deshacer.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) {
      return;
    }

    final ok = widget.controller.deleteWorker(worker.id);
    _showMessage(ok ? 'Trabajador eliminado.' : 'No se pudo eliminar.');
  }

  void _showMessage(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final workers = widget.controller.workers;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton(
        onPressed: _openCreateWorkerDialog,
        tooltip: 'Nuevo trabajador',
        child: const Icon(Icons.add),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text('Trabajadores', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Toca una tarjeta para editar usuario, nombre, permisos y contraseña. Las contraseñas se guardan hasheadas; el super admin siempre tiene todos los accesos.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          if (workers.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text('Aún no hay trabajadores registrados.'),
              ),
            ),
          ...workers.map((WorkerItem worker) {
            final canEditWorker = !worker.isAdmin || widget.currentUser.isAdmin;
            return Card(
              child: ListTile(
                enabled: canEditWorker,
                onTap: canEditWorker
                    ? () => _openEditWorkerDialog(worker)
                    : null,
                title: Row(
                  children: <Widget>[
                    Expanded(child: Text(worker.name)),
                    if (worker.isAdmin)
                      const Chip(
                        label: Text('Super admin'),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('@${worker.username}'),
                      const SizedBox(height: 6),
                      if (worker.isAdmin)
                        const Text('Acceso completo no modificable.')
                      else if (worker.permissions.isEmpty)
                        const Text('Sin permisos asignados.')
                      else
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: worker.permissions
                              .map(
                                (String permissionKey) => Chip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(
                                    _permissionLabelFor(permissionKey),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                    ],
                  ),
                ),
                trailing: worker.isAdmin
                    ? null
                    : IconButton(
                        tooltip: 'Eliminar trabajador',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _confirmDeleteWorker(worker),
                      ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _WorkerFormDialog extends StatefulWidget {
  const _WorkerFormDialog({required this.title, this.worker});

  final String title;
  final WorkerItem? worker;

  @override
  State<_WorkerFormDialog> createState() => _WorkerFormDialogState();
}

class _WorkerFormDialogState extends State<_WorkerFormDialog> {
  late final TextEditingController _usernameController;
  late final TextEditingController _nameController;
  late final TextEditingController _passwordController;
  late final Set<String> _selectedPermissions;
  bool _obscurePassword = true;
  String? _errorText;

  bool get _isAdmin => widget.worker?.isAdmin ?? false;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(
      text: widget.worker?.username ?? '',
    );
    _nameController = TextEditingController(text: widget.worker?.name ?? '');
    _passwordController = TextEditingController();
    _selectedPermissions = widget.worker == null
        ? <String>{AppModule.pos.name, AppModule.caja.name}
        : widget.worker!.permissions.toSet();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _nameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _togglePermission(String permissionKey, bool? enabled) {
    setState(() {
      if (enabled ?? false) {
        _selectedPermissions.add(permissionKey);
      } else {
        _selectedPermissions.remove(permissionKey);
      }
    });
  }

  void _submit() {
    final username = _usernameController.text.trim();
    final name = _nameController.text.trim();
    final password = _passwordController.text.trim();
    final permissions = _isAdmin
        ? <String>[]
        : (_selectedPermissions.toList()..sort());

    if (username.isEmpty) {
      setState(() => _errorText = 'El usuario es obligatorio.');
      return;
    }
    if (name.isEmpty) {
      setState(() => _errorText = 'El nombre es obligatorio.');
      return;
    }
    if (widget.worker == null && password.length < 4) {
      setState(
        () => _errorText = 'La contraseña debe tener al menos 4 caracteres.',
      );
      return;
    }
    if (widget.worker != null && password.isNotEmpty && password.length < 4) {
      setState(
        () => _errorText =
            'La nueva contraseña debe tener al menos 4 caracteres.',
      );
      return;
    }

    Navigator.of(context).pop(
      _WorkerFormResult(
        username: username,
        name: name,
        password: password,
        permissions: permissions,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  widget.title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: Scrollbar(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                  children: <Widget>[
                    TextField(
                      controller: _usernameController,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Usuario'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _nameController,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Nombre'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: widget.worker == null
                            ? 'Contraseña'
                            : 'Nueva contraseña (opcional)',
                        helperText: widget.worker == null
                            ? null
                            : 'Déjala vacía para conservar la contraseña actual.',
                        suffixIcon: IconButton(
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility
                                : Icons.visibility_off,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_isAdmin)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(12),
                          child: Text(
                            'Super admin: tiene todos los permisos y no se puede limitar ni eliminar.',
                          ),
                        ),
                      )
                    else
                      ..._kPermissionGroups.map(
                        (_PermissionGroup group) => _PermissionGroupSection(
                          group: group,
                          selectedPermissions: _selectedPermissions,
                          onChanged: _togglePermission,
                        ),
                      ),
                    if (_errorText != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        _errorText!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _submit,
                    child: Text(widget.worker == null ? 'Crear' : 'Guardar'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionGroupSection extends StatelessWidget {
  const _PermissionGroupSection({
    required this.group,
    required this.selectedPermissions,
    required this.onChanged,
  });

  final _PermissionGroup group;
  final Set<String> selectedPermissions;
  final void Function(String permissionKey, bool? enabled) onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Text(
            group.title,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        ...group.options.map(
          (_PermissionOption option) => CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            secondary: Icon(option.icon),
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(option.label),
            value: selectedPermissions.contains(option.key),
            onChanged: (bool? enabled) => onChanged(option.key, enabled),
          ),
        ),
      ],
    );
  }
}

class _WorkerFormResult {
  const _WorkerFormResult({
    required this.username,
    required this.name,
    required this.password,
    required this.permissions,
  });

  final String username;
  final String name;
  final String password;
  final List<String> permissions;
}

class _PermissionGroup {
  const _PermissionGroup({required this.title, required this.options});

  final String title;
  final List<_PermissionOption> options;
}

class _PermissionOption {
  const _PermissionOption({
    required this.key,
    required this.label,
    required this.icon,
  });

  final String key;
  final String label;
  final IconData icon;
}

final List<_PermissionGroup> _kPermissionGroups = <_PermissionGroup>[
  _PermissionGroup(
    title: 'Permisos administrativos',
    options: _buildPermissionOptions(kAdministrativePermissionModules),
  ),
  _PermissionGroup(
    title: 'Permisos operativos',
    options: _buildPermissionOptions(kOperationalPermissionModules),
  ),
];

final Map<String, String> _kPermissionLabels = <String, String>{
  for (final _PermissionGroup group in _kPermissionGroups)
    for (final _PermissionOption option in group.options)
      option.key: option.label,
};

List<_PermissionOption> _buildPermissionOptions(Iterable<AppModule> modules) {
  return modules
      .map((AppModule module) {
        final meta = moduleMeta(module);
        return _PermissionOption(
          key: module.name,
          label: meta.title,
          icon: meta.icon,
        );
      })
      .toList(growable: false);
}

String _permissionLabelFor(String permissionKey) {
  return _kPermissionLabels[permissionKey] ?? permissionKey;
}
