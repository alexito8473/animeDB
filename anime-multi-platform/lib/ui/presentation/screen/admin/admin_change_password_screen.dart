import 'package:anime_multi_platform/app/admin/admin_controller.dart';
import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/widgets/remote_aware_text_field.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../widgets/auth/auth_form_scaffold.dart';

class AdminChangePasswordScreen extends StatefulWidget {
  const AdminChangePasswordScreen({super.key});

  @override
  State<AdminChangePasswordScreen> createState() =>
      _AdminChangePasswordScreenState();
}

class _AdminChangePasswordScreenState extends State<AdminChangePasswordScreen> {
  final _current = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirm = TextEditingController();
  bool _submitting = false;
  String? _localError;
  String? _success;

  @override
  void dispose() {
    _current.dispose();
    _newPassword.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) {
      return;
    }
    if (_current.text.isEmpty) {
      setState(() {
        _success = null;
        _localError = 'Escribe tu contraseña actual.';
      });
      return;
    }
    if (_newPassword.text.length < 12) {
      setState(() {
        _success = null;
        _localError = 'La contraseña nueva debe tener al menos 12 caracteres.';
      });
      return;
    }
    if (_newPassword.text != _confirm.text) {
      setState(() {
        _success = null;
        _localError = 'Las dos contraseñas nuevas no coinciden.';
      });
      return;
    }
    setState(() {
      _submitting = true;
      _localError = null;
      _success = null;
    });
    final controller = context.read<AdminController>();
    final wasForced = controller.mustChangePassword;
    final ok = await controller.changePassword(
      currentPassword: _current.text,
      newPassword: _newPassword.text,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _submitting = false;
      if (ok) {
        _current.clear();
        _newPassword.clear();
        _confirm.clear();
        if (!wasForced) {
          _success =
              'Contraseña actualizada. Las demás sesiones se han cerrado.';
        }
      } else {
        _localError = controller.error;
      }
    });
    if (ok && wasForced) {
      context.go('/admin');
    }
  }

  Future<void> _logout() async {
    await context.read<AdminController>().logout();
    if (mounted) {
      context.go('/admin/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminController>();
    final session = admin.session;
    final error = _localError ?? admin.error;
    final busy = _submitting || admin.busy;

    return AuthFormScaffold(
      badge: 'ADMINISTRACIÓN',
      title: admin.mustChangePassword
          ? 'Cambia tu contraseña temporal'
          : 'Cambiar contraseña',
      subtitle: admin.mustChangePassword
          ? 'Por seguridad, antes de entrar al panel debes sustituir la contraseña temporal por una propia.'
          : 'Actualiza la contraseña de tu cuenta de administrador.',
      footer: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        children: [
          if (!admin.mustChangePassword)
            TextButton.icon(
              onPressed: () => context.go('/admin'),
              icon: const Icon(Icons.arrow_back, size: 18),
              label: const Text('Volver al panel'),
            ),
          TextButton.icon(
            onPressed: busy ? null : _logout,
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('Cerrar sesión'),
          ),
        ],
      ),
      children: [
        if (error != null) AuthBanner(message: error),
        if (_success != null) AuthBanner(message: _success!, isError: false),
        if (session != null) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: context.palette.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.palette.border),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: context.palette.accentSoft,
                  child: Text(
                    session.username.isEmpty
                        ? 'A'
                        : session.username[0].toUpperCase(),
                    style: TextStyle(
                      color: context.palette.accent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        session.displayName,
                        style: TextStyle(
                          color: context.palette.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${session.username} · ${session.roleName}',
                        style: TextStyle(
                          color: context.palette.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        const AuthFieldLabel('Contraseña actual'),
        RemoteAwareTextField(
          controller: _current,
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.visiblePassword,
          decoration: authInputDecoration(
            context,
            hintText: 'Contraseña actual',
            icon: Icons.lock_outline,
          ),
        ),
        const SizedBox(height: 14),
        const AuthFieldLabel('Contraseña nueva'),
        RemoteAwareTextField(
          controller: _newPassword,
          obscureText: true,
          keyboardType: TextInputType.visiblePassword,
          decoration: authInputDecoration(
            context,
            hintText: 'Mínimo 12 caracteres',
            icon: Icons.lock_reset_outlined,
          ),
        ),
        const SizedBox(height: 14),
        const AuthFieldLabel('Repite la contraseña nueva'),
        RemoteAwareTextField(
          controller: _confirm,
          obscureText: true,
          keyboardType: TextInputType.visiblePassword,
          decoration: authInputDecoration(
            context,
            hintText: 'Vuelve a escribirla',
            icon: Icons.lock_reset_outlined,
          ),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 18),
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
                : const Icon(Icons.check_rounded),
            label: const Text('Guardar contraseña'),
          ),
        ),
      ],
    );
  }
}
