import 'package:anime_multi_platform/app/account/account_controller.dart';
import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/widgets/remote_aware_text_field.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../widgets/auth/auth_form_scaffold.dart';

class AccountLoginScreen extends StatefulWidget {
  const AccountLoginScreen({super.key, this.redirectTo});

  final String? redirectTo;

  @override
  State<AccountLoginScreen> createState() => _AccountLoginScreenState();
}

class _AccountLoginScreenState extends State<AccountLoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _rememberMe = true;
  bool _submitting = false;
  String? _localError;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) {
      return;
    }
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _localError = 'Escribe tu correo y tu contraseña.';
      });
      return;
    }
    setState(() {
      _localError = null;
      _submitting = true;
    });
    final controller = context.read<AccountController>();
    final ok = await controller.login(
      email: email,
      password: password,
      rememberMe: _rememberMe,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _submitting = false;
    });
    if (ok) {
      final target = widget.redirectTo;
      context.go(
          "/"
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountController>();
    final error = _localError ?? account.error;

    return AuthFormScaffold(
      activeBack: true,
      badge: 'CUENTA',
      title: 'Iniciar sesión',
      subtitle: 'Guarda tus favoritos, valoraciones, progreso e historial en el servidor.',
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '¿Aún no tienes cuenta?',
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 13,
                ),
              ),
              TextButton(
                onPressed: () => context.push('/account/register'),
                child: const Text('Crear una cuenta'),
              ),
            ],
          ),
        ],
      ),
      children: [
        if (error != null) AuthBanner(message: error),
        const AuthFieldLabel('Correo electrónico'),
        RemoteAwareTextField(
          controller: _email,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          decoration: authInputDecoration(
            context,
            hintText: 'tu@correo.com',
            icon: Icons.mail_outline,
          ),
          onSubmitted: (_) {},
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
        _RememberMeTile(
          value: _rememberMe,
          onChanged: (value) => setState(() => _rememberMe = value),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 50,
          child: FilledButton.icon(
            onPressed: _submitting || account.busy ? null : _submit,
            icon: _submitting || account.busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.login),
            label: const Text('Entrar'),
          ),
        ),
      ],
    );
  }
}

class _RememberMeTile extends StatelessWidget {
  const _RememberMeTile({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 24,
                height: 24,
                child: Checkbox(
                  value: value,
                  onChanged: (next) => onChanged(next ?? false),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Mantener la sesión iniciada',
                style: TextStyle(
                  color: context.palette.textPrimary,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
