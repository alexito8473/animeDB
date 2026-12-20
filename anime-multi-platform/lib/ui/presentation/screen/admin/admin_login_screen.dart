import 'package:anime_multi_platform/app/admin/admin_controller.dart';
import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/widgets/remote_aware_text_field.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../widgets/auth/auth_form_scaffold.dart';

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _rememberMe = true;
  bool _submitting = false;
  String? _localError;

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
    final ok = await controller.login(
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
      badge: 'ADMINISTRACIÓN',
      title: 'Acceso de administración',
      subtitle: 'Gestiona el catálogo, los archivos y las cuentas de administrador de AnimeDB.',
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
          const Divider(height: 24),
          TextButton.icon(
            onPressed: () => context.go('/account/login'),
            icon: const Icon(Icons.person_outline, size: 18),
            label: const Text('Soy usuario: ir al acceso de cuenta'),
          ),
        ],
      ),
      children: [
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
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _rememberMe = !_rememberMe),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Checkbox(
                    value: _rememberMe,
                    onChanged: (next) =>
                        setState(() => _rememberMe = next ?? false),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Mantener la sesión iniciada',
                    style: TextStyle(
                      color: context.palette.textPrimary,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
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
      ],
    );
  }
}
