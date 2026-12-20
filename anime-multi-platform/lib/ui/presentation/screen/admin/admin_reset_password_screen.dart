import 'package:anime_multi_platform/core/utils/error_messages.dart';
import 'package:anime_multi_platform/shared/widgets/remote_aware_text_field.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../widgets/auth/auth_form_scaffold.dart';

class AdminResetPasswordScreen extends StatefulWidget {
  const AdminResetPasswordScreen({super.key, this.initialToken});

  final String? initialToken;

  @override
  State<AdminResetPasswordScreen> createState() =>
      _AdminResetPasswordScreenState();
}

class _AdminResetPasswordScreenState extends State<AdminResetPasswordScreen> {
  late final TextEditingController _token;
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _submitting = false;
  bool _done = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _token = TextEditingController(text: widget.initialToken?.trim() ?? '');
  }

  @override
  void dispose() {
    _token.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) {
      return;
    }
    if (_token.text.trim().isEmpty) {
      setState(
        () => _error =
            'El enlace no incluye un token válido. Solicita uno nuevo.',
      );
      return;
    }
    if (_password.text.length < 12) {
      setState(
        () => _error = 'La contraseña debe tener al menos 12 caracteres.',
      );
      return;
    }
    if (_password.text != _confirm.text) {
      setState(() => _error = 'Las dos contraseñas no coinciden.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await context.read<AdminRepository>().resetPassword(
        token: _token.text,
        newPassword: _password.text,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _submitting = false;
        _done = true;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _submitting = false;
        _error =
            '${messageFromError(error)} Si el problema continúa, solicita un enlace nuevo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthFormScaffold(
      badge: 'ADMINISTRACIÓN',
      title: 'Nueva contraseña',
      subtitle: 'Pega el token que recibiste por correo y elige una contraseña de al menos 12 caracteres.',
      footer: Center(
        child: TextButton(
          onPressed: () => context.go('/admin/login'),
          child: const Text('Volver al inicio de sesión'),
        ),
      ),
      children: [
        if (_error != null) AuthBanner(message: _error!),
        if (_done) ...[
          const AuthBanner(
            message:
                'Contraseña actualizada. Ya puedes iniciar sesión con ella.',
            isError: false,
          ),
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: () => context.go('/admin/login'),
              icon: const Icon(Icons.login_rounded),
              label: const Text('Iniciar sesión'),
            ),
          ),
        ] else ...[
          const AuthFieldLabel('Token de restablecimiento'),
          RemoteAwareTextField(
            controller: _token,
            autofocus: widget.initialToken == null,
            decoration: authInputDecoration(
              context,
              hintText: 'Token recibido por correo',
              icon: Icons.vpn_key_outlined,
            ),
          ),
          const SizedBox(height: 14),
          const AuthFieldLabel('Contraseña nueva'),
          RemoteAwareTextField(
            controller: _password,
            obscureText: true,
            keyboardType: TextInputType.visiblePassword,
            decoration: authInputDecoration(
              context,
              hintText: 'Mínimo 12 caracteres',
              icon: Icons.lock_outline,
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
              onPressed: _submitting ? null : _submit,
              icon: _submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded),
              label: const Text('Cambiar contraseña'),
            ),
          ),
        ],
      ],
    );
  }
}
