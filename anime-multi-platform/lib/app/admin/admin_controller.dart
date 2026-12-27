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

  AdminSession? get session => _session;
  AdminBootstrapStatus? get bootstrap => _bootstrap;
  bool get isAuthenticated => _session != null;
  bool get restoring => _restoring;
  bool get busy => _busy;
  String? get error => _error;
  bool get mustChangePassword => _session?.mustChangePassword ?? false;

  AdminRepository get repository => _repository;

  Future<void> restore() async {
    _restoring = true;
    notifyListeners();
    try {
      _session = await _repository.me();
      _bootstrap = await _repository.bootstrapStatus();
    } catch (_) {
      _session = null;
    } finally {
      _restoring = false;
      notifyListeners();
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

  Future<void> logout() async {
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
    if (_session == null) {
      return;
    }
    _session = null;
    notifyListeners();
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
