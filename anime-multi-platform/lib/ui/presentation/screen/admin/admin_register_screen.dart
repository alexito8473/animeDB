import 'package:anime_multi_platform/app/admin/admin_controller.dart';
import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/widgets/remote_aware_text_field.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../widgets/auth/auth_form_scaffold.dart';

/// Autorregistro del administrador principal mediante el token de bootstrap.
class AdminRegisterScreen extends StatefulWidget {
  const AdminRegisterScreen({super.key});

  @override
  State<AdminRegisterScreen> createState() => _AdminRegisterScreenState();
}

class _AdminRegisterScreenState extends State<AdminRegisterScreen> {
  final _token = TextEditingController();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _displayName = TextEditingController();
  bool _submitting = false;
  bool _copied = false;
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
    _token.dispose();
    _username.dispose();
    _email.dispose();
    _displayName.dispose();
    super.dispose();
  }

  String? _validate() {
    if (_token.text.trim().isEmpty) {
      return 'Escribe el token de autorregistro.';
    }
    final username = _username.text.trim();
    if (username.length < 3 || username.length > 60) {
      return 'El usuario debe tener entre 3 y 60 caracteres.';
    }
    if (!RegExp(r'^[a-zA-Z0-9._-]+$').hasMatch(username)) {
      return 'El usuario solo admite letras, números, puntos, guiones y guiones bajos.';
    }
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      return 'Escribe un correo electrónico válido.';
    }
    return null;
  }

  Future<void> _submit() async {
    if (_submitting) {
      return;
    }
    final problem = _validate();
    if (problem != null) {
      setState(() {
        _localError = problem;
        _copied = false;
      });
      return;
    }
    setState(() {
      _localError = null;
      _submitting = true;
      _copied = false;
    });
    final controller = context.read<AdminController>();
    final ok = await controller.registerPrimary(
      token: _token.text,
      username: _username.text,
      email: _email.text,
      displayName: _displayName.text,
    );
    if (!mounted) {
      return;
    }
    setState(() => _submitting = false);
    if (ok) {
      _token.clear();
    }
  }

  Future<void> _copyPassword(String password) async {
    await Clipboard.setData(ClipboardData(text: password));
    if (!mounted) {
      return;
    }
    setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminController>();
    final bootstrap = admin.bootstrap;
    final error = _localError ?? admin.error;
    final busy = _submitting || admin.busy;
    final result = admin.lastOneTimePassword;

    if (result != null) {
      return AuthFormScaffold(
        badge: 'ADMINISTRACIÓN',
        title: 'Administrador principal creado',
        subtitle: 'Guarda esta contraseña temporal: no se volverá a mostrar. La necesitarás para iniciar sesión y cambiarla.',
        children: [
          const AuthBanner(
            message:
                'Cuenta de administrador principal registrada correctamente.',
            isError: false,
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.palette.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.palette.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Usuario',
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  admin.session?.username ?? _username.text.trim(),
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Contraseña temporal',
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  result,
                  style: TextStyle(
                    color: context.palette.accent,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => _copyPassword(result),
                  icon: Icon(_copied ? Icons.check : Icons.copy, size: 18),
                  label: Text(_copied ? 'Copiada' : 'Copiar contraseña'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: () => context.go('/admin/login'),
              icon: const Icon(Icons.login_rounded),
              label: const Text('Ir a iniciar sesión'),
            ),
          ),
        ],
      );
    }

    if (bootstrap != null && !bootstrap.primaryRegistrationOpen) {
      return AuthFormScaffold(
        badge: 'ADMINISTRACIÓN',
        title: 'Autorregistro cerrado',
        subtitle: 'El administrador principal ya está registrado o el autorregistro está desactivado. Pide a otro administrador que te cree una cuenta.',
        children: [
          const AuthBanner(
            message: 'Este servidor no admite crear el administrador principal desde aquí.',
          ),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: () => context.go('/admin/login'),
              icon: const Icon(Icons.login_rounded),
              label: const Text('Ir a iniciar sesión'),
            ),
          ),
        ],
      );
    }

    return AuthFormScaffold(
      badge: 'ADMINISTRACIÓN',
      title: 'Crear administrador principal',
      subtitle: 'Usa el token de autorregistro que aparece en la configuración de arranque del servidor.',
      footer: Center(
        child: TextButton(
          onPressed: () => context.go('/admin/login'),
          child: const Text('Ya tengo cuenta: iniciar sesión'),
        ),
      ),
      children: [
        if (error != null) AuthBanner(message: error),
        const AuthFieldLabel('Token de autorregistro'),
        RemoteAwareTextField(
          controller: _token,
          autofocus: true,
          decoration: authInputDecoration(
            context,
            hintText: 'Token del archivo de arranque',
            icon: Icons.vpn_key_outlined,
          ),
        ),
        const SizedBox(height: 14),
        const AuthFieldLabel('Usuario'),
        RemoteAwareTextField(
          controller: _username,
          decoration: authInputDecoration(
            context,
            hintText: 'admin.principal',
            icon: Icons.person_outline,
          ),
        ),
        const SizedBox(height: 14),
        const AuthFieldLabel('Correo electrónico'),
        RemoteAwareTextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: authInputDecoration(
            context,
            hintText: 'admin@ejemplo.com',
            icon: Icons.mail_outline,
          ),
        ),
        const SizedBox(height: 14),
        const AuthFieldLabel('Nombre visible (opcional)'),
        RemoteAwareTextField(
          controller: _displayName,
          decoration: authInputDecoration(
            context,
            hintText: 'Nombre del administrador',
            icon: Icons.badge_outlined,
          ),
        ),
        const SizedBox(height: 20),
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
                : const Icon(Icons.person_add_alt_1),
            label: const Text('Registrar administrador'),
          ),
        ),
      ],
    );
  }
}
