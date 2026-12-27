import 'package:flutter/foundation.dart';

import '../../core/utils/error_messages.dart';
import '../../ui/data/models/account/account_models.dart';
import '../../ui/data/repositories/account/account_repository.dart';

/// Estado global de la cuenta pública.
///
/// Mantiene la sesión en memoria y la restaura al arrancar consultando
/// `/api/account/auth/me`. Las pantallas escuchan este controlador para saber
/// si deben mostrar el estado invitado o la biblioteca del usuario.
class AccountController extends ChangeNotifier {
  AccountController(this._repository);

  final AccountRepository _repository;

  AccountSession? _session;
  bool _restoring = true;
  bool _busy = false;
  String? _error;
  int _libraryRevision = 0;

  AccountSession? get session => _session;
  bool get isAuthenticated => _session != null;
  bool get restoring => _restoring;
  bool get busy => _busy;
  String? get error => _error;
  bool get mustChangePassword => _session?.mustChangePassword ?? false;
  int get libraryRevision => _libraryRevision;

  /// Notifica que favoritos, valoraciones o progreso han cambiado.
  void markLibraryChanged() {
    _libraryRevision += 1;
    notifyListeners();
  }

  AccountRepository get repository => _repository;

  Future<void> restore() async {
    _restoring = true;
    notifyListeners();
    try {
      _session = await _repository.me();
    } finally {
      _restoring = false;
      notifyListeners();
    }
  }

  Future<bool> login({
    required String email,
    required String password,
    bool rememberMe = true,
  }) async {
    return _run(
      () => _repository.login(
        email: email,
        password: password,
        rememberMe: rememberMe,
      ),
    );
  }

  Future<bool> register({
    required String email,
    required String password,
    String? name,
    bool rememberMe = true,
  }) async {
    return _run(
      () => _repository.register(
        email: email,
        password: password,
        name: name,
        rememberMe: rememberMe,
      ),
    );
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    return _run(
      () => _repository.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      ),
    );
  }

  Future<void> logout() async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await _repository.logout();
    } catch (error) {
      _error = messageFromError(error);
    } finally {
      // El repositorio borra las cookies locales aunque el servidor falle:
      // la sesión local ya no es válida en este dispositivo.
      _session = null;
      _busy = false;
      notifyListeners();
    }
  }

  /// Olvida la sesión local cuando el backend responde 401.
  void expireSession() {
    if (_session == null) {
      return;
    }
    _session = null;
    notifyListeners();
  }

  /// Recarga los datos de sesión, por ejemplo tras cambiar el servidor.
  Future<void> refresh() async {
    try {
      _session = await _repository.me();
    } catch (_) {
      _session = null;
    }
    notifyListeners();
  }

  void clearError() {
    if (_error == null) {
      return;
    }
    _error = null;
    notifyListeners();
  }

  Future<bool> _run(Future<AccountSession> Function() action) async {
    if (_busy) {
      return false;
    }
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      _session = await action();
      return true;
    } catch (error) {
      _error = messageFromError(error);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
