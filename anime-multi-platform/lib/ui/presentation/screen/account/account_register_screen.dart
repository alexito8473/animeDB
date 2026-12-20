import 'package:anime_multi_platform/app/account/account_controller.dart';
import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/widgets/remote_aware_text_field.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../widgets/auth/auth_form_scaffold.dart';

class AccountRegisterScreen extends StatefulWidget {
  const AccountRegisterScreen({super.key});

  @override
  State<AccountRegisterScreen> createState() => _AccountRegisterScreenState();
}

class _AccountRegisterScreenState extends State<AccountRegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  bool _rememberMe = true;
  bool _submitting = false;
  String? _localError;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _repeat.dispose();
    super.dispose();
  }

  String? _validate() {
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      return 'Escribe un correo electrónico válido.';
    }
    if (_password.text.length < 12) {
      return 'La contraseña debe tener al menos 12 caracteres.';
    }
    if (_password.text != _repeat.text) {
      return 'Las contraseñas no coinciden.';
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
      });
      return;
    }
    setState(() {
      _localError = null;
      _submitting = true;
    });
    final controller = context.read<AccountController>();
    final ok = await controller.register(
      email: _email.text.trim(),
      password: _password.text,
      name: _name.text.trim(),
      rememberMe: _rememberMe,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _submitting = false;
    });
    if (ok) {
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountController>();
    final error = _localError ?? account.error;
    final busy = _submitting || account.busy;

    return AuthFormScaffold(
      activeBack: true,
      badge: 'CUENTA',
      title: 'Crear cuenta',
      subtitle: 'Tu cuenta guarda favoritos, valoraciones, progreso e historial. La contraseña debe tener 12 caracteres o más.',
      footer: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '¿Ya tienes cuenta?',
            style: TextStyle(
              color: context.palette.textSecondary,
              fontSize: 13,
            ),
          ),
          TextButton(
            onPressed: () => context.go('/account/login'),
            child: const Text('Iniciar sesión'),
          ),
        ],
      ),
      children: [
        if (error != null) AuthBanner(message: error),
        const AuthFieldLabel('Nombre (opcional)'),
        RemoteAwareTextField(
          controller: _name,
          autofocus: true,
          decoration: authInputDecoration(
            context,
            hintText: 'Cómo quieres que te llamemos',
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
            hintText: 'tu@correo.com',
            icon: Icons.mail_outline,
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
            hintText: 'Mínimo 12 caracteres',
            icon: Icons.lock_outline,
          ),
        ),
        const SizedBox(height: 14),
        const AuthFieldLabel('Repite la contraseña'),
        RemoteAwareTextField(
          controller: _repeat,
          obscureText: true,
          keyboardType: TextInputType.visiblePassword,
          decoration: authInputDecoration(
            context,
            hintText: 'Vuelve a escribirla',
            icon: Icons.lock_reset_outlined,
          ),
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
                : const Icon(Icons.person_add_alt_1),
            label: const Text('Registrarme'),
          ),
        ),
      ],
    );
  }
}
