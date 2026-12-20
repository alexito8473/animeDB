import 'package:anime_multi_platform/core/network/api_exception.dart';
import 'package:anime_multi_platform/core/utils/error_messages.dart';
import 'package:anime_multi_platform/shared/widgets/remote_aware_text_field.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../widgets/auth/auth_form_scaffold.dart';

class AdminForgotPasswordScreen extends StatefulWidget {
  const AdminForgotPasswordScreen({super.key});

  @override
  State<AdminForgotPasswordScreen> createState() =>
      _AdminForgotPasswordScreenState();
}

class _AdminForgotPasswordScreenState extends State<AdminForgotPasswordScreen> {
  final _email = TextEditingController();
  bool _submitting = false;
  String? _message;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) {
      return;
    }
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _message = null;
        _error = 'Escribe el correo de tu cuenta de administrador.';
      });
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
      _message = null;
    });
    try {
      final response = await context.read<AdminRepository>().forgotPassword(
        email,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _submitting = false;
        _message = response;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      final status = error is ApiException ? error.statusCode : null;
      setState(() {
        _submitting = false;
        _error = status == 429
            ? 'Demasiadas solicitudes. Espera unos minutos antes de volver a intentarlo.'
            : messageFromError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthFormScaffold(
      badge: 'ADMINISTRACIÓN',
      title: 'Recuperar contraseña',
      subtitle: 'Indica el correo de tu cuenta de administrador y te enviaremos un enlace para restablecerla.',
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: TextButton.icon(
              onPressed: () => context.push('/admin/reset-password'),
              icon: const Icon(Icons.key_outlined, size: 18),
              label: const Text('Ya tengo un token de restablecimiento'),
            ),
          ),
          Center(
            child: TextButton(
              onPressed: () => context.go('/'),
              child: const Text('Volver al inicio de sesión'),
            ),
          ),
        ],
      ),
      children: [
        if (_error != null) AuthBanner(message: _error!),
        if (_message != null) AuthBanner(message: _message!, isError: false),
        const AuthFieldLabel('Correo electrónico'),
        RemoteAwareTextField(
          controller: _email,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          decoration: authInputDecoration(
            context,
            hintText: 'admin@ejemplo.com',
            icon: Icons.mail_outline,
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
                : const Icon(Icons.send_rounded),
            label: const Text('Enviar enlace de recuperación'),
          ),
        ),
      ],
    );
  }
}
