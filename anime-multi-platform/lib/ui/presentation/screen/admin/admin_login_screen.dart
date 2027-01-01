import 'package:anime_multi_platform/app/admin/admin_controller.dart';
import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/widgets/app_checkbox_tile.dart';
import 'package:anime_multi_platform/shared/widgets/remote_aware_text_field.dart';
import 'package:anime_multi_platform/ui/data/models/admin/admin_models.dart';
import 'package:anime_multi_platform/ui/data/models/qr/qr_login_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../widgets/auth/auth_form_scaffold.dart';
import '../../widgets/qr/qr_login_panel.dart';

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key, this.embedded = false});

  /// Se muestra dentro de la pestaña Administración del Home.
  final bool embedded;

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _rememberMe = true;
  bool _submitting = false;
  bool _qrMode = false;
  String? _localError;

  void _setQrMode(bool value) {
    if (_qrMode == value) {
      return;
    }
    context.read<AdminController>().clearError();
    setState(() {
      _qrMode = value;
      _localError = null;
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final controller = context.read<AdminController>();
      if (controller.bootstrap == null && !controller.restoring) {
        controller.refreshBootstrap();
      }
    });
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) {
      return;
    }
    final username = _username.text.trim();
    final password = _password.text;
    if (username.isEmpty || password.isEmpty) {
      setState(() => _localError = 'Escribe tu usuario y tu contraseña.');
      return;
    }
    setState(() {
      _localError = null;
      _submitting = true;
    });
    final controller = context.read<AdminController>();
    await controller.login(
      username: username,
      password: password,
      rememberMe: _rememberMe,
    );
    if (!mounted) {
      return;
    }
    setState(() => _submitting = false);
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminController>();
    final error = _localError ?? admin.error;
    final busy = _submitting || admin.busy;
    final registrationOpen = admin.bootstrap?.primaryRegistrationOpen ?? false;

    return AuthFormScaffold(
      embedded: widget.embedded,
      badge: 'ADMINISTRACIÓN',
      title: _qrMode ? 'Acceso de administración con QR' : 'Acceso de administración',
      subtitle: _qrMode
          ? 'Muestra el código en esta pantalla y autorízalo desde otro dispositivo con una sesión de administrador en AnimeDB (app o web).'
          : 'Gestiona el catálogo, los archivos y las cuentas de administrador de AnimeDB.',
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton(
                onPressed: () => context.push('/admin/forgot-password'),
                child: const Text('¿Olvidaste tu contraseña?'),
              ),
              TextButton(
                onPressed: () => context.push('/admin/reset-password'),
                child: const Text('Tengo un token de restablecimiento'),
              ),
            ],
          ),
          if (registrationOpen) ...[
            const Divider(height: 24),
            TextButton.icon(
              onPressed: () => context.push('/admin/register'),
              icon: const Icon(Icons.person_add_alt_1, size: 18),
              label: const Text('Crear administrador principal'),
            ),
          ],
        ],
      ),
      children: _qrMode
          ? _buildQrMode(context)
          : _buildPasswordMode(context, error, busy),
    );
  }

  List<Widget> _buildPasswordMode(
    BuildContext context,
    String? error,
    bool busy,
  ) {
    return [
      if (error != null) AuthBanner(message: error),
      const AuthFieldLabel('Usuario'),
      RemoteAwareTextField(
        controller: _username,
        autofocus: true,
        keyboardType: TextInputType.text,
        decoration: authInputDecoration(
          context,
          hintText: 'Tu usuario de administrador',
          icon: Icons.person_outline,
        ),
      ),
      const SizedBox(height: 14),
      const AuthFieldLabel('Contraseña'),
      RemoteAwareTextField(
        controller: _password,
        obscureText: true,
        keyboardType: TextInputType.visiblePassword,
        decoration: authInputDecoration(
          context,
          hintText: 'Tu contraseña',
          icon: Icons.lock_outline,
        ),
        onSubmitted: (_) => _submit(),
      ),
      const SizedBox(height: 10),
      AppCheckboxTile(
        value: _rememberMe,
        onChanged: (value) => setState(() => _rememberMe = value),
        label: 'Mantener la sesión iniciada',
        expand: true,
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: 50,
        child: FilledButton.icon(
          onPressed: busy ? null : _submit,
          icon: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.login_rounded),
          label: const Text('Entrar al panel'),
        ),
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(child: Divider(color: context.palette.border)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'o',
              style: TextStyle(
                color: context.palette.textSecondary,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(child: Divider(color: context.palette.border)),
        ],
      ),
      const SizedBox(height: 16),
      OutlinedButton.icon(
        onPressed: busy ? null : () => _setQrMode(true),
        icon: const Icon(Icons.qr_code_2),
        label: const Text('Iniciar sesión con QR'),
      ),
    ];
  }

  List<Widget> _buildQrMode(BuildContext context) {
    return [
      AppCheckboxTile(
        value: _rememberMe,
        onChanged: (value) => setState(() => _rememberMe = value),
        label: 'Mantener la sesión iniciada en este dispositivo',
        expand: true,
      ),
      const SizedBox(height: 10),
      QrLoginPanel<AdminSession>(
        kind: QrLoginKind.admin,
        rememberMe: _rememberMe,
        start: () => context.read<AdminRepository>().startQrLogin(
          rememberMe: _rememberMe,
        ),
        poll: (ticket) =>
            context.read<AdminRepository>().pollQrLogin(ticket),
        onConfirmed: (session) =>
            context.read<AdminController>().completeQrLogin(session),
        onUsePassword: () => _setQrMode(false),
      ),
    ];
  }
}
