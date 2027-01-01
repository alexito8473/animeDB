import 'package:anime_multi_platform/app/account/account_controller.dart';
import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/widgets/app_checkbox_tile.dart';
import 'package:anime_multi_platform/shared/widgets/remote_aware_text_field.dart';
import 'package:anime_multi_platform/ui/data/models/account/account_models.dart';
import 'package:anime_multi_platform/ui/data/models/qr/qr_login_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/account/account_repository.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../widgets/auth/auth_form_scaffold.dart';
import '../../widgets/qr/qr_login_panel.dart';

class AccountLoginScreen extends StatefulWidget {
  const AccountLoginScreen({super.key, this.redirectTo, this.embedded = false});

  final String? redirectTo;

  /// Se muestra dentro de la pestaña Cuenta del Home, sin crear otra página.
  final bool embedded;

  @override
  State<AccountLoginScreen> createState() => _AccountLoginScreenState();
}

class _AccountLoginScreenState extends State<AccountLoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _rememberMe = true;
  bool _submitting = false;
  bool _qrMode = false;
  String? _localError;

  void _setQrMode(bool value) {
    if (_qrMode == value) {
      return;
    }
    context.read<AccountController>().clearError();
    setState(() {
      _qrMode = value;
      _localError = null;
    });
  }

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
    if (ok && !widget.embedded) {
      final target = widget.redirectTo;
      final safeTarget =
          target != null &&
              target.startsWith('/') &&
              !target.startsWith('//') &&
              target != '/account/login' &&
              target != '/account/register'
          ? target
          : '/account';
      context.go(safeTarget);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountController>();
    final error = _localError ?? account.error;

    return AuthFormScaffold(
      embedded: widget.embedded,
      activeBack: !widget.embedded,
      badge: 'CUENTA',
      title: _qrMode ? 'Iniciar sesión con QR' : 'Iniciar sesión',
      subtitle: _qrMode
          ? 'Muestra el código en esta pantalla y autorízalo desde otro dispositivo con tu sesión iniciada en AnimeDB (app o web).'
          : 'Guarda tus favoritos, valoraciones, progreso e historial en el servidor.',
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
      children: _qrMode
          ? _buildQrMode(context)
          : _buildPasswordMode(context, account, error),
    );
  }

  List<Widget> _buildPasswordMode(
    BuildContext context,
    AccountController account,
    String? error,
  ) {
    return [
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
      Align(
        alignment: Alignment.centerLeft,
        child: AppCheckboxTile(
          value: _rememberMe,
          onChanged: (value) => setState(() => _rememberMe = value),
          label: 'Mantener la sesión iniciada',
        ),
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
        onPressed: _submitting || account.busy
            ? null
            : () => _setQrMode(true),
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
      ),
      const SizedBox(height: 10),
      QrLoginPanel<AccountSession>(
        kind: QrLoginKind.account,
        rememberMe: _rememberMe,
        start: () => context.read<AccountRepository>().startQrLogin(
          rememberMe: _rememberMe,
        ),
        poll: (ticket) =>
            context.read<AccountRepository>().pollQrLogin(ticket),
        onConfirmed: (session) =>
            context.read<AccountController>().completeQrLogin(session),
        onUsePassword: () => _setQrMode(false),
      ),
    ];
  }
}
