import 'package:flutter/material.dart';

import '../../../shared/widgets/brand_logo.dart';
import '../data/services/local_auth_service.dart';
import '../domain/entities/auth_user.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    required this.authService,
    required this.onAuthenticated,
    this.businessId,
    super.key,
  });

  final LocalAuthService authService;
  final ValueChanged<AuthUser> onAuthenticated;
  final String? businessId;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _adminUsernameController = TextEditingController(
    text: 'admin',
  );
  final TextEditingController _adminNameController = TextEditingController();
  final TextEditingController _adminPasswordController =
      TextEditingController();
  final TextEditingController _adminConfirmPasswordController =
      TextEditingController();

  late bool _setupMode;
  bool _isSubmitting = false;
  bool _obscureLoginPassword = true;
  bool _obscureAdminPassword = true;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _setupMode = !widget.authService.hasAdmin;
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _adminUsernameController.dispose();
    _adminNameController.dispose();
    _adminPasswordController.dispose();
    _adminConfirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    if (username.isEmpty || password.isEmpty) {
      setState(() => _errorText = 'Usuario y contraseña son obligatorios.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    try {
      final user = await widget.authService.authenticate(
        username: username,
        password: password,
      );

      if (!mounted) {
        return;
      }

      if (user == null) {
        setState(() => _errorText = 'Credenciales inválidas.');
        return;
      }

      widget.onAuthenticated(user);
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _submitAdminSetup() async {
    final username = _adminUsernameController.text.trim();
    final name = _adminNameController.text.trim();
    final password = _adminPasswordController.text.trim();
    final confirm = _adminConfirmPasswordController.text.trim();

    if (username.isEmpty || name.isEmpty) {
      setState(
        () =>
            _errorText = 'Usuario y nombre del administrador son obligatorios.',
      );
      return;
    }
    if (password.length < 4) {
      setState(
        () => _errorText = 'La contraseña debe tener al menos 4 caracteres.',
      );
      return;
    }
    if (password != confirm) {
      setState(() => _errorText = 'Las contraseñas no coinciden.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    try {
      final created = await widget.authService.createInitialAdmin(
        username: username,
        name: name,
        password: password,
      );
      if (!mounted) {
        return;
      }
      if (!created) {
        setState(
          () => _errorText =
              'No se pudo crear el administrador. Revisa que no exista otro admin.',
        );
        return;
      }

      _usernameController.text = username;
      _passwordController.clear();
      setState(() {
        _setupMode = false;
        _errorText = null;
      });
      _showMessage('Administrador creado. Inicia sesión para continuar.');
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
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
    final subtitle = widget.businessId == null
        ? 'Licencia activa. Acceso obligatorio para continuar.'
        : 'Licencia activa para negocio ${widget.businessId}.';

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
              Theme.of(context).colorScheme.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Card(
                  elevation: 3,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const Center(
                          child: BrandLogo(
                            height: 70,
                            semanticLabel: 'Ventas Express',
                            showAppName: true,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          _setupMode ? 'Crear administrador' : 'Iniciar sesión',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _setupMode
                              ? 'No existe administrador. Crea el super admin inicial para proteger la app.'
                              : subtitle,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 18),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          child: _setupMode
                              ? _buildAdminSetupForm(context)
                              : _buildLoginForm(context),
                        ),
                        if (_errorText != null) ...<Widget>[
                          const SizedBox(height: 12),
                          Text(
                            _errorText!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoginForm(BuildContext context) {
    return Column(
      key: const ValueKey<String>('login-form'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextField(
          controller: _usernameController,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Usuario',
            prefixIcon: Icon(Icons.person_outline),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _passwordController,
          obscureText: _obscureLoginPassword,
          onSubmitted: (_) => _isSubmitting ? null : _submitLogin(),
          decoration: InputDecoration(
            labelText: 'Contraseña',
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              tooltip: _obscureLoginPassword ? 'Mostrar' : 'Ocultar',
              onPressed: () {
                setState(() {
                  _obscureLoginPassword = !_obscureLoginPassword;
                });
              },
              icon: Icon(
                _obscureLoginPassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: _isSubmitting ? null : _submitLogin,
          icon: _isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.login),
          label: const Text('Entrar'),
        ),
      ],
    );
  }

  Widget _buildAdminSetupForm(BuildContext context) {
    return Column(
      key: const ValueKey<String>('admin-setup-form'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextField(
          controller: _adminUsernameController,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Usuario admin',
            prefixIcon: Icon(Icons.admin_panel_settings_outlined),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _adminNameController,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Nombre visible',
            prefixIcon: Icon(Icons.badge_outlined),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _adminPasswordController,
          obscureText: _obscureAdminPassword,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: 'Contraseña',
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              tooltip: _obscureAdminPassword ? 'Mostrar' : 'Ocultar',
              onPressed: () {
                setState(() {
                  _obscureAdminPassword = !_obscureAdminPassword;
                });
              },
              icon: Icon(
                _obscureAdminPassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _adminConfirmPasswordController,
          obscureText: _obscureAdminPassword,
          onSubmitted: (_) => _isSubmitting ? null : _submitAdminSetup(),
          decoration: const InputDecoration(
            labelText: 'Confirmar contraseña',
            prefixIcon: Icon(Icons.verified_user_outlined),
          ),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: _isSubmitting ? null : _submitAdminSetup,
          icon: _isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.shield_outlined),
          label: const Text('Crear administrador'),
        ),
      ],
    );
  }
}
