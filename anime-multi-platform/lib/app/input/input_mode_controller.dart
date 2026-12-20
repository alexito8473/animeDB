import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Forma de introducir texto en la aplicación.
enum InputMode {
  /// Mando de TV o pantalla táctil: los campos abren un teclado en pantalla.
  remote,

  /// Teclado físico: los campos usan el editor de texto del sistema.
  typing,
}

/// Preferencia persistente entre teclado en pantalla y teclado físico.
///
/// En Android e iOS el valor por defecto es [InputMode.remote], pensado para
/// televisores y móviles. En escritorio y web se usa [InputMode.typing].
class InputModeController extends ChangeNotifier {
  InputModeController(this._preferences) : _mode = _read(_preferences);

  static const String storageKey = 'animedb.input_mode';

  final SharedPreferences _preferences;
  InputMode _mode;

  InputMode get mode => _mode;

  bool get isRemote => _mode == InputMode.remote;

  bool get isTyping => _mode == InputMode.typing;

  Future<void> setMode(InputMode mode) async {
    if (mode == _mode) {
      return;
    }
    _mode = mode;
    await _preferences.setString(storageKey, mode.name);
    notifyListeners();
  }

  static InputMode _read(SharedPreferences preferences) {
    return switch (preferences.getString(storageKey)) {
      'remote' => InputMode.remote,
      'typing' => InputMode.typing,
      _ => defaultMode,
    };
  }

  /// Valor por defecto según la plataforma actual.
  static InputMode get defaultMode {
    if (kIsWeb) {
      return InputMode.typing;
    }
    return switch (defaultTargetPlatform) {
      TargetPlatform.android || TargetPlatform.iOS => InputMode.remote,
      _ => InputMode.typing,
    };
  }
}
