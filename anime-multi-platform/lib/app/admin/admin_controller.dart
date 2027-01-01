import 'package:flutter/foundation.dart';

import '../../core/utils/error_messages.dart';
import '../../ui/data/models/admin/admin_models.dart';
import '../../ui/data/repositories/admin/admin_repository.dart';

/// Estado global del panel de administración.
class AdminController extends ChangeNotifier {
  AdminController(this._repository);

  final AdminRepository _repository;

  AdminSession? _session;
  AdminBootstrapStatus? _bootstrap;
  bool _restoring = true;
  bool _busy = false;
  String? _error;

  /// Identifica la operación de sesión más reciente para que una restauración
  /// lenta no pise un login o logout posterior.
  int _sessionEpoch = 0;

  AdminSession? get session => _session;
  AdminBootstrapStatus? get bootstrap => _bootstrap;
  bool get isAuthenticated => _session != null;
  bool get restoring => _restoring;
  bool get busy => _busy;
  String? get error => _error;
  bool get mustChangePassword => _session?.mustChangePassword ?? false;

  AdminRepository get repository => _repository;

  Future<void> restore() async {
    final epoch = ++_sessionEpoch;
    _restoring = true;
    notifyListeners();
    try {
      final restoredSession = await _repository.me();
      if (epoch != _sessionEpoch) {
        return;
      }
      final restoredBootstrap = await _repository.bootstrapStatus();
      if (epoch != _sessionEpoch) {
        return;
      }
      _session = restoredSession;
      _bootstrap = restoredBootstrap;
    } catch (_) {
      if (epoch != _sessionEpoch) {
        return;
      }
      _session = null;
    } finally {
      if (epoch == _sessionEpoch) {
        _restoring = false;
        notifyListeners();
      }
    }
  }

  Future<void> refreshBootstrap() async {
    try {
      _bootstrap = await _repository.bootstrapStatus();
      notifyListeners();
    } catch (_) {
      // Sin conexión: la pantalla de acceso mostrará el error al enviar.
    }
  }

  Future<bool> login({
    required String username,
    required String password,
    bool rememberMe = true,
  }) async {
    return _run(
      () => _repository.login(
        username: username,
        password: password,
        rememberMe: rememberMe,
      ),
    );
  }

  Future<bool> registerPrimary({
    required String token,
    required String username,
    required String email,
    String? displayName,
  }) async {
    if (_busy) {
      return false;
    }
    _sessionEpoch += 1;
    _restoring = false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final result = await _repository.registerPrimary(
        token: token,
        username: username,
        email: email,
        displayName: displayName,
      );
      _lastOneTimePassword = result.password;
      await refreshBootstrap();
      return true;
    } catch (error) {
      _error = messageFromError(error);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  String? _lastOneTimePassword;
  String? get lastOneTimePassword => _lastOneTimePassword;

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (_busy) {
      return false;
    }
    _sessionEpoch += 1;
    _restoring = false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      _session = await _repository.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      return true;
    } catch (error) {
      _error = messageFromError(error);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Adopta la sesión de administración que el backend creó al confirmarse un
  /// login por QR en este dispositivo.
  void completeQrLogin(AdminSession session) {
    _sessionEpoch += 1;
    _restoring = false;
    _busy = false;
    _error = null;
    _session = session;
    notifyListeners();
  }

  Future<void> logout() async {
    _sessionEpoch += 1;
    _restoring = false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await _repository.logout();
    } catch (error) {
      _error = messageFromError(error);
    } finally {
      _session = null;
      _busy = false;
      notifyListeners();
    }
  }

  /// Olvida la sesión local cuando el backend responde 401.
  void expireSession() {
    final wasRestoring = _restoring;
    final hadSession = _session != null;
    _sessionEpoch += 1;
    _restoring = false;
    _session = null;
    if (hadSession || wasRestoring) {
      notifyListeners();
    }
  }

  void clearError() {
    if (_error == null) {
      return;
    }
    _error = null;
    notifyListeners();
  }

  Future<bool> _run(Future<AdminSession> Function() action) async {
    if (_busy) {
      return false;
    }
    _sessionEpoch += 1;
    _restoring = false;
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
