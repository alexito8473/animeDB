import 'package:anime_multi_platform/app/account/account_controller.dart';
import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/widgets/remote_aware_text_field.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../widgets/auth/auth_form_scaffold.dart';

/// Cambio de contraseña del usuario, tanto obligatorio como voluntario.
class AccountChangePasswordScreen extends StatefulWidget {
  const AccountChangePasswordScreen({super.key});

  @override
  State<AccountChangePasswordScreen> createState() =>
      _AccountChangePasswordScreenState();
}

class _AccountChangePasswordScreenState
    extends State<AccountChangePasswordScreen> {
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
    final controller = context.read<AccountController>();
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
      context.go('/account');
    }
  }

  Future<void> _logout() async {
    await context.read<AccountController>().logout();
    if (mounted) {
      context.go('/');
    }
  }

  void _back() {
    if (!context.canPop()) {
      context.go('/');
      return;
    }
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountController>();
    final session = account.session;
    final error = _localError ?? account.error;
    final busy = _submitting || account.busy;
    final forced = account.mustChangePassword;

    return AuthFormScaffold(
      activeBack: !forced,
      badge: 'CUENTA',
      title: forced ? 'Cambia tu contraseña temporal' : 'Cambiar contraseña',
      subtitle: forced
          ? 'Por seguridad, antes de continuar debes sustituir la contraseña temporal por una propia.'
          : 'Actualiza la contraseña de tu cuenta de usuario.',
      footer: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        children: [
          if (!forced)
            TextButton.icon(
              onPressed: _back,
              icon: const Icon(Icons.arrow_back, size: 18),
              label: const Text('Volver a mi cuenta'),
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
                    session.displayName.isEmpty
                        ? 'U'
                        : session.displayName[0].toUpperCase(),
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
                        session.email,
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
          keyboardTitle: 'Contraseña actual',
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
          keyboardTitle: 'Contraseña nueva',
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
          keyboardTitle: 'Repite la contraseña nueva',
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
